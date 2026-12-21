import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'offline_manager.dart';

class FeedbackReportItem {
  final String id;
  final String type; // 'feedback', 'report', or 'question_report'
  final String category;
  final int rating; // 1 - 5 for feedback
  final String grade;
  final String subject;
  final int unitNumber;
  final String title;
  final String description;
  final String authorName;
  final String authorPhone;
  final String urgency; // 'minor', 'normal', 'high', 'critical'
  final String
      status; // 'received', 'under_review', 'investigating', 'resolved', 'closed'
  final String adminNotes;
  final bool syncedToCloud;
  final DateTime createdAt;

  // Question-report extras (null for ordinary feedback).
  final String? questionId;
  final String? stream;
  final int? questionNumber;
  final String? questionExcerpt;
  final String? reportReason;

  FeedbackReportItem({
    required this.id,
    required this.type,
    required this.category,
    this.rating = 5,
    this.grade = 'All Grades',
    this.subject = 'General',
    this.unitNumber = 1,
    required this.title,
    required this.description,
    this.authorName = 'Student',
    this.authorPhone = '',
    this.urgency = 'normal',
    this.status = 'under_review',
    this.adminNotes = '',
    this.syncedToCloud = true,
    required this.createdAt,
    this.questionId,
    this.stream,
    this.questionNumber,
    this.questionExcerpt,
    this.reportReason,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'category': category,
        'rating': rating,
        'grade': grade,
        'subject': subject,
        'unit_number': unitNumber,
        'title': title,
        'description': description,
        'author_name': authorName,
        'author_phone': authorPhone,
        'urgency': urgency,
        'status': status,
        'admin_notes': adminNotes,
        'synced_to_cloud': syncedToCloud,
        'created_at': createdAt.toIso8601String(),
        'question_id': questionId,
        'stream': stream,
        'question_number': questionNumber,
        'question_excerpt': questionExcerpt,
        'report_reason': reportReason,
      };

  factory FeedbackReportItem.fromJson(Map<String, dynamic> json) =>
      FeedbackReportItem(
        id: json['id']?.toString() ??
            json['ticket_id']?.toString() ??
            '#ECC-0000',
        type: json['type']?.toString() ?? 'report',
        category: json['category']?.toString() ?? 'General',
        rating: json['rating'] is int
            ? json['rating']
            : int.tryParse(json['rating']?.toString() ?? '5') ?? 5,
        grade: json['grade']?.toString() ?? 'All Grades',
        subject: json['subject']?.toString() ?? 'General',
        unitNumber: json['unit_number'] is int
            ? json['unit_number']
            : int.tryParse(json['unit_number']?.toString() ?? '1') ?? 1,
        title: json['title']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        authorName: json['author_name']?.toString() ?? 'Student',
        authorPhone: json['author_phone']?.toString() ?? '',
        urgency: json['urgency']?.toString() ?? 'normal',
        status: json['status']?.toString() ?? 'under_review',
        adminNotes: json['admin_notes']?.toString() ?? '',
        syncedToCloud: json['synced_to_cloud'] != false,
        createdAt: json['created_at'] != null
            ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
            : DateTime.now(),
        questionId: json['question_id']?.toString(),
        stream: json['stream']?.toString(),
        questionNumber: json['question_number'] is int
            ? json['question_number'] as int
            : int.tryParse(json['question_number']?.toString() ?? ''),
        questionExcerpt: json['question_excerpt']?.toString(),
        reportReason: json['report_reason']?.toString(),
      );
}

class FeedbackService {
  static const String _storageKey = 'ecc_user_feedback_reports_v2';
  static final Random _random = Random();

  /// Generates a collision-resistant human-friendly ticket ID: e.g. #ECC-482913
  static String generateTicketId() {
    final int code = 100000 + _random.nextInt(900000);
    return '#ECC-$code';
  }

  static String _normalizeUrgency(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (normalized == 'urgent') return 'high';
    if (const {'minor', 'normal', 'high', 'critical'}.contains(normalized)) {
      return normalized;
    }
    return 'normal';
  }

