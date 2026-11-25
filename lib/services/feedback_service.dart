import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  final String status; // 'received', 'under_review', 'investigating', 'resolved', 'closed'
  final String adminNotes;
  final DateTime createdAt;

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
    required this.createdAt,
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
        'created_at': createdAt.toIso8601String(),
      };

  factory FeedbackReportItem.fromJson(Map<String, dynamic> json) => FeedbackReportItem(
        id: json['id']?.toString() ?? json['ticket_id']?.toString() ?? '#ECC-0000',
        type: json['type']?.toString() ?? 'report',
        category: json['category']?.toString() ?? 'General',
        rating: json['rating'] is int ? json['rating'] : int.tryParse(json['rating']?.toString() ?? '5') ?? 5,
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
        createdAt: json['created_at'] != null
            ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
            : DateTime.now(),
      );
}

class FeedbackService {
  static const String _storageKey = 'ecc_user_feedback_reports_v2';

  /// Generates a human-friendly ticket ID: e.g. #ECC-7429
  static String generateTicketId() {
    final rand = (1000 + (DateTime.now().millisecondsSinceEpoch % 9000)).toString();
    return '#ECC-$rand';
  }

  /// Submits feedback or issue report to Supabase database and local cache
  static Future<bool> submitItem(FeedbackReportItem item) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existingJson = prefs.getString(_storageKey);
      List<dynamic> list = [];
      if (existingJson != null && existingJson.isNotEmpty) {
        try {
          list = jsonDecode(existingJson) as List<dynamic>;
        } catch (_) {}
      }

      list.insert(0, item.toJson());
      await prefs.setString(_storageKey, jsonEncode(list));

      // Online sync to Supabase database
      try {
        final gradeDigits = RegExp(r'\d+').firstMatch(item.grade)?.group(0);
        final int parsedGradeInt = int.tryParse(gradeDigits ?? '9') ?? 9;

        await Supabase.instance.client.from('feedback_reports').upsert({
          'id': item.id,
          'type': item.type,
          'category': item.category,
          'rating': item.rating,
          'grade': item.grade,
          'grade_int': parsedGradeInt,
          'subject': item.subject,
          'unit_number': item.unitNumber,
          'title': item.title,
          'description': item.description,
          'author_name': item.authorName,
          'author_phone': item.authorPhone,
          'urgency': item.urgency,
          'status': item.status,
          'admin_notes': item.adminNotes,
          'created_at': item.createdAt.toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        }).timeout(const Duration(seconds: 6));
      } catch (e) {
        debugPrint('[FeedbackService] Supabase database sync notice: $e');
      }

      return true;
    } catch (e) {
      debugPrint('[FeedbackService] Error submitting: $e');
      return false;
    }
  }

  /// Retrieves user's submitted reports and syncs live status & admin notes from Supabase
  static Future<List<FeedbackReportItem>> getSubmittedItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existingJson = prefs.getString(_storageKey);
      List<FeedbackReportItem> localItems = [];
      if (existingJson != null && existingJson.isNotEmpty) {
        try {
          final List<dynamic> decoded = jsonDecode(existingJson) as List<dynamic>;
          localItems = decoded
              .map((e) => FeedbackReportItem.fromJson(e as Map<String, dynamic>))
              .toList();
        } catch (_) {}
      }

      if (localItems.isEmpty) {
        // Also try loading tickets authored by this student phone from DB if online
        final phone = prefs.getString('user_phoneNumber') ??
            prefs.getString('registered_phone') ??
            prefs.getString('student_phone') ??
            '';
        if (phone.isNotEmpty) {
          try {
            final res = await Supabase.instance.client
                .from('feedback_reports')
                .select()
                .inFilter('type', ['feedback', 'report', 'question_report'])
                .eq('author_phone', phone)
                .order('created_at', ascending: false)
                .limit(50)
                .timeout(const Duration(seconds: 4));
            if (res.isNotEmpty) {
              localItems = res
                  .map((r) => FeedbackReportItem.fromJson(Map<String, dynamic>.from(r)))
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

      // Fetch live updates from Supabase database for locally known tickets
      try {
        final ticketIds = localItems.map((e) => e.id).toList();
        if (ticketIds.isNotEmpty) {
          final response = await Supabase.instance.client
              .from('feedback_reports')
              .select()
              .inFilter('id', ticketIds)
              .timeout(const Duration(seconds: 4));

          final Map<String, Map<String, dynamic>> dbMap = {
            for (var row in response) row['id'].toString(): Map<String, dynamic>.from(row)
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
                adminNotes: dbRow['admin_notes']?.toString() ?? item.adminNotes,
                createdAt: item.createdAt,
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
      var filterQuery = Supabase.instance.client
          .from('feedback_reports')
          .select();

      if (typeFilter != null && typeFilter.isNotEmpty && typeFilter != 'all') {
        filterQuery = filterQuery.eq('type', typeFilter);
      } else {
        filterQuery = filterQuery.inFilter('type', ['feedback', 'report', 'question_report']);
      }

      if (statusFilter != null && statusFilter.isNotEmpty && statusFilter != 'all') {
        filterQuery = filterQuery.eq('status', statusFilter);
      }

      final data = await filterQuery
          .order('created_at', ascending: false)
          .timeout(const Duration(seconds: 5));
      if (data.isNotEmpty) {
        return data
            .map((row) => FeedbackReportItem.fromJson(Map<String, dynamic>.from(row)))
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
          final List<dynamic> decoded = jsonDecode(existingJson) as List<dynamic>;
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
