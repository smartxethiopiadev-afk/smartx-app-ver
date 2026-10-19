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
  final String urgency; // 'normal', 'high', 'critical'
  final String status; // 'received', 'under_review', 'resolved'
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
    this.status = 'received',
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
        'created_at': createdAt.toIso8601String(),
      };

  factory FeedbackReportItem.fromJson(Map<String, dynamic> json) => FeedbackReportItem(
        id: json['id']?.toString() ?? '#ECC-0000',
        type: json['type']?.toString() ?? 'feedback',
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
        status: json['status']?.toString() ?? 'received',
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

  /// Submits feedback or issue report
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

      // Attempt online sync to Supabase if configured and available
      try {
        await Supabase.instance.client.from('feedback_reports').insert({
          'ticket_id': item.id,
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
        });
      } catch (e) {
        debugPrint('[FeedbackService] Online sync notice: $e (stored safely in local storage)');
      }

      return true;
    } catch (e) {
      debugPrint('[FeedbackService] Error submitting: $e');
      return false;
    }
  }

  /// Retrieves user's submitted reports and feedback
  static Future<List<FeedbackReportItem>> getSubmittedItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existingJson = prefs.getString(_storageKey);
      if (existingJson == null || existingJson.isEmpty) {
        return _getDefaultInitialTickets();
      }
      final List<dynamic> decoded = jsonDecode(existingJson) as List<dynamic>;
      return decoded.map((e) => FeedbackReportItem.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return _getDefaultInitialTickets();
    }
  }

  /// Initial sample tickets so the user immediately sees the system in action
  static List<FeedbackReportItem> _getDefaultInitialTickets() {
    return [
      FeedbackReportItem(
        id: '#ECC-2104',
        type: 'feedback',
        category: 'Learning Experience',
        rating: 5,
        grade: 'Grade 12',
        subject: 'Physics',
        title: 'Excellent explanations in Physics Unit 1',
        description: 'The short notes and video breakdown for mechanics were very helpful for entrance exam prep.',
        urgency: 'normal',
        status: 'under_review',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    ];
  }

  /// Opens Telegram support chat directly with pre-formatted message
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
