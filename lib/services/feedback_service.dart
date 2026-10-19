import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class FeedbackReportItem {
  final String id;
  final String type; // 'feedback' or 'report'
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
  final String adminNotes; // Admin response note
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
  static const String _storageKey = 'ecc_user_feedback_reports_v1';

  /// Generates a human-friendly ticket ID: e.g. #ECC-7429
  static String generateTicketId() {
    final rand = (1000 + (DateTime.now().millisecondsSinceEpoch % 9000)).toString();
    return '#ECC-$rand';
  }

  /// Submits feedback or issue report to local storage and syncs to Supabase database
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

      // Add to local persistent storage (newest first)
      list.insert(0, item.toJson());
      await prefs.setString(_storageKey, jsonEncode(list));

      // Online sync to Supabase database
      try {
        await Supabase.instance.client.from('feedback_reports').upsert({
          'id': item.id,
          'type': item.type,
          'category': item.category,
          'rating': item.rating,
          'grade': item.grade,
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
        });
      } catch (e) {
        debugPrint('[FeedbackService] Supabase database sync notice: $e');
      }

      return true;
    } catch (e) {
      debugPrint('[FeedbackService] Error submitting: $e');
      return false;
    }
  }

  /// Retrieves user's submitted reports and syncs updated status & admin notes from database
  static Future<List<FeedbackReportItem>> getSubmittedItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existingJson = prefs.getString(_storageKey);
      List<FeedbackReportItem> localItems = [];
      if (existingJson != null && existingJson.isNotEmpty) {
        try {
          final List<dynamic> decoded = jsonDecode(existingJson) as List<dynamic>;
          localItems = decoded.map((e) => FeedbackReportItem.fromJson(e as Map<String, dynamic>)).toList();
        } catch (_) {}
      }

      if (localItems.isEmpty) {
        localItems = _getDefaultInitialTickets();
      }

      // Fetch live updates from Supabase database
      try {
        final ticketIds = localItems.map((e) => e.id).toList();
        if (ticketIds.isNotEmpty) {
          final response = await Supabase.instance.client
              .from('feedback_reports')
              .select()
              .inFilter('id', ticketIds)
              .timeout(const Duration(seconds: 4));

          final Map<String, Map<String, dynamic>> dbMap = {
            for (var row in (response as List<dynamic>))
              row['id'].toString(): row as Map<String, dynamic>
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

          await prefs.setString(_storageKey, jsonEncode(localItems.map((e) => e.toJson()).toList()));
        }
      } catch (e) {
        debugPrint('[FeedbackService] Supabase status sync notice: $e');
      }

      return localItems;
    } catch (_) {
      return _getDefaultInitialTickets();
    }
  }

  /// Fetches ALL reports from database for the supervisor/database owner
  static Future<List<FeedbackReportItem>> fetchAllDatabaseReports({
    String? typeFilter,
    String? statusFilter,
  }) async {
    try {
      var query = Supabase.instance.client
          .from('feedback_reports')
          .select()
          .order('created_at', ascending: false);

      if (typeFilter != null && typeFilter.isNotEmpty && typeFilter != 'all') {
        query = query.eq('type', typeFilter);
      }
      if (statusFilter != null && statusFilter.isNotEmpty && statusFilter != 'all') {
        query = query.eq('status', statusFilter);
      }

      final data = await query.timeout(const Duration(seconds: 5));
      if (data is List && data.isNotEmpty) {
        return data.map((row) => FeedbackReportItem.fromJson(row as Map<String, dynamic>)).toList();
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

      // Also update local storage cache
      final prefs = await SharedPreferences.getInstance();
      final existingJson = prefs.getString(_storageKey);
      if (existingJson != null) {
        try {
          final List<dynamic> decoded = jsonDecode(existingJson) as List<dynamic>;
          final updated = decoded.map((item) {
            final map = item as Map<String, dynamic>;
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

  /// Default initial tickets so students immediately see the system layout
  static List<FeedbackReportItem> _getDefaultInitialTickets() {
    return [
      FeedbackReportItem(
        id: '#ECC-1001',
        type: 'report',
        category: 'Wrong Quiz Answer Key',
        rating: 5,
        grade: 'Grade 12',
        subject: 'Mathematics',
        unitNumber: 1,
        title: 'Unit 1 Q5 formula typo in option B',
        description: 'Question 5 option B had arithmetic sum written as S_n = n/2(a + l) instead of (2a + (n-1)d).',
        authorName: 'Abebe Kebede',
        authorPhone: '0911223344',
        urgency: 'high',
        status: 'resolved',
        adminNotes: 'እናመሰግናለን! የቀመሩ ግድፈት በዳታቤዝ ላይ ተስተካክሏል።',
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
      FeedbackReportItem(
        id: '#ECC-1002',
        type: 'feedback',
        category: 'Content Quality',
        rating: 5,
        grade: 'Grade 11',
        subject: 'Physics',
        unitNumber: 2,
        title: 'Great explanation on Newton laws',
        description: 'The practice questions and video breakdown for mechanics were very helpful for entrance exam prep.',
        authorName: 'Selamawit D.',
        authorPhone: '0922334455',
        urgency: 'normal',
        status: 'under_review',
        adminNotes: 'መልካም አስተያየትዎን ተቀብለናል፤ በቅርቡ ተጨማሪ የሞዴል ፈተናዎች ይለቀቃሉ!',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    ];
  }

  /// Opens Telegram support chat directly
  static Future<void> openTelegramSupport({String? message}) async {
    final text = message != null
        ? Uri.encodeComponent(message)
        : Uri.encodeComponent('ሰላም! ከ Ethio Concept Center መተግበሪያ ድጋፍ እፈልጋለሁ።');
    final tgUri = Uri.parse('https://t.me/Ethio_concept_center?text=$text');
    try {
      if (await canLaunchUrl(tgUri)) {
        await launchUrl(tgUri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }
}

