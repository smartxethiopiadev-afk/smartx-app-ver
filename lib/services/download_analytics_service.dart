import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/offline_package_model.dart';
import 'offline_manager.dart';


/// Represents a single recorded download event for analytics
class DownloadEventModel {
  final String id;
  final String userPhone;
  final String studentName;
  final int grade;
  final String subject;
  final int unitNumber;
  final String contentType; // 'pdf_note', 'practice_questions', 'exam_mode', 'video'
  final String itemTitle;
  final int questionCount;
  final DateTime downloadedAt;
  final bool isSynced;

  DownloadEventModel({
    required this.id,
    required this.userPhone,
    required this.studentName,
    required this.grade,
    required this.subject,
    required this.unitNumber,
    required this.contentType,
    required this.itemTitle,
    this.questionCount = 0,
    required this.downloadedAt,
    this.isSynced = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_phone': userPhone,
        'student_name': studentName,
        'grade': grade,
        'subject': subject,
        'unit_number': unitNumber,
        'content_type': contentType,
        'item_title': itemTitle,
        'question_count': questionCount,
        'downloaded_at': downloadedAt.toIso8601String(),
        'is_synced': isSynced,
      };

  factory DownloadEventModel.fromJson(Map<String, dynamic> json) => DownloadEventModel(
        id: json['id']?.toString() ?? '',
        userPhone: json['user_phone']?.toString() ?? '',
        studentName: json['student_name']?.toString() ?? '',
        grade: json['grade'] is int ? json['grade'] : int.tryParse(json['grade']?.toString() ?? '9') ?? 9,
        subject: json['subject']?.toString() ?? '',
        unitNumber: json['unit_number'] is int ? json['unit_number'] : int.tryParse(json['unit_number']?.toString() ?? '1') ?? 1,
        contentType: json['content_type']?.toString() ?? 'pdf_note',
        itemTitle: json['item_title']?.toString() ?? '',
        questionCount: json['question_count'] is int ? json['question_count'] : int.tryParse(json['question_count']?.toString() ?? '0') ?? 0,
        downloadedAt: json['downloaded_at'] != null
            ? DateTime.tryParse(json['downloaded_at'].toString()) ?? DateTime.now()
            : DateTime.now(),
        isSynced: json['is_synced'] == true,
      );
}

/// Download Analysis Database System:
/// Records, aggregates, and monitors:
/// 1. Short note PDF downloads
/// 2. Question Practice Mode downloads
/// 3. Question Exam Mode downloads
/// 4. Subject and Grade breakdowns for student and admin tracking
class DownloadAnalyticsService {
  static const String _localRecordsKey = 'download_analytics_local_records_v1';
  static SupabaseClient get _supabase => Supabase.instance.client;

  /// Logs a new download event locally (instant offline access) and syncs to Supabase database
  static Future<void> logDownload({
    required String contentType, // 'pdf_note', 'practice_questions', 'exam_mode', 'video'
    required int grade,
    required String subject,
    required int unitNumber,
    required String itemTitle,
    int questionCount = 0,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final phone = prefs.getString('student_phone') ??
          prefs.getString('registered_phone') ??
          'anonymous';
      final name = prefs.getString('student_full_name') ??
          prefs.getString('student_name') ??
          'Student';

      final eventId = 'dl_${DateTime.now().millisecondsSinceEpoch}_${contentType}_g${grade}_${subject.toLowerCase()}_u$unitNumber';
      final event = DownloadEventModel(
        id: eventId,
        userPhone: phone,
        studentName: name,
        grade: grade,
        subject: subject,
        unitNumber: unitNumber,
        contentType: contentType,
        itemTitle: itemTitle,
        questionCount: questionCount,
        downloadedAt: DateTime.now(),
        isSynced: false,
      );

      // 1. Save to local persistent storage
      final List<String> currentList = prefs.getStringList(_localRecordsKey) ?? [];
      currentList.insert(0, jsonEncode(event.toJson()));
      // Keep up to 250 recent events
      if (currentList.length > 250) {
        currentList.removeRange(250, currentList.length);
      }
      await prefs.setStringList(_localRecordsKey, currentList);

      // 2. Sync to Supabase `download_analytics` table if network available
      final hasConn = await OfflineManager.isNetworkAvailable();
      if (hasConn) {
        try {
          await _supabase.from('download_analytics').upsert({
            'id': event.id,
            'user_phone': phone,
            'student_name': name,
            'grade': grade,
            'subject': subject,
            'unit_number': unitNumber,
            'content_type': contentType,
            'item_title': itemTitle,
            'question_count': questionCount,
            'downloaded_at': event.downloadedAt.toIso8601String(),
          });
        } catch (e) {
          debugPrint('[DownloadAnalyticsService] cloud insert notice: $e');
        }
      }
    } catch (e) {
      debugPrint('[DownloadAnalyticsService] logDownload error: $e');
    }
  }