  static String _normalizeStatus(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (const {
      'received',
      'pending',
      'under_review',
      'investigating',
      'reviewed',
      'resolved',
      'dismissed',
      'closed',
    }.contains(normalized)) {
      return normalized;
    }
    return 'under_review';
  }

  static Map<String, dynamic> _toSupabasePayload(FeedbackReportItem item) {
    return {
      'id': item.id,
      'type': item.type,
      'category': item.category,
      'rating': item.rating.clamp(1, 5),
      'grade': item.grade,
      'subject': item.subject,
      'unit_number': item.unitNumber,
      'title': item.title,
      'description': item.description,
      'author_name': item.authorName,
      'author_phone': item.authorPhone,
      'urgency': _normalizeUrgency(item.urgency),
      'status': _normalizeStatus(item.status),
      'admin_notes': item.adminNotes,
      'created_at': item.createdAt.toUtc().toIso8601String(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      if (item.questionId != null) 'question_id': item.questionId,
      if (item.stream != null) 'stream': item.stream,
      if (item.questionNumber != null) 'question_number': item.questionNumber,
      if (item.questionExcerpt != null) 'question_excerpt': item.questionExcerpt,
      if (item.reportReason != null) 'report_reason': item.reportReason,
    };
  }

  /// Submits feedback or issue report to Supabase `public.feedback_reports` and local cache.
  static Future<bool> submitItem(FeedbackReportItem item) async {
    final result = await submitItemWithStatus(item);
    return result.savedLocally;
  }

  /// Submits feedback or issue report and returns both local cache and cloud sync status.
  static Future<({bool savedLocally, bool syncedToCloud, String? errorMessage})>
      submitItemWithStatus(FeedbackReportItem item) async {
    bool synced = false;
    String? errorMsg;

    final normalizedItem = FeedbackReportItem(
      id: item.id,
      type: item.type,
      category: item.category,
      rating: item.rating.clamp(1, 5),
      grade: item.grade,
      subject: item.subject,
      unitNumber: item.unitNumber,
      title: item.title,
      description: item.description,
      authorName: item.authorName,
      authorPhone: item.authorPhone,
      urgency: _normalizeUrgency(item.urgency),
      status: _normalizeStatus(item.status),
      adminNotes: item.adminNotes,
      syncedToCloud: false,
      createdAt: item.createdAt,
      questionId: item.questionId,
      stream: item.stream,
      questionNumber: item.questionNumber,
      questionExcerpt: item.questionExcerpt,
      reportReason: item.reportReason,
    );

    // 1. Attempt live upload to Supabase `public.feedback_reports`
    try {
      final hasNet = await OfflineManager.isNetworkAvailable();
      if (hasNet) {
        await Supabase.instance.client
            .from('feedback_reports')
            .upsert(_toSupabasePayload(normalizedItem))
            .timeout(const Duration(seconds: 8));
        synced = true;
      } else {
        errorMsg = 'Offline';
      }
    } catch (e) {
      errorMsg = e.toString();
      debugPrint('[FeedbackService] Supabase database sync notice: $e');
    }

    // 2. Save in local device history cache (with cloud sync flag for auto-retry)
    try {
      final prefs = await SharedPreferences.getInstance();
      final existingJson = prefs.getString(_storageKey);
      List<dynamic> list = [];
      if (existingJson != null && existingJson.isNotEmpty) {
        try {
          list = jsonDecode(existingJson) as List<dynamic>;
        } catch (_) {}
      }

      final storedItem = FeedbackReportItem(
        id: normalizedItem.id,
        type: normalizedItem.type,
        category: normalizedItem.category,
        rating: normalizedItem.rating,
        grade: normalizedItem.grade,
        subject: normalizedItem.subject,
        unitNumber: normalizedItem.unitNumber,
        title: normalizedItem.title,
        description: normalizedItem.description,
        authorName: normalizedItem.authorName,
        authorPhone: normalizedItem.authorPhone,
        urgency: normalizedItem.urgency,
        status: normalizedItem.status,
        adminNotes: normalizedItem.adminNotes,
        syncedToCloud: synced,
        createdAt: normalizedItem.createdAt,
        questionId: normalizedItem.questionId,
        stream: normalizedItem.stream,
        questionNumber: normalizedItem.questionNumber,
        questionExcerpt: normalizedItem.questionExcerpt,
        reportReason: normalizedItem.reportReason,
      );

      list.insert(0, storedItem.toJson());
      await prefs.setString(_storageKey, jsonEncode(list));
      return (
        savedLocally: true,
        syncedToCloud: synced,
        errorMessage: errorMsg
      );
    } catch (e) {
      debugPrint('[FeedbackService] Error submitting: $e');
      return (
        savedLocally: synced,
        syncedToCloud: synced,
        errorMessage: e.toString(),
      );
    }
  }

  /// Retrieves user's submitted reports, retries any pending offline uploads,
  /// and syncs live status & admin notes from Supabase `public.feedback_reports`.
  static Future<List<FeedbackReportItem>> getSubmittedItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existingJson = prefs.getString(_storageKey);
      List<FeedbackReportItem> localItems = [];
      if (existingJson != null && existingJson.isNotEmpty) {
        try {
          final List<dynamic> decoded =
              jsonDecode(existingJson) as List<dynamic>;
          localItems = decoded
              .map(
                  (e) => FeedbackReportItem.fromJson(e as Map<String, dynamic>))
              .toList();
        } catch (_) {}
      }

      final bool hasNet = await OfflineManager.isNetworkAvailable();

      if (localItems.isEmpty) {
        final phone = prefs.getString('user_phoneNumber') ??
            prefs.getString('phone_number') ??
            prefs.getString('registered_phone') ??
            prefs.getString('student_phone') ??
            '';
        if (phone.isNotEmpty && hasNet) {
          try {
            final res = await Supabase.instance.client
                .from('feedback_reports')
                .select()
                .inFilter('type', ['feedback', 'report', 'question_report'])
                .eq('author_phone', phone)
                .order('created_at', ascending: false)
                .limit(50)
                .timeout(const Duration(seconds: 5));
            if (res.isNotEmpty) {
              localItems = res
                  .map((r) =>
                      FeedbackReportItem.fromJson(Map<String, dynamic>.from(r)))
                  .toList();
              await prefs.setString(
                _storageKey,
                jsonEncode(localItems.map((e) => e.toJson()).toList()),
              );
            }
          } catch (_) {}
        }
        return localItems;
      }

      // Retry uploading any locally queued items that were submitted while offline
      if (hasNet) {
        final List<FeedbackReportItem> updatedAfterRetry = [];
        for (final item in localItems) {
          if (!item.syncedToCloud) {
            try {
              await Supabase.instance.client
                  .from('feedback_reports')
                  .upsert(_toSupabasePayload(item))
                  .timeout(const Duration(seconds: 5));
              updatedAfterRetry.add(
                FeedbackReportItem(
                  id: item.id,
                  type: item.type,
                  category: item.category,
                  rating: item.rating,
                  grade: item.grade,
                  subject: item.subject,
                  unitNumber: item.unitNumber,
                  title: item.title,
                  description: item.description,
                  authorName: item.authorName,
                  authorPhone: item.authorPhone,
                  urgency: _normalizeUrgency(item.urgency),
                  status: _normalizeStatus(item.status),
                  adminNotes: item.adminNotes,
                  syncedToCloud: true,
                  createdAt: item.createdAt,
                  questionId: item.questionId,
                  stream: item.stream,
                  questionNumber: item.questionNumber,
                  questionExcerpt: item.questionExcerpt,
                  reportReason: item.reportReason,
                ),
              );
              continue;
            } catch (e) {
              debugPrint('[FeedbackService] Retry sync notice: $e');
            }
          }
          updatedAfterRetry.add(item);
        }
        localItems = updatedAfterRetry;
      }

      // Fetch live updates from Supabase `public.feedback_reports`
      if (hasNet) {
        try {
          final ticketIds = localItems.map((e) => e.id).toList();
          if (ticketIds.isNotEmpty) {
            final response = await Supabase.instance.client
                .from('feedback_reports')
                .select()
                .inFilter('id', ticketIds)
                .timeout(const Duration(seconds: 5));

            final Map<String, Map<String, dynamic>> dbMap = {
              for (var row in response)
                row['id'].toString(): Map<String, dynamic>.from(row)
            };

            localItems = localItems.map((item) {
              final dbRow = dbMap[item.id];
              if (dbRow != null) {
                return FeedbackReportItem(
                  id: item.id,
                  type: item.type,
                  category: item.category,
                  rating: item.rating,
                  grade: item.grade,
                  subject: item.subject,
                  unitNumber: item.unitNumber,
                  title: item.title,
                  description: item.description,
                  authorName: item.authorName,
                  authorPhone: item.authorPhone,
                  urgency: item.urgency,
                  status: dbRow['status']?.toString() ?? item.status,
                  adminNotes:
                      dbRow['admin_notes']?.toString() ?? item.adminNotes,
                  syncedToCloud: true,
                  createdAt: item.createdAt,
                  questionId: item.questionId,
                  stream: item.stream,
                  questionNumber: item.questionNumber,
                  questionExcerpt: item.questionExcerpt,
                  reportReason: item.reportReason,
                );
              }
              return item;
            }).toList();

            await prefs.setString(
              _storageKey,
              jsonEncode(localItems.map((e) => e.toJson()).toList()),
            );
          }
        } catch (e) {
          debugPrint('[FeedbackService] Supabase status sync notice: $e');
        }
      }

      return localItems;
    } catch (_) {
      return [];
    }
  }

