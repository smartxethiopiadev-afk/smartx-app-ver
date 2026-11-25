import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'offline_manager.dart';

/// Top-level convenience function to log screen views manually across the app.
Future<void> logScreen(String screenName, {String? screenClass}) async {
  await AnalyticsService.logScreenView(
    screenName: screenName,
    screenClass: screenClass,
  );
}

/// Top-level convenience function to log custom analytics events.
Future<void> logEvent({
  required String name,
  Map<String, Object>? parameters,
}) async {
  await AnalyticsService.logEvent(name: name, parameters: parameters);
}

/// Application event dispatcher and route observer.
class AnalyticsService {
  AnalyticsService._();

  static NavigatorObserver? _observerInstance;

  static NavigatorObserver get observer {
    _observerInstance ??= _AppNavigatorObserver();
    return _observerInstance!;
  }

  static String _sanitizeName(String raw) {
    String clean =
        raw.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    while (clean.startsWith('_')) {
      clean = clean.substring(1);
    }
    if (clean.isEmpty) return 'unnamed';
    if (clean.length > 40) {
      clean = clean.substring(0, 40);
    }
    return clean;
  }

  static Map<String, Object>? _sanitizeParameters(
    Map<String, Object>? rawParams,
  ) {
    if (rawParams == null || rawParams.isEmpty) return null;

    final Map<String, Object> sanitized = {};
    for (final entry in rawParams.entries) {
      final key = _sanitizeName(entry.key);
      final value = entry.value;

      if (value is String) {
        sanitized[key] = value.length > 100 ? value.substring(0, 100) : value;
      } else if (value is num || value is bool) {
        sanitized[key] = value;
      } else {
        final str = value.toString();
        sanitized[key] = str.length > 100 ? str.substring(0, 100) : str;
      }
    }
    return sanitized;
  }

  static Future<void> logScreenView({
    required String screenName,
    String? screenClass,
  }) async {
    final sanitizedScreenName = _sanitizeName(screenName);
    if (kDebugMode) {
      debugPrint(
          '[AnalyticsService] Screen View: "$sanitizedScreenName" (Class: $screenClass)');
    }
  }

  static Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
  }) async {
    final sanitizedEventName = _sanitizeName(name);
    final sanitizedParams = _sanitizeParameters(parameters);
    if (kDebugMode) {
      debugPrint(
          '[AnalyticsService] Event: "$sanitizedEventName" -> $sanitizedParams');
    }
  }

  static Future<void> logOfflineDownload({
    required String unitTitle,
    required String subject,
    required int grade,
  }) async {
    await logEvent(
      name: 'offline_unit_downloaded',
      parameters: {
        'unit_title': unitTitle,
        'subject': subject,
        'grade': grade,
      },
    );
  }

  static Future<void> logThemeChanged(bool isDark) async {
    await logEvent(
      name: 'theme_changed',
      parameters: {'theme_mode': isDark ? 'dark' : 'light'},
    );
  }

  static Future<void> logLanguageChanged(String languageCode) async {
    await logEvent(
      name: 'language_changed',
      parameters: {'language_code': languageCode},
    );
  }
}