  /// Retrieves comprehensive aggregated download & practice statistics
  static Future<Map<String, dynamic>> getAggregatedStatistics({int? grade}) async {
    // 1. Read real offline downloads from OfflineManager
    final allPdfs = await OfflineManager.getAllOfflinePdfs();
    final allPackages = await OfflineManager.getAllQuestionPackages();
    final allVideos = await OfflineManager.getOfflineVideos();

    final filteredPdfs = grade != null ? allPdfs.where((p) => p.grade == grade).toList() : allPdfs;
    final filteredPkgs = grade != null ? allPackages.where((p) => p.grade == grade).toList() : allPackages;
    final filteredVideos = grade != null ? allVideos.where((v) => v.grade == grade).toList() : allVideos;

    int totalPracticePackages = 0;
    int totalExamPackages = 0;
    int totalPracticeQuestions = 0;
    int totalExamQuestions = 0;

    final Map<String, Map<String, int>> subjectMatrix = {};

    for (final pkg in filteredPkgs) {
      final s = pkg.subject;
      subjectMatrix.putIfAbsent(s, () => {
        'pdfs': 0,
        'practicePkgs': 0,
        'practiceQs': 0,
        'examPkgs': 0,
        'examQs': 0,
        'videos': 0,
      });

      final int practiceCount = pkg.practiceQuestionsCount;
      if (pkg.hasPracticeQuestions || practiceCount > 0) {
        totalPracticePackages++;
        totalPracticeQuestions += practiceCount;
        subjectMatrix[s]!['practicePkgs'] = (subjectMatrix[s]!['practicePkgs'] ?? 0) + 1;
        subjectMatrix[s]!['practiceQs'] = (subjectMatrix[s]!['practiceQs'] ?? 0) + practiceCount;
      }

      final int examCount = pkg.examQuestionsCount;
      if (pkg.hasExamQuestions || examCount > 0) {
        totalExamPackages++;
        totalExamQuestions += examCount;
        subjectMatrix[s]!['examPkgs'] = (subjectMatrix[s]!['examPkgs'] ?? 0) + 1;
        subjectMatrix[s]!['examQs'] = (subjectMatrix[s]!['examQs'] ?? 0) + examCount;
      }
    }

    for (final pdf in filteredPdfs) {
      final s = pdf.subject.isNotEmpty ? pdf.subject : 'General';
      subjectMatrix.putIfAbsent(s, () => {
        'pdfs': 0,
        'practicePkgs': 0,
        'practiceQs': 0,
        'examPkgs': 0,
        'examQs': 0,
        'videos': 0,
      });
      subjectMatrix[s]!['pdfs'] = (subjectMatrix[s]!['pdfs'] ?? 0) + 1;
    }

    for (final vid in filteredVideos) {
      final s = vid.subject;
      subjectMatrix.putIfAbsent(s, () => {
        'pdfs': 0,
        'practicePkgs': 0,
        'practiceQs': 0,
        'examPkgs': 0,
        'examQs': 0,
        'videos': 0,
      });
      subjectMatrix[s]!['videos'] = (subjectMatrix[s]!['videos'] ?? 0) + 1;
    }

    // Read recent logged events
    final prefs = await SharedPreferences.getInstance();
    final rawEvents = prefs.getStringList(_localRecordsKey) ?? [];
    final List<DownloadEventModel> recentEvents = [];
    for (final str in rawEvents) {
      try {
        final ev = DownloadEventModel.fromJson(jsonDecode(str) as Map<String, dynamic>);
        if (grade == null || ev.grade == grade) {
          recentEvents.add(ev);
        }
      } catch (_) {}
    }

    return {
      'totalPdfs': filteredPdfs.length,
      'totalPracticePackages': totalPracticePackages,
      'totalPracticeQuestions': totalPracticeQuestions,
      'totalExamPackages': totalExamPackages,
      'totalExamQuestions': totalExamQuestions,
      'totalVideos': filteredVideos.length,
      'subjectMatrix': subjectMatrix,
      'recentEvents': recentEvents,
    };
  }

  /// Syncs any local events with Supabase cloud when back online
  static Future<void> syncPendingLogs() async {
    final hasConn = await OfflineManager.isNetworkAvailable();
    if (!hasConn) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final rawEvents = prefs.getStringList(_localRecordsKey) ?? [];
      final List<String> updated = [];

      for (final str in rawEvents) {
        try {
          final map = jsonDecode(str) as Map<String, dynamic>;
          if (map['is_synced'] != true) {
            await _supabase.from('download_analytics').upsert({
              'id': map['id'],
              'user_phone': map['user_phone'],
              'student_name': map['student_name'],
              'grade': map['grade'],
              'subject': map['subject'],
              'unit_number': map['unit_number'],
              'content_type': map['content_type'],
              'item_title': map['item_title'],
              'question_count': map['question_count'] ?? 0,
              'downloaded_at': map['downloaded_at'],
            });
            map['is_synced'] = true;
          }
          updated.add(jsonEncode(map));
        } catch (_) {
          updated.add(str);
        }
      }

      await prefs.setStringList(_localRecordsKey, updated);
    } catch (e) {
      debugPrint('[DownloadAnalyticsService] syncPendingLogs error: $e');
    }
  }
}