  /// Fetches reports from database (excluding payment_receipt rows)
  static Future<List<FeedbackReportItem>> fetchAllDatabaseReports({
    String? typeFilter,
    String? statusFilter,
  }) async {
    try {
      var filterQuery =
          Supabase.instance.client.from('feedback_reports').select();

      if (typeFilter != null && typeFilter.isNotEmpty && typeFilter != 'all') {
        filterQuery = filterQuery.eq('type', typeFilter);
      } else {
        filterQuery = filterQuery
            .inFilter('type', ['feedback', 'report', 'question_report']);
      }

      if (statusFilter != null &&
          statusFilter.isNotEmpty &&
          statusFilter != 'all') {
        filterQuery = filterQuery.eq('status', statusFilter);
      }

      final data = await filterQuery
          .order('created_at', ascending: false)
          .timeout(const Duration(seconds: 5));
      if (data.isNotEmpty) {
        return data
            .map((row) =>
                FeedbackReportItem.fromJson(Map<String, dynamic>.from(row)))
            .toList();
      }
    } catch (e) {
      debugPrint('[FeedbackService] fetchAllDatabaseReports notice: $e');
    }
    return getSubmittedItems();
  }

  /// Updates report status and admin notes directly in Supabase database
  static Future<bool> updateReportStatusInDatabase({
    required String ticketId,
    required String newStatus,
    String? adminNotes,
  }) async {
    try {
      final updateData = <String, dynamic>{
        'status': newStatus,
        'updated_at': DateTime.now().toIso8601String(),
      };
      if (adminNotes != null) {
        updateData['admin_notes'] = adminNotes;
      }
      if (newStatus == 'resolved') {
        updateData['resolved_at'] = DateTime.now().toIso8601String();
      }

      await Supabase.instance.client
          .from('feedback_reports')
          .update(updateData)
          .eq('id', ticketId)
          .timeout(const Duration(seconds: 5));

      final prefs = await SharedPreferences.getInstance();
      final existingJson = prefs.getString(_storageKey);
      if (existingJson != null) {
        try {
          final List<dynamic> decoded =
              jsonDecode(existingJson) as List<dynamic>;
          final updated = decoded.map((item) {
            final map = Map<String, dynamic>.from(item as Map);
            if (map['id'] == ticketId) {
              map['status'] = newStatus;
              if (adminNotes != null) map['admin_notes'] = adminNotes;
            }
            return map;
          }).toList();
          await prefs.setString(_storageKey, jsonEncode(updated));
        } catch (_) {}
      }

      return true;
    } catch (e) {
      debugPrint('[FeedbackService] updateReportStatusInDatabase notice: $e');
      return false;
    }
  }

  /// No-op compatibility stub (support handled in-app via FeedbackReportScreen)
  static Future<void> openTelegramSupport({String? message}) async {}
}