class _AppNavigatorObserver extends NavigatorObserver {
  void _sendScreenView(PageRoute<dynamic> route) {
    final String? screenName = route.settings.name;
    if (screenName != null && screenName.isNotEmpty && screenName != '/') {
      AnalyticsService.logScreenView(screenName: screenName);
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (route is PageRoute) {
      _sendScreenView(route);
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (newRoute is PageRoute) {
      _sendScreenView(newRoute);
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (previousRoute is PageRoute && route is PageRoute) {
      _sendScreenView(previousRoute);
    }
  }
}

/// Represents a single recorded download event for analytics.
class DownloadEventModel {
  final String id;
  final String userPhone;
  final String studentName;
  final int grade;
  final String subject;
  final int unitNumber;
  final String contentType;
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

  factory DownloadEventModel.fromJson(Map<String, dynamic> json) =>
      DownloadEventModel(
        id: json['id']?.toString() ?? '',
        userPhone: json['user_phone']?.toString() ?? '',
        studentName: json['student_name']?.toString() ?? '',
        grade: json['grade'] is int
            ? json['grade']
            : int.tryParse(json['grade']?.toString() ?? '9') ?? 9,
        subject: json['subject']?.toString() ?? '',
        unitNumber: json['unit_number'] is int
            ? json['unit_number']
            : int.tryParse(json['unit_number']?.toString() ?? '1') ?? 1,
        contentType: json['content_type']?.toString() ?? 'pdf_note',
        itemTitle: json['item_title']?.toString() ?? '',
        questionCount: json['question_count'] is int
            ? json['question_count']
            : int.tryParse(json['question_count']?.toString() ?? '0') ?? 0,
        downloadedAt: json['downloaded_at'] != null
            ? DateTime.tryParse(json['downloaded_at'].toString()) ??
                DateTime.now()
            : DateTime.now(),
        isSynced: json['is_synced'] == true,
      );
}

/// Download tracking consolidated onto unified `public.student_learning_progress`.
class DownloadAnalyticsService {
  static const String _localRecordsKey = 'download_analytics_local_records_v1';
  static SupabaseClient get _supabase => Supabase.instance.client;

  static Future<void> logDownload({
    required String contentType,
    required int grade,
    required String subject,
    required int unitNumber,
    required String itemTitle,
    int questionCount = 0,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final phone = prefs.getString('user_phoneNumber') ??
          prefs.getString('student_phone') ??
          prefs.getString('registered_phone') ??
          prefs.getString('device_unique_id') ??
          'anonymous';
      final name = prefs.getString('user_fullName') ??
          prefs.getString('student_full_name') ??
          prefs.getString('student_name') ??
          'Student';

      final int safeGrade = [9, 10, 11, 12].contains(grade) ? grade : 9;
      final String safeSubject = subject.trim().isNotEmpty ? subject.trim() : 'General';
      final now = DateTime.now();

      final eventId =
          'dl_${now.millisecondsSinceEpoch}_${contentType}_g${safeGrade}_${safeSubject.toLowerCase()}_u$unitNumber';
      final event = DownloadEventModel(
        id: eventId,
        userPhone: phone,
        studentName: name,
        grade: safeGrade,
        subject: safeSubject,
        unitNumber: unitNumber,
        contentType: contentType,
        itemTitle: itemTitle,
        questionCount: questionCount,
        downloadedAt: now,
        isSynced: false,
      );

      final List<String> currentList =
          prefs.getStringList(_localRecordsKey) ?? [];
      currentList.insert(0, jsonEncode(event.toJson()));
      if (currentList.length > 250) {
        currentList.removeRange(250, currentList.length);
      }
      await prefs.setStringList(_localRecordsKey, currentList);

      final hasConn = await OfflineManager.isNetworkAvailable();
      if (hasConn) {
        try {
          final String rowId = '${phone}_g${safeGrade}_${safeSubject.toLowerCase()}';
          final existing = await _supabase
              .from('student_learning_progress')
              .select('download_count, downloaded_items')
              .eq('id', rowId)
              .limit(1)
              .timeout(const Duration(seconds: 4));

          int prevCount = 0;
          List<dynamic> prevItems = [];
          if (existing.isNotEmpty) {
            prevCount = (existing.first['download_count'] as num?)?.toInt() ?? 0;
            final rawItems = existing.first['downloaded_items'];
            if (rawItems is List) {
              prevItems = List<dynamic>.from(rawItems);
            }
          }

          prevItems.insert(0, {
            'id': event.id,
            'content_type': contentType,
            'unit_number': unitNumber,
            'item_title': itemTitle,
            'question_count': questionCount,
            'downloaded_at': now.toUtc().toIso8601String(),
          });
          if (prevItems.length > 50) {
            prevItems = prevItems.sublist(0, 50);
          }

          final nowIso = now.toUtc().toIso8601String();
          await _supabase.from('student_learning_progress').upsert({
            'id': rowId,
            'student_phone': phone,
            'student_name': name,
            'grade': safeGrade,
            'subject': safeSubject,
            'download_count': prevCount + 1,
            'downloaded_items': prevItems,
            'report': 'Last downloaded ($contentType): $itemTitle (Unit $unitNumber)',
            'last_activity_at': nowIso,
            'updated_at': nowIso,
          }).timeout(const Duration(seconds: 5));
        } catch (e) {
          debugPrint('[DownloadAnalyticsService] cloud upsert notice: $e');
        }
      }
    } catch (e) {
      debugPrint('[DownloadAnalyticsService] logDownload error: $e');
    }
  }
}
