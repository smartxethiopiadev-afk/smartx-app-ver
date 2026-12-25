// ignore_for_file: prefer_conditional_assignment
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/question_model.dart';
import '../models/video_model.dart';
import 'analytics_service.dart';
import 'content_support_service.dart';
import 'device_session_service.dart';
import 'fast_downloader.dart';
import 'entrance_exam_db.dart';
import 'hugging_face_service.dart';
import 'subscription_service.dart';
import 'supabase_failover_service.dart';

class OfflinePdfModel {
  final String unitId;
  final String pdfUrl;
  final String localPath;
  final String title;
  final String subject;
  final int grade;
  final int unit;
  final int fileSize;
  final int downloadedAt;

  OfflinePdfModel({
    required this.unitId,
    required this.pdfUrl,
    required this.localPath,
    required this.title,
    required this.subject,
    required this.grade,
    required this.unit,
    required this.fileSize,
    required this.downloadedAt,
  });

  Map<String, dynamic> toJson() => {
        'unitId': unitId,
        'pdfUrl': pdfUrl,
        'localPath': localPath,
        'title': title,
        'subject': subject,
        'grade': grade,
        'unit': unit,
        'fileSize': fileSize,
        'downloadedAt': downloadedAt,
      };

  factory OfflinePdfModel.fromJson(Map<String, dynamic> json) =>
      OfflinePdfModel(
        unitId: json['unitId'] as String? ?? '',
        pdfUrl: json['pdfUrl'] as String? ?? '',
        localPath: json['localPath'] as String? ?? '',
        title: json['title'] as String? ?? 'Curriculum Short Note PDF',
        subject: json['subject'] as String? ?? '',
        grade: json['grade'] as int? ?? 9,
        unit: json['unit'] as int? ?? 1,
        fileSize: json['fileSize'] as int? ?? 0,
        downloadedAt: json['downloadedAt'] as int? ??
            DateTime.now().millisecondsSinceEpoch,
      );

  String get formattedSize {
    if (fileSize <= 0) return '0 KB';
    if (fileSize < 1024 * 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class OfflineMetadata {
  final String unitId;
  final int grade;
  final int unit;
  final int downloadedAt;
  final String type; // 'quiz' or 'note'

  OfflineMetadata({
    required this.unitId,
    this.grade = 9,
    this.unit = 1,
    required this.downloadedAt,
    this.type = 'quiz',
  });

  Map<String, dynamic> toJson() => {
        'unitId': unitId,
        'grade': grade,
        'unit': unit,
        'downloadedAt': downloadedAt,
        'type': type,
      };

  factory OfflineMetadata.fromJson(Map<String, dynamic> json) =>
      OfflineMetadata(
        unitId: json['unitId'] as String? ?? '',
        grade: json['grade'] as int? ?? 9,
        unit: json['unit'] as int? ?? 1,
        downloadedAt: json['downloadedAt'] as int? ??
            DateTime.now().millisecondsSinceEpoch,
        type: json['type'] as String? ?? 'quiz',
      );
}

class OfflineQuestionPackage {
  final String unitId;
  final String title;
  final String subject;
  final int grade;
  final int unit;
  final int totalQuestions;
  final int mcqCount;
  final int trueFalseCount;
  final int blankCount;
  final int matchingCount;
  final int examCount;
  final int downloadedAt;
  final int payloadSizeBytes;

  OfflineQuestionPackage({
    required this.unitId,
    required this.title,
    required this.subject,
    required this.grade,
    required this.unit,
    required this.totalQuestions,
    required this.mcqCount,
    required this.trueFalseCount,
    required this.blankCount,
    required this.matchingCount,
    required this.examCount,
    required this.downloadedAt,
    required this.payloadSizeBytes,
  });

  Map<String, dynamic> toJson() => {
        'unitId': unitId,
        'title': title,
        'subject': subject,
        'grade': grade,
        'unit': unit,
        'totalQuestions': totalQuestions,
        'mcqCount': mcqCount,
        'trueFalseCount': trueFalseCount,
        'blankCount': blankCount,
        'matchingCount': matchingCount,
        'examCount': examCount,
        'downloadedAt': downloadedAt,
        'payloadSizeBytes': payloadSizeBytes,
      };

  factory OfflineQuestionPackage.fromJson(Map<String, dynamic> json) =>
      OfflineQuestionPackage(
        unitId: json['unitId'] as String? ?? '',
        title: json['title'] as String? ?? 'Unit Practice & Exam Package',
        subject: json['subject'] as String? ?? 'General',
        grade: json['grade'] as int? ?? 9,
        unit: json['unit'] as int? ?? 1,
        totalQuestions: json['totalQuestions'] as int? ?? 0,
        mcqCount: json['mcqCount'] as int? ?? 0,
        trueFalseCount: json['trueFalseCount'] as int? ?? 0,
        blankCount: json['blankCount'] as int? ?? 0,
        matchingCount: json['matchingCount'] as int? ?? 0,
        examCount: json['examCount'] as int? ?? 0,
        downloadedAt: json['downloadedAt'] as int? ??
            DateTime.now().millisecondsSinceEpoch,
        payloadSizeBytes: json['payloadSizeBytes'] as int? ?? 0,
      );

  String get formattedSize {
    if (payloadSizeBytes <= 0) return '24 KB';
    if (payloadSizeBytes < 1024 * 1024) {
      return '${(payloadSizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(payloadSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  int get practiceQuestionsCount {
    final int practice = mcqCount + trueFalseCount + blankCount + matchingCount;
    if (practice > 0) return practice;
    final int diff = totalQuestions - examCount;
    return diff > 0 ? diff : 0;
  }

  int get examQuestionsCount => examCount;
  bool get hasPracticeQuestions => practiceQuestionsCount > 0;
  bool get hasExamQuestions => examQuestionsCount > 0;
}

class OfflineManager {
  static final Set<String> _downloadedUnitIds = {};
  static final Set<String> _downloadedNoteIds = {};
  static final Set<String> _downloadedQuizIds = {};
  static bool _isLoaded = false;
  static final List<VoidCallback> _listeners = [];

  static void notifyChanged() => _notifyListeners();

  static String buildBaseUnitId({
    required int grade,
    required String subject,
    required int unit,
  }) {
    final slug = SubscriptionService.normalizeSubjectSlug(subject);
    return 'g${grade}_${slug}_u$unit';
  }

  static String buildShortNoteId({
    required int grade,
    required String subject,
    required int unit,
  }) {
    return '${buildBaseUnitId(grade: grade, subject: subject, unit: unit)}_note';
  }

  static String buildQuestionPackageId({
    required int grade,
    required String subject,
    required int unit,
  }) {
    return '${buildBaseUnitId(grade: grade, subject: subject, unit: unit)}_quiz';
  }

  static String cleanKey(String id) {
    String res = id.trim();
    if (res.endsWith('_notes')) {
      res = '${res.substring(0, res.length - 6)}_note';
    } else if (res.endsWith('_pdf')) {
      res = '${res.substring(0, res.length - 4)}_note';
    } else if (res.endsWith('_exam')) {
      res = res.substring(0, res.length - 5);
    }
    return res;
  }

  static Map<String, int> _parseMetadata(
    String unitId, {
    int? explicitGrade,
    int? explicitUnit,
  }) {
    int grade = explicitGrade ?? 9;
    int unit = explicitUnit ?? 1;

    if (explicitGrade == null) {
      final gradeMatch =
          RegExp(r'grade_?(\d+)', caseSensitive: false).firstMatch(unitId) ??
              RegExp(r'g(\d+)', caseSensitive: false).firstMatch(unitId) ??
              RegExp(r'(\d+)_\w+_u', caseSensitive: false).firstMatch(unitId);
      if (gradeMatch != null) {
        grade = int.tryParse(gradeMatch.group(1) ?? '') ?? grade;
      }
    }

    if (explicitUnit == null) {
      final unitMatch =
          RegExp(r'u(\d+)', caseSensitive: false).firstMatch(unitId) ??
              RegExp(r'unit_?(\d+)', caseSensitive: false).firstMatch(unitId);
      if (unitMatch != null) {
        unit = int.tryParse(unitMatch.group(1) ?? '') ?? unit;
      }
    }

    return {'grade': grade, 'unit': unit};
  }

  static Future<void> syncPendingRegistration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bool hasPending =
          prefs.getBool('has_pending_registration_sync') ?? false;
      if (!hasPending) return;

      final bool hasConn = await isNetworkAvailable();
      if (!hasConn) return;

      final String? payloadStr =
          prefs.getString('pending_registration_payload');
      if (payloadStr == null || payloadStr.isEmpty) {
        await prefs.setBool('has_pending_registration_sync', false);
        return;
      }

      final Map<String, dynamic> payload =
          jsonDecode(payloadStr) as Map<String, dynamic>;

      bool syncSuccess = false;
      final String phone = (payload['phone_number'] ?? '').toString().trim();
      final String name = (payload['full_name'] ?? '').toString().trim();
      final String password = (payload['password'] ?? '').toString().trim();
      final int grade = (payload['grade'] as num?)?.toInt() ?? 9;
      final String? stream = payload['stream']?.toString();

      if (phone.isNotEmpty && name.isNotEmpty && password.length >= 4) {
        try {
          final String deviceId = await DeviceService.getPersistentDeviceId();
          final String existingToken =
              await SessionService.getExistingSessionToken();
          final String sessionToken = existingToken.isNotEmpty
              ? existingToken
              : SessionService.generateUuidV4();
          final res = await SupabaseFailoverService.rpc(
            'register_student_strict',
            params: {
              'p_phone_number': phone,
              'p_full_name': name,
              'p_grade': grade,
              'p_stream': stream ?? (grade >= 11 ? 'Natural' : 'General'),
              'p_password': password,
              'p_session_token': sessionToken,
              'p_device_id': deviceId,
            },
          );
          if (res is Map &&
              (res['success'] == true ||
                  res['error_code'] == 'ALREADY_REGISTERED')) {
            syncSuccess = true;
          }
        } catch (e) {
          debugPrint('[OfflineManager] Pending registration RPC notice: $e');
        }
      } else {
        syncSuccess = true;
      }

      if (syncSuccess) {
        await prefs.setBool('has_pending_registration_sync', false);
        await prefs.remove('pending_registration_payload');
      }
    } catch (e) {
      debugPrint("[OfflineManager] Pending registration sync error: $e");
    }
  }
  // ==========================================
  // Question Package Storage & Retrieval
  // ==========================================

  static Future<void> saveQuestionPackage({
    required String unitId,
    required String title,
    required String subject,
    required int grade,
    required int unit,
    required List<QuestionModel> practiceQuestions,
    required List<QuestionModel> examQuestions,
  }) async {
    try {
      final clean = cleanKey(unitId);
      final prefs = await SharedPreferences.getInstance();

      final mcqs = practiceQuestions.where((q) => q.isMultipleChoice).toList();
      final tf = practiceQuestions.where((q) => q.isTrueFalse).toList();
      final blanks = practiceQuestions.where((q) => q.isBlankSpace).toList();
      final matching = practiceQuestions
          .where((q) => q.questionType == QuestionType.matching)
          .toList();

      final allUniqueQuestions = <String, QuestionModel>{};
      for (final q in practiceQuestions) {
        allUniqueQuestions[q.id] = q;
      }
      for (final q in examQuestions) {
        allUniqueQuestions[q.id] = q;
      }

      // Encode every question exactly once, then reuse the string.
      final Map<String, String> encoded = {};
      String enc(QuestionModel q) =>
          encoded.putIfAbsent(q.id, () => jsonEncode(q.toJson()));
      final practiceJson = practiceQuestions.map(enc).toList();
      final examJson = examQuestions.map(enc).toList();
      final mcqJson = mcqs.map(enc).toList();
      final tfJson = tf.map(enc).toList();
      final blankJson = blanks.map(enc).toList();
      final matchingJson = matching.map(enc).toList();
      final allJson = allUniqueQuestions.values.map(enc).toList();

      // Remove older per-type copies before writing the new ones.
      for (final t in const [
        'multiple_choice',
        'true_false',
        'blank_space',
        'matching'
      ]) {
        await prefs.remove('offline_q_${clean}_practice_$t');
      }

      // Independent keys -> write them all at the same time.
      await Future.wait([
        prefs.setStringList('offline_q_${clean}_practice_all', practiceJson),
        prefs.setStringList('offline_q_${clean}_exam', examJson),
        if (mcqJson.isNotEmpty)
          prefs.setStringList(
              'offline_q_${clean}_practice_multiple_choice', mcqJson),
        if (tfJson.isNotEmpty)
          prefs.setStringList(
              'offline_q_${clean}_practice_true_false', tfJson),
        if (blankJson.isNotEmpty)
          prefs.setStringList(
              'offline_q_${clean}_practice_blank_space', blankJson),
        if (matchingJson.isNotEmpty)
          prefs.setStringList(
              'offline_q_${clean}_practice_matching', matchingJson),
        prefs.setStringList('offline_questions_$clean', allJson),
      ]);

      int totalBytes = 0;
      for (final s in allJson) {
        totalBytes += utf8.encode(s).length;
      }

      final packageModel = OfflineQuestionPackage(
        unitId: clean,
        title: title,
        subject: subject,
        grade: grade,
        unit: unit,
        totalQuestions: allUniqueQuestions.length,
        mcqCount: mcqs.length,
        trueFalseCount: tf.length,
        blankCount: blanks.length,
        matchingCount: matching.length,
        examCount: examQuestions.length,
        downloadedAt: DateTime.now().millisecondsSinceEpoch,
        payloadSizeBytes: totalBytes > 0 ? totalBytes : 1024 * 18,
      );

      await prefs.setString(
          'offline_pkg_$clean', jsonEncode(packageModel.toJson()));

      final List<String> pkgIds =
          prefs.getStringList('offline_pkg_catalog_ids') ?? [];
      if (!pkgIds.contains(clean)) {
        pkgIds.add(clean);
        await prefs.setStringList('offline_pkg_catalog_ids', pkgIds);
      }

      await _addQuizDownloadId(clean);
      unawaited(warmQuestionImages(allUniqueQuestions.values.toList()));
      await addDownload(clean);

      if (practiceQuestions.isNotEmpty) {
        DownloadAnalyticsService.logDownload(
          contentType: 'practice_questions',
          grade: grade,
          subject: subject,
          unitNumber: unit,
          itemTitle: '$subject Unit $unit Practice Mode',
          questionCount: practiceQuestions.length,
        );
      }
      if (examQuestions.isNotEmpty) {
        DownloadAnalyticsService.logDownload(
          contentType: 'exam_mode',
          grade: grade,
          subject: subject,
          unitNumber: unit,
          itemTitle: '$subject Unit $unit Exam Mode',
          questionCount: examQuestions.length,
        );
      }

      _notifyListeners();
    } catch (e) {
      debugPrint('[OfflineManager] Error saving question package: $e');
    }
  }

  static Future<List<OfflineQuestionPackage>> getAllQuestionPackages() async {
    await init();
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> pkgIds =
          prefs.getStringList('offline_pkg_catalog_ids') ?? [];
      final List<OfflineQuestionPackage> list = [];

      for (final id in pkgIds) {
        final str = prefs.getString('offline_pkg_$id');
        if (str != null && str.isNotEmpty) {
          try {
            final pkg = OfflineQuestionPackage.fromJson(
                jsonDecode(str) as Map<String, dynamic>);

            final examList = prefs.getStringList('offline_q_${id}_exam');
            final practiceAll =
                prefs.getStringList('offline_q_${id}_practice_all') ??
                    prefs.getStringList('offline_questions_$id');
            final practiceMcq =
                prefs.getStringList('offline_q_${id}_practice_multiple_choice');
            final practiceTf =
                prefs.getStringList('offline_q_${id}_practice_true_false');
            final practiceBlank =
                prefs.getStringList('offline_q_${id}_practice_blank_space');
            final practiceMatching =
                prefs.getStringList('offline_q_${id}_practice_matching');

            final bool hasPracticeStorage =
                (practiceAll != null && practiceAll.isNotEmpty) ||
                    (practiceMcq != null && practiceMcq.isNotEmpty) ||
                    (practiceTf != null && practiceTf.isNotEmpty) ||
                    (practiceBlank != null && practiceBlank.isNotEmpty) ||
                    (practiceMatching != null && practiceMatching.isNotEmpty);

            int exactMcq = 0;
            int exactTf = 0;
            int exactBlank = 0;
            int exactMatching = 0;

            if (hasPracticeStorage) {
              exactMcq = practiceMcq?.length ??
                  (practiceAll != null
                      ? practiceAll
                          .where((s) => s.contains('"multiple_choice"'))
                          .length
                      : pkg.mcqCount);
              exactTf = practiceTf?.length ??
                  (practiceAll != null
                      ? practiceAll
                          .where((s) => s.contains('"true_false"'))
                          .length
                      : pkg.trueFalseCount);
              exactBlank = practiceBlank?.length ??
                  (practiceAll != null
                      ? practiceAll
                          .where((s) => s.contains('"blank_space"'))
                          .length
                      : pkg.blankCount);
              exactMatching = practiceMatching?.length ??
                  (practiceAll != null
                      ? practiceAll
                          .where((s) => s.contains('"matching"'))
                          .length
                      : pkg.matchingCount);
              if (exactMcq == 0 &&
                  exactTf == 0 &&
                  exactBlank == 0 &&
                  exactMatching == 0 &&
                  practiceAll != null) {
                exactMcq = practiceAll.length;
              }
            }

            final bool hasExamStorage = examList != null && examList.isNotEmpty;
            final int exactExam = hasExamStorage
                ? examList.length
                : (hasPracticeStorage ? 0 : pkg.examCount);

            final int total =
                (exactMcq + exactTf + exactBlank + exactMatching) +
                    (hasExamStorage ? exactExam : 0);

            if (hasPracticeStorage || hasExamStorage || total > 0) {
              list.add(OfflineQuestionPackage(
                unitId: pkg.unitId,
                title: pkg.title,
                subject: pkg.subject,
                grade: pkg.grade,
                unit: pkg.unit,
                totalQuestions: total > 0 ? total : pkg.totalQuestions,
                mcqCount: exactMcq,
                trueFalseCount: exactTf,
                blankCount: exactBlank,
                matchingCount: exactMatching,
                examCount: hasExamStorage ? exactExam : 0,
                downloadedAt: pkg.downloadedAt,
                payloadSizeBytes: pkg.payloadSizeBytes,
              ));
            }
          } catch (_) {}
        }
      }

      // Check legacy downloaded units (exclude `_note` / `_pdf` IDs strictly)
      for (final id in _downloadedUnitIds) {
        if (!pkgIds.contains(id) &&
            !id.endsWith('_note') &&
            !id.endsWith('_pdf')) {
          final genericList = prefs.getStringList('offline_questions_$id');
          final examList = prefs.getStringList('offline_q_${id}_exam');
          if ((genericList != null && genericList.isNotEmpty) ||
              (examList != null && examList.isNotEmpty)) {
            final parsed = _parseMetadata(id);
            final List<QuestionModel> questions = (genericList ?? [])
                .map((str) => QuestionModel.fromJson(
                    jsonDecode(str) as Map<String, dynamic>))
                .toList();

            final int examCount = examList?.length ?? 0;
            final int mcq = questions.where((q) => q.isMultipleChoice).length;
            final int tf = questions.where((q) => q.isTrueFalse).length;
            final int blanks = questions.where((q) => q.isBlankSpace).length;

            final pkg = OfflineQuestionPackage(
              unitId: id,
              title: 'Unit ${parsed['unit']} Question Set',
              subject: 'Curriculum',
              grade: parsed['grade']!,
              unit: parsed['unit']!,
              totalQuestions: questions.length + examCount,
              mcqCount: mcq,
              trueFalseCount: tf,
              blankCount: blanks,
              matchingCount: questions
                  .where((q) => q.questionType == QuestionType.matching)
                  .length,
              examCount: examCount,
              downloadedAt: DateTime.now().millisecondsSinceEpoch,
              payloadSizeBytes: (questions.length + examCount) * 450 + 1024,
            );
            list.add(pkg);
          }
        }
      }

      list.sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
      return list;
    } catch (e) {
      debugPrint('[OfflineManager] getAllQuestionPackages error: $e');
      return [];
    }
  }

  static Future<OfflineQuestionPackage?> getQuestionPackage(
      String unitId) async {
    await init();
    final clean = cleanKey(unitId);
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('offline_pkg_$clean');
      if (str != null && str.isNotEmpty) {
        return OfflineQuestionPackage.fromJson(
            jsonDecode(str) as Map<String, dynamic>);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> deleteQuestionPackage(String unitId) async {
    try {
      await init();
      final clean = cleanKey(unitId);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('offline_pkg_$clean');

      final List<String> pkgIds =
          prefs.getStringList('offline_pkg_catalog_ids') ?? [];
      pkgIds.remove(clean);
      await prefs.setStringList('offline_pkg_catalog_ids', pkgIds);

      await prefs.remove('offline_questions_$clean');
      await prefs.remove('offline_q_${clean}_exam');
      await prefs.remove('offline_q_${clean}_practice_all');
      await prefs.remove('offline_q_${clean}_practice_multiple_choice');
      await prefs.remove('offline_q_${clean}_practice_true_false');
      await prefs.remove('offline_q_${clean}_practice_blank_space');
      await prefs.remove('offline_q_${clean}_practice_matching');
      await prefs.remove('offline_metadata_$clean');
      await prefs.remove('quiz_session_progress_$clean');

      await _removeQuizDownloadId(clean);
      await removeDownload(clean);
      _notifyListeners();
    } catch (e) {
      debugPrint('[OfflineManager] deleteQuestionPackage error: $e');
    }
  }

  static Future<void> saveOfflineQuestions(
    String unitId,
    List<QuestionModel> questions, {
    int? grade,
    int? unit,
  }) async {
    try {
      final clean = cleanKey(unitId);
      final prefs = await SharedPreferences.getInstance();
      final List<String> jsonList =
          questions.map((q) => jsonEncode(q.toJson())).toList();
      await prefs.setStringList('offline_questions_$clean', jsonList);
      final parsed =
          _parseMetadata(clean, explicitGrade: grade, explicitUnit: unit);
      final metadata = OfflineMetadata(
        unitId: clean,
        grade: parsed['grade']!,
        unit: parsed['unit']!,
        downloadedAt: DateTime.now().millisecondsSinceEpoch,
        type: 'quiz',
      );
      await prefs.setString(
          'offline_metadata_$clean', jsonEncode(metadata.toJson()));
      await _addQuizDownloadId(clean);
      await addDownload(clean);
    } catch (_) {}
  }

  static String buildQuestionKey({
    required String unitId,
    required String mode,
    String? questionType,
  }) {
    final clean = cleanKey(unitId);
    if (mode == 'exam') {
      return '${clean}_exam';
    }
    if (questionType != null &&
        questionType.isNotEmpty &&
        questionType != 'all') {
      return '${clean}_practice_$questionType';
    }
    return '${clean}_practice_all';
  }
  static Future<void> saveOfflineQuestionsByMode({
    required String unitId,
    required String mode,
    String? questionType,
    required List<QuestionModel> questions,
    int? grade,
    int? unit,
    String? title,
    String? subject,
  }) async {
    try {
      final clean = cleanKey(unitId);
      final key = buildQuestionKey(
          unitId: unitId, mode: mode, questionType: questionType);
      final prefs = await SharedPreferences.getInstance();

      final Map<String, QuestionModel> uniqueMap = {};
      for (final q in questions) {
        uniqueMap[q.uniqueKey] = q;
      }

      final cleanQuestions = uniqueMap.values.toList();
      unawaited(warmQuestionImages(cleanQuestions));

      final List<String> jsonList =
          cleanQuestions.map((q) => jsonEncode(q.toJson())).toList();
      await prefs.setStringList('offline_q_$key', jsonList);
      await addDownload(key);

      final parsed =
          _parseMetadata(clean, explicitGrade: grade, explicitUnit: unit);
      final effectiveGrade = grade ?? parsed['grade'] ?? 9;
      final effectiveUnit = unit ?? parsed['unit'] ?? 1;
      final effectiveTitle = title ?? 'Unit $effectiveUnit Question Set';
      final effectiveSubject = subject ?? 'Curriculum';

      if (mode == 'practice') {
        final existingAllJson =
            prefs.getStringList('offline_q_${clean}_practice_all') ?? [];
        final Map<String, QuestionModel> combinedMap = {};
        for (final s in existingAllJson) {
          try {
            final q =
                QuestionModel.fromJson(jsonDecode(s) as Map<String, dynamic>);
            // Drop old copies of what was just downloaded, so questions that
            // were deleted in the database disappear from the phone too.
            final replaced = questionType == null ||
                questionType == 'all' ||
                (questionType == 'multiple_choice' && q.isMultipleChoice) ||
                (questionType == 'true_false' && q.isTrueFalse) ||
                (questionType == 'blank_space' && q.isBlankSpace) ||
                (questionType == 'matching' &&
                    q.questionType == QuestionType.matching);
            if (!replaced) combinedMap[q.uniqueKey] = q;
          } catch (_) {}
        }
        if (questionType == null || questionType == 'all') {
          for (final t in const [
            'multiple_choice',
            'true_false',
            'blank_space',
            'matching'
          ]) {
            await prefs.remove('offline_q_${clean}_practice_$t');
          }
        }
        for (final q in cleanQuestions) {
          combinedMap[q.uniqueKey] = q;
        }
        final combinedList = combinedMap.values.toList();
        final combinedJson =
            combinedList.map((q) => jsonEncode(q.toJson())).toList();
        await prefs.setStringList(
            'offline_q_${clean}_practice_all', combinedJson);
        await prefs.setStringList('offline_questions_$clean', combinedJson);
      }

      final examList = prefs.getStringList('offline_q_${clean}_exam');
      final practiceAll =
          prefs.getStringList('offline_q_${clean}_practice_all');
      final practiceMcq =
          prefs.getStringList('offline_q_${clean}_practice_multiple_choice');
      final practiceTf =
          prefs.getStringList('offline_q_${clean}_practice_true_false');
      final practiceBlank =
          prefs.getStringList('offline_q_${clean}_practice_blank_space');
      final practiceMatching =
          prefs.getStringList('offline_q_${clean}_practice_matching');

      int mcqCount = practiceMcq?.length ??
          (practiceAll != null
              ? practiceAll.where((s) => s.contains('"multiple_choice"')).length
              : 0);
      int tfCount = practiceTf?.length ??
          (practiceAll != null
              ? practiceAll.where((s) => s.contains('"true_false"')).length
              : 0);
      int blankCount = practiceBlank?.length ??
          (practiceAll != null
              ? practiceAll.where((s) => s.contains('"blank_space"')).length
              : 0);
      int matchingCount = practiceMatching?.length ??
          (practiceAll != null
              ? practiceAll.where((s) => s.contains('"matching"')).length
              : 0);
      int examCount = examList?.length ?? 0;

      if (mode == 'exam') {
        examCount = cleanQuestions.length;
      } else if (mode == 'practice') {
        if (questionType == 'multiple_choice') {
          mcqCount = cleanQuestions.length;
        } else if (questionType == 'true_false') {
          tfCount = cleanQuestions.length;
        } else if (questionType == 'blank_space') {
          blankCount = cleanQuestions.length;
        } else if (questionType == 'matching') {
          matchingCount = cleanQuestions.length;
        } else {
          mcqCount = cleanQuestions.where((q) => q.isMultipleChoice).length;
          tfCount = cleanQuestions.where((q) => q.isTrueFalse).length;
          blankCount = cleanQuestions.where((q) => q.isBlankSpace).length;
          matchingCount = cleanQuestions
              .where((q) => q.questionType == QuestionType.matching)
              .length;
        }
      }

      final int totalQ =
          (mcqCount + tfCount + blankCount + matchingCount) + examCount;

      final packageModel = OfflineQuestionPackage(
        unitId: clean,
        title: effectiveTitle,
        subject: effectiveSubject,
        grade: effectiveGrade,
        unit: effectiveUnit,
        totalQuestions: totalQ,
        mcqCount: mcqCount,
        trueFalseCount: tfCount,
        blankCount: blankCount,
        matchingCount: matchingCount,
        examCount: examCount,
        downloadedAt: DateTime.now().millisecondsSinceEpoch,
        payloadSizeBytes: (totalQ * 450) + 1024,
      );

      await prefs.setString(
          'offline_pkg_$clean', jsonEncode(packageModel.toJson()));
      final List<String> pkgIds =
          prefs.getStringList('offline_pkg_catalog_ids') ?? [];
      if (!pkgIds.contains(clean)) {
        pkgIds.add(clean);
        await prefs.setStringList('offline_pkg_catalog_ids', pkgIds);
      }

      await _addQuizDownloadId(clean);
      await addDownload(clean);
      _notifyListeners();
    } catch (e) {
      debugPrint('[OfflineManager] Error saving questions by mode: $e');
    }
  }

  static Future<List<QuestionModel>> getOfflineQuestionsByMode({
    required String unitId,
    required String mode,
    String? questionType,
  }) async {
    await init();
    if (await isExpired(unitId, mode: 'quiz')) {
      debugPrint(
          '[OfflineManager] Offline $mode questions for $unitId expired. Access locked.');
      return [];
    }
    final clean = cleanKey(unitId);
    final key = buildQuestionKey(
        unitId: unitId, mode: mode, questionType: questionType);
    try {
      final prefs = await SharedPreferences.getInstance();

      if (mode == 'exam') {
        final examList = prefs.getStringList('offline_q_${clean}_exam');
        if (examList != null && examList.isNotEmpty) {
          return examList
              .map((str) => QuestionModel.fromJson(
                  jsonDecode(str) as Map<String, dynamic>))
              .toList();
        }
        return [];
      }

      List<String>? jsonList = prefs.getStringList('offline_q_$key');

      if (questionType != null &&
          questionType.isNotEmpty &&
          questionType != 'all') {
        if (jsonList != null && jsonList.isNotEmpty) {
          return jsonList
              .map((str) => QuestionModel.fromJson(
                  jsonDecode(str) as Map<String, dynamic>))
              .toList();
        }
        final allPracticeKey = buildQuestionKey(
            unitId: unitId, mode: 'practice', questionType: 'all');
        final allList = prefs.getStringList('offline_q_$allPracticeKey');
        if (allList != null && allList.isNotEmpty) {
          final allQuestions = allList
              .map((str) => QuestionModel.fromJson(
                  jsonDecode(str) as Map<String, dynamic>))
              .toList();
          final filtered = allQuestions.where((q) {
            if (questionType == 'multiple_choice') return q.isMultipleChoice;
            if (questionType == 'true_false') return q.isTrueFalse;
            if (questionType == 'blank_space') return q.isBlankSpace;
            if (questionType == 'matching') {
              return q.questionType == QuestionType.matching;
            }
            return true;
          }).toList();
          if (filtered.isNotEmpty) return filtered;
        }
      }

      if (jsonList == null || jsonList.isEmpty) {
        final allPracticeKey = buildQuestionKey(
            unitId: unitId, mode: 'practice', questionType: 'all');
        jsonList = prefs.getStringList('offline_q_$allPracticeKey');
      }

      if (jsonList == null || jsonList.isEmpty) {
        final Map<String, QuestionModel> aggregated = {};
        for (final subType in [
          'multiple_choice',
          'true_false',
          'blank_space',
          'matching'
        ]) {
          final subList =
              prefs.getStringList('offline_q_${clean}_practice_$subType');
          if (subList != null && subList.isNotEmpty) {
            for (final s in subList) {
              try {
                final q = QuestionModel.fromJson(
                    jsonDecode(s) as Map<String, dynamic>);
                aggregated[q.uniqueKey] = q;
              } catch (_) {}
            }
          }
        }
        if (aggregated.isNotEmpty) {
          final res = aggregated.values.toList();
          await prefs.setStringList('offline_q_${clean}_practice_all',
              res.map((q) => jsonEncode(q.toJson())).toList());
          return res;
        }
      }

      if (jsonList == null || jsonList.isEmpty) {
        final generic = await getOfflineQuestions(clean);
        if (generic.isNotEmpty) {
          final examList = prefs.getStringList('offline_q_${clean}_exam') ?? [];
          final examKeys = <String>{};
          for (final eStr in examList) {
            try {
              final eq = QuestionModel.fromJson(
                  jsonDecode(eStr) as Map<String, dynamic>);
              examKeys.add(eq.uniqueKey);
              if (eq.id.isNotEmpty) examKeys.add(eq.id);
            } catch (_) {}
          }

          final practiceOnly = generic.where((q) {
            if (examKeys.contains(q.uniqueKey) || examKeys.contains(q.id)) {
              return false;
            }
            if (q.year != null && q.year!.isNotEmpty) return false;
            if (q.examCategory != null && q.examCategory!.isNotEmpty) {
              return false;
            }
            return true;
          }).toList();

          if (practiceOnly.isNotEmpty) {
            if (questionType != null &&
                questionType.isNotEmpty &&
                questionType != 'all') {
              final filtered = practiceOnly.where((q) {
                if (questionType == 'multiple_choice') {
                  return q.isMultipleChoice;
                }
                if (questionType == 'true_false') return q.isTrueFalse;
                if (questionType == 'blank_space') return q.isBlankSpace;
                if (questionType == 'matching') {
                  return q.questionType == QuestionType.matching;
                }
                return true;
              }).toList();
              if (filtered.isNotEmpty) return filtered;
            }
            return practiceOnly;
          }
        }
      }

      if (jsonList != null && jsonList.isNotEmpty) {
        return jsonList
            .map((str) =>
                QuestionModel.fromJson(jsonDecode(str) as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('[OfflineManager] Error getting questions by mode: $e');
      return [];
    }
  }

  static Future<bool> hasOfflineQuestionsByMode({
    required String unitId,
    required String mode,
    String? questionType,
  }) async {
    await init();
    final clean = cleanKey(unitId);
    final key = buildQuestionKey(
        unitId: unitId, mode: mode, questionType: questionType);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mode == 'exam') {
        final examList = prefs.getStringList('offline_q_${clean}_exam');
        return examList != null && examList.isNotEmpty;
      }

      final list = prefs.getStringList('offline_q_$key');
      if (list != null && list.isNotEmpty) return true;

      final allPracticeKey = buildQuestionKey(
          unitId: unitId, mode: 'practice', questionType: 'all');
      final allList = prefs.getStringList('offline_q_$allPracticeKey');
      if (allList != null && allList.isNotEmpty) {
        if (questionType == null || questionType == 'all') return true;
        return allList.any((str) => str.contains('"$questionType"'));
      }

      for (final subType in [
        'multiple_choice',
        'true_false',
        'blank_space',
        'matching'
      ]) {
        final subList =
            prefs.getStringList('offline_q_${clean}_practice_$subType');
        if (subList != null && subList.isNotEmpty) {
          if (questionType == null ||
              questionType == 'all' ||
              questionType == subType) {
            return true;
          }
        }
      }

      final generic = prefs.getStringList('offline_questions_$clean');
      if (generic != null && generic.isNotEmpty) return true;

      return false;
    } catch (_) {
      return false;
    }
  }
  // ==========================================
  // Dedicated Sandboxed & Protected Offline Storage
  // ==========================================

  static Future<Directory> getProtectedDirectory(String subPath) async {
    final baseDir = await getApplicationDocumentsDirectory();
    final targetDir = Directory('${baseDir.path}/$subPath');
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    try {
      final noMedia = File('${targetDir.path}/.nomedia');
      if (!await noMedia.exists()) {
        await noMedia.create(recursive: true);
      }
    } catch (_) {}
    return targetDir;
  }

  static String resolveDirectMediaUrl(String rawUrl) {
    final String url = rawUrl.trim();
    if (url.contains('drive.google.com') || url.contains('docs.google.com')) {
      final reg1 = RegExp(r'file/d/([a-zA-Z0-9_-]+)');
      final reg2 = RegExp(r'[?&]id=([a-zA-Z0-9_-]+)');
      final match = reg1.firstMatch(url) ?? reg2.firstMatch(url);
      if (match != null) {
        final id = match.group(1);
        return 'https://drive.google.com/uc?export=download&id=$id&confirm=t';
      }
    }
    return url;
  }

  static Future<OfflinePdfModel?> downloadAndSavePdfFile({
    required String unitId,
    required String pdfUrl,
    required String title,
    String? subject,
    int? grade,
    int? unit,
    Function(double progress, int received, int total)? onProgress,
  }) async {
    try {
      await init();
      final clean = cleanKey(unitId);
      String localPath = '';
      int fileSize = 0;

      final resolvedUrl = resolveDirectMediaUrl(pdfUrl);

      if (!kIsWeb && resolvedUrl.isNotEmpty) {
        final downloadsDir = await getProtectedDirectory('downloads/pdfs');
        final file = File('${downloadsDir.path}/$clean.pdf');

        // Always request a new copy. The old file is replaced only after the
        // new one has arrived completely.
        final uri = Uri.parse(resolvedUrl);
        final client = HuggingFaceService.createClient(
          connectionTimeout: const Duration(seconds: 30),
        );
        try {
          final request = http.Request('GET', uri);
          HuggingFaceService.applyHeaders(request);
          final response =
              await client.send(request).timeout(const Duration(seconds: 50));

          if (response.statusCode >= 200 && response.statusCode < 300) {
            final total = response.contentLength ?? 0;
            final tmpFile = File('${downloadsDir.path}/$clean.pdf.tmp');
            if (await tmpFile.exists()) {
              await tmpFile.delete();
            }
            // Stream straight to disk (no giant in-memory list) and only
            // notify the UI ~12x per second so the download never stalls.
            final sink = tmpFile.openWrite();
            int received = 0;
            int lastTick = 0;
            try {
              await for (final chunk in response.stream) {
                sink.add(chunk);
                received += chunk.length;
                final now = DateTime.now().millisecondsSinceEpoch;
                if (now - lastTick >= 80) {
                  lastTick = now;
                  final progress =
                      total > 0 ? (received / total).clamp(0.05, 0.98) : 0.5;
                  onProgress?.call(progress, received, total);
                }
              }
              await sink.flush();
            } finally {
              await sink.close();
            }

            fileSize = received;
            if (fileSize <= 0) {
              if (await tmpFile.exists()) await tmpFile.delete();
              throw StateError('The downloaded PDF was empty.');
            }
            if (await file.exists()) {
              await file.delete();
            }
            await tmpFile.rename(file.path);
            localPath = file.path;
            onProgress?.call(1.0, fileSize, fileSize);
          } else {
            throw StateError(
                'Could not download PDF file (${response.statusCode}).');
          }
        } finally {
          client.close();
        }
      }

      final model = OfflinePdfModel(
        unitId: clean,
        pdfUrl: pdfUrl,
        localPath: localPath,
        title: title,
        subject: subject ?? 'General',
        grade: grade ?? 9,
        unit: unit ?? 1,
        fileSize: fileSize > 0 ? fileSize : 1024 * 350,
        downloadedAt: DateTime.now().millisecondsSinceEpoch,
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('offline_pdf_$clean', jsonEncode(model.toJson()));

      final List<String> ids =
          prefs.getStringList('offline_pdf_catalog_ids') ?? [];
      if (!ids.contains(clean)) {
        ids.add(clean);
        await prefs.setStringList('offline_pdf_catalog_ids', ids);
      }

      await _addNoteDownloadId(clean);
      await addDownload(clean);

      DownloadAnalyticsService.logDownload(
        contentType: 'pdf_note',
        grade: grade ?? 9,
        subject: subject ?? 'Curriculum',
        unitNumber: unit ?? 1,
        itemTitle: title,
      );

      _notifyListeners();
      return model;
    } catch (e) {
      debugPrint('[OfflineManager] downloadAndSavePdfFile error: $e');
      rethrow;
    }
  }

  static Future<void> saveOfflinePdf({
    required String unitId,
    required String pdfUrl,
    String? title,
    String? summary,
    int? grade,
    int? unit,
    String? subject,
  }) async {
    await downloadAndSavePdfFile(
      unitId: unitId,
      pdfUrl: pdfUrl,
      title: title ?? 'Curriculum Short Note PDF',
      subject: subject,
      grade: grade,
      unit: unit,
    );
  }

  static Future<OfflinePdfModel?> getOfflinePdfModel(
    String unitId, {
    bool checkExpiry = false,
  }) async {
    await init();
    if (checkExpiry && await isExpired(unitId, mode: 'note')) {
      return null;
    }
    final clean = cleanKey(unitId);
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('offline_pdf_$clean');
      if (str != null && str.isNotEmpty) {
        return OfflinePdfModel.fromJson(
            jsonDecode(str) as Map<String, dynamic>);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<List<OfflinePdfModel>> getAllOfflinePdfs() async {
    await init();
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> ids =
          prefs.getStringList('offline_pdf_catalog_ids') ?? [];
      final List<OfflinePdfModel> list = [];
      for (final id in ids) {
        final str = prefs.getString('offline_pdf_$id');
        if (str != null && str.isNotEmpty) {
          try {
            final model = OfflinePdfModel.fromJson(
                jsonDecode(str) as Map<String, dynamic>);
            list.add(model);
          } catch (_) {}
        }
      }
      list.sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
      return list;
    } catch (e) {
      debugPrint('[OfflineManager] getAllOfflinePdfs error: $e');
      return [];
    }
  }

  static Future<void> deleteOfflinePdf(String unitId) async {
    try {
      await init();
      final clean = cleanKey(unitId);
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('offline_pdf_$clean');
      if (str != null) {
        try {
          final data = jsonDecode(str) as Map<String, dynamic>;
          final localPath = data['localPath']?.toString() ?? '';
          if (localPath.isNotEmpty && !kIsWeb) {
            final file = File(localPath);
            if (await file.exists()) {
              await file.delete();
            }
          }
        } catch (_) {}
      }

      if (!kIsWeb) {
        try {
          final pdfsDir = await getProtectedDirectory('downloads/pdfs');
          final pdfFile1 = File('${pdfsDir.path}/$clean.pdf');
          if (await pdfFile1.exists()) await pdfFile1.delete();

          final legacyDir = await getProtectedDirectory('downloads');
          final pdfFile2 = File('${legacyDir.path}/$clean.pdf');
          if (await pdfFile2.exists()) await pdfFile2.delete();
        } catch (_) {}
      }

      await prefs.remove('offline_pdf_$clean');
      final List<String> ids =
          prefs.getStringList('offline_pdf_catalog_ids') ?? [];
      ids.remove(clean);
      await prefs.setStringList('offline_pdf_catalog_ids', ids);

      await _removeNoteDownloadId(clean);
      await removeDownload(clean);
      _notifyListeners();
    } catch (e) {
      debugPrint('[OfflineManager] deleteOfflinePdf error: $e');
    }
  }

  static Future<bool> hasOfflinePdf(String unitId) async {
    await init();
    final clean = cleanKey(unitId);
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.containsKey('offline_pdf_$clean');
    } catch (_) {
      return false;
    }
  }

  static Future<List<QuestionModel>> getOfflineQuestions(String unitId) async {
    await init();
    final bool tamperOk = await DeviceService.verifyOfflineTamperIntegrity();
    if (!tamperOk) return [];
    if (await isExpired(unitId, mode: 'quiz')) {
      debugPrint(
          '[OfflineManager] Offline questions for $unitId expired. Access blocked.');
      return [];
    }
    final clean = cleanKey(unitId);
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String>? jsonList =
          prefs.getStringList('offline_questions_$clean');
      if (jsonList == null || jsonList.isEmpty) return [];
      return jsonList
          .map((str) =>
              QuestionModel.fromJson(jsonDecode(str) as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveOfflineNotes(
    String unitId,
    List<Map<String, dynamic>> notes, {
    int? grade,
    int? unit,
  }) async {
    try {
      final cleanId = cleanKey(unitId);
      final prefs = await SharedPreferences.getInstance();
      final List<String> jsonList = notes.map((n) => jsonEncode(n)).toList();
      await prefs.setStringList('offline_notes_$cleanId', jsonList);

      final parsed =
          _parseMetadata(cleanId, explicitGrade: grade, explicitUnit: unit);
      final metadata = OfflineMetadata(
        unitId: cleanId,
        grade: parsed['grade']!,
        unit: parsed['unit']!,
        downloadedAt: DateTime.now().millisecondsSinceEpoch,
        type: 'note',
      );
      await prefs.setString(
          'offline_metadata_$cleanId', jsonEncode(metadata.toJson()));
      await _addNoteDownloadId(cleanId);
      await addDownload(cleanId);
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> getOfflineNotes(
      String unitId) async {
    await init();
    final bool tamperOk = await DeviceService.verifyOfflineTamperIntegrity();
    if (!tamperOk) return [];
    if (await isExpired(unitId, mode: 'note')) {
      debugPrint(
          '[OfflineManager] Offline notes for $unitId expired. Access blocked.');
      return [];
    }
    final cleanId = cleanKey(unitId);
    try {
      final prefs = await SharedPreferences.getInstance();
      List<String>? jsonList = prefs.getStringList('offline_notes_$cleanId');
      if (jsonList == null || jsonList.isEmpty) {
        jsonList = prefs.getStringList('offline_notes_${cleanId}_notes');
      }

      if (jsonList == null || jsonList.isEmpty) {
        return [];
      }
      return jsonList
          .map((str) => Map<String, dynamic>.from(jsonDecode(str) as Map))
          .toList();
    } catch (e) {
      debugPrint(
          '[OfflineManager] Error reading offline notes for $unitId: $e');
      return [];
    }
  }

  static Future<bool> hasOfflineQuestions(String unitId) async {
    await init();
    final cleanId = cleanKey(unitId);
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String>? jsonList =
          prefs.getStringList('offline_questions_$cleanId');
      return jsonList != null && jsonList.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<OfflineMetadata?> getOfflineMetadata(String unitId) async {
    await init();
    final cleanId = cleanKey(unitId);
    try {
      final prefs = await SharedPreferences.getInstance();
      String? metadataStr = prefs.getString('offline_metadata_$cleanId');
      if (metadataStr == null) {
        metadataStr = prefs.getString('offline_metadata_${cleanId}_notes');
      }
      if (metadataStr == null) {
        final hasNotes =
            prefs.getStringList('offline_notes_$cleanId') != null ||
                prefs.getStringList('offline_notes_${cleanId}_notes') != null;
        if (hasNotes) {
          final parsed = _parseMetadata(cleanId);
          return OfflineMetadata(
            unitId: cleanId,
            grade: parsed['grade']!,
            unit: parsed['unit']!,
            downloadedAt: DateTime.now().millisecondsSinceEpoch,
            type: 'note',
          );
        }
        return null;
      }
      final decoded = jsonDecode(metadataStr) as Map<String, dynamic>;
      if (!decoded.containsKey('type')) {
        final hasNotes =
            prefs.getStringList('offline_notes_$cleanId') != null ||
                prefs.getStringList('offline_notes_${cleanId}_notes') != null;
        decoded['type'] = hasNotes ? 'note' : 'quiz';
      }
      return OfflineMetadata.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }
  static Future<void> init() async {
    if (_isLoaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('downloaded_unit_ids');
      if (list != null) {
        _downloadedUnitIds.clear();
        for (final item in list) {
          _downloadedUnitIds.add(cleanKey(item));
        }
      }
      final noteList = prefs.getStringList('downloaded_note_ids') ?? [];
      _downloadedNoteIds
        ..clear()
        ..addAll(noteList.map(cleanKey));
      for (final pid in prefs.getStringList('offline_pdf_catalog_ids') ?? []) {
        _downloadedNoteIds.add(cleanKey(pid));
      }

      final quizList = prefs.getStringList('downloaded_quiz_ids') ?? [];
      _downloadedQuizIds
        ..clear()
        ..addAll(quizList.map(cleanKey));
      for (final qid in prefs.getStringList('offline_pkg_catalog_ids') ?? []) {
        _downloadedQuizIds.add(cleanKey(qid));
      }

      _isLoaded = true;
      await syncPendingRegistration();
    } catch (_) {
      _isLoaded = true;
    }
  }

  static Future<void> _addNoteDownloadId(String noteId) async {
    await init();
    final clean = cleanKey(noteId);
    _downloadedNoteIds.add(clean);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          'downloaded_note_ids', _downloadedNoteIds.toList());
    } catch (_) {}
  }

  static Future<void> _removeNoteDownloadId(String noteId) async {
    await init();
    final clean = cleanKey(noteId);
    _downloadedNoteIds.remove(clean);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          'downloaded_note_ids', _downloadedNoteIds.toList());
    } catch (_) {}
  }

  static Future<void> _addQuizDownloadId(String quizId) async {
    await init();
    final clean = cleanKey(quizId);
    _downloadedQuizIds.add(clean);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          'downloaded_quiz_ids', _downloadedQuizIds.toList());
    } catch (_) {}
  }

  static Future<void> _removeQuizDownloadId(String quizId) async {
    await init();
    final clean = cleanKey(quizId);
    _downloadedQuizIds.remove(clean);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          'downloaded_quiz_ids', _downloadedQuizIds.toList());
    } catch (_) {}
  }

  static Future<Set<String>> getDownloadedNoteIds() async {
    await init();
    return Set<String>.from(_downloadedNoteIds);
  }

  static Future<Set<String>> getDownloadedQuizIds() async {
    await init();
    return Set<String>.from(_downloadedQuizIds);
  }

  static Future<bool> isExpired(String unitId, {String? mode}) async {
    final parsed = _parseMetadata(unitId);
    final unitNum = parsed['unit'] ?? 1;
    if (unitNum <= 1) return false;

    await SubscriptionService.init();

    String? subject;
    final subjMatch = RegExp(
      r'^g\d+_([a-z0-9_]+?)_u\d+',
      caseSensitive: false,
    ).firstMatch(unitId.trim());
    if (subjMatch != null) {
      subject = subjMatch.group(1);
    }

    final grade = parsed['grade'] ?? 9;
    final lower = unitId.toLowerCase();
    final isNote = mode == 'note' ||
        lower.endsWith('_note') ||
        lower.endsWith('_notes') ||
        lower.endsWith('_pdf');

    if (isNote) {
      return !SubscriptionService.isPdfUnitAccessibleSync(
        grade,
        unitNum,
        subject: subject,
      );
    }
    return !SubscriptionService.isQuizUnitAccessibleSync(
      grade,
      unitNum,
      subject: subject,
    );
  }

  static Future<Set<String>> getDownloadedUnitIds() async {
    await init();
    return _downloadedUnitIds.map((id) => cleanKey(id)).toSet();
  }

  static bool isDownloadedSync(String id) {
    final cleanId = cleanKey(id);
    return _downloadedUnitIds.contains(cleanId) ||
        _downloadedUnitIds.contains('${cleanId}_notes');
  }

  static Future<bool> isDownloaded(String id) async {
    await init();
    final cleanId = cleanKey(id);
    return _downloadedUnitIds.contains(cleanId) ||
        _downloadedUnitIds.contains('${cleanId}_notes');
  }

  static Future<void> addDownload(String id) async {
    await init();
    final cleanId = cleanKey(id);
    _downloadedUnitIds.remove('${cleanId}_notes');
    _downloadedUnitIds.add(cleanId);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          'downloaded_unit_ids', _downloadedUnitIds.toList());
    } catch (_) {}
    _notifyListeners();
  }

  static Future<void> removeDownload(String id) async {
    await init();
    final cleanId = cleanKey(id);
    _downloadedUnitIds.remove(cleanId);
    _downloadedUnitIds.remove('${cleanId}_notes');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          'downloaded_unit_ids', _downloadedUnitIds.toList());
    } catch (_) {}
    _notifyListeners();
  }

  static void addListener(VoidCallback listener) {
    _listeners.add(listener);
  }

  static void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  static void _notifyListeners() {
    for (final listener in _listeners) {
      try {
        listener();
      } catch (_) {}
    }
  }

  static Future<bool> isNetworkAvailable() async {
    try {
      final List<ConnectivityResult> results =
          await Connectivity().checkConnectivity();
      return !results.contains(ConnectivityResult.none);
    } catch (e) {
      debugPrint('Connectivity check error: $e');
      return true;
    }
  }

  static Future<Map<String, int>> getStorageUsageBytes() async {
    final pdfs = await getAllOfflinePdfs();
    final pkgs = await getAllQuestionPackages();
    final videos = await getOfflineVideos();

    final int pdfBytes = pdfs.fold(0, (sum, p) => sum + p.fileSize);
    final int pkgBytes = pkgs.fold(0, (sum, p) => sum + p.payloadSizeBytes);
    final int videoBytes = videos.fold(0, (sum, v) => sum + (v.fileSize ?? 0));

    return {
      'pdfBytes': pdfBytes,
      'questionBytes': pkgBytes,
      'videoBytes': videoBytes,
      'totalBytes': pdfBytes + pkgBytes + videoBytes,
    };
  }

  /// Delete ALL offline downloads: PDFs, Question Packages, Videos, Entrance Exams,
  /// cached HF JSONs, local quiz progress/scores, and physical cached directories.
  static Future<void> deleteAllDownloads() async {
    try {
      final pdfs = await getAllOfflinePdfs();
      for (final pdf in pdfs) {
        await deleteOfflinePdf(pdf.unitId);
      }
      final pkgs = await getAllQuestionPackages();
      for (final pkg in pkgs) {
        await deleteQuestionPackage(pkg.unitId);
      }
      final videos = await getOfflineVideos();
      for (final v in videos) {
        await removeOfflineVideo(v.id);
      }

      await EntranceExamDb.clearAllOfflineData();
      await ContentLinkCache.clearAll();

      if (!kIsWeb) {
        try {
          final baseDir = await getApplicationDocumentsDirectory();
          for (final sub in [
            'downloads',
            'cached_images',
            'banner_cache',
          ]) {
            final dir = Directory('${baseDir.path}/$sub');
            if (await dir.exists()) {
              await dir.delete(recursive: true);
            }
          }
        } catch (e) {
          debugPrint('[OfflineManager] Physical directory cleanup notice: $e');
        }
      }

      final prefs = await SharedPreferences.getInstance();
      const exactKeys = [
        'downloaded_unit_ids',
        'downloaded_note_ids',
        'downloaded_quiz_ids',
        'offline_pdf_catalog_ids',
        'offline_pkg_catalog_ids',
        'offline_video_ids',
        'last_study_date',
        'study_streak_days',
        'cached_tutorial_videos_v2',
        'download_analytics_local_records_v1',
        'offline_sync_queue_v1',
      ];
      for (final k in exactKeys) {
        await prefs.remove(k);
      }

      for (final key in prefs.getKeys().toList()) {
        if (key.startsWith('offline_q_') ||
            key.startsWith('offline_pkg_') ||
            key.startsWith('offline_pdf_') ||
            key.startsWith('offline_questions_') ||
            key.startsWith('offline_notes_') ||
            key.startsWith('offline_metadata_') ||
            key.startsWith('offline_video_') ||
            key.startsWith('quiz_session_progress_') ||
            key.startsWith('best_score_') ||
            key.startsWith('exam_score_') ||
            key.startsWith('quiz_score_') ||
            key.startsWith('quiz_attempt_count_') ||
            key.startsWith('watched_count_') ||
            key.startsWith('img_cache_') ||
            key.startsWith('cached_subject_covers_') ||
            key.startsWith('cached_videos_') ||
            key.startsWith('cached_subject_videos_') ||
            key.startsWith('cached_hf_unit_q_json_') ||
            key.startsWith('last_progress_sync_')) {
          await prefs.remove(key);
        }
      }

      _downloadedUnitIds.clear();
      _downloadedNoteIds.clear();
      _downloadedQuizIds.clear();
      _memoryImageCache.clear();
      _notifyListeners();
    } catch (e) {
      debugPrint('[OfflineManager] deleteAllDownloads error: $e');
    }
  }
  static Future<void> saveOfflineVideo(VideoModel video) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String jsonStr = jsonEncode(video.toJson());
      await prefs.setString('offline_video_${video.id}', jsonStr);

      final List<String> list = prefs.getStringList('offline_video_ids') ?? [];
      if (!list.contains(video.id)) {
        list.add(video.id);
        await prefs.setStringList('offline_video_ids', list);
      }
      _notifyListeners();
    } catch (e) {
      debugPrint('Error saving offline video: $e');
    }
  }

  /// Downloads video file and 16:9 cover thumbnail (using Hugging Face Token + Proxy Bypass)
  static Future<VideoModel> downloadAndSaveVideo(
    VideoModel video, {
    Function(double progress, int bytesReceived, int totalBytes)? onProgress,
  }) async {
    VideoModel updatedVideo = video;
    String localPath = '';
    String localThumbPath = video.localThumbnailPath ?? '';
    int fileSize = 0;

    VideoModel effectiveVideo = video;
    String downloadTargetUrl = effectiveVideo.downloadUrl.trim();

    final bool hasConn = await isNetworkAvailable();
    if (hasConn) {
      try {
        Map<String, dynamic>? dbRow;
        try {
          dbRow = await SupabaseFailoverService.client
              .from('learning_contents')
              .select(
                  'id, video_url, play_link, download_url, youtube_video_id, storage_path')
              .eq('id', video.id)
              .maybeSingle()
              .timeout(const Duration(seconds: 6));
        } catch (_) {
          try {
            dbRow = await SupabaseFailoverService.client
                .from('learning_contents')
                .select(
                    'id, video_url, play_link, youtube_video_id, storage_path')
                .eq('id', video.id)
                .maybeSingle()
                .timeout(const Duration(seconds: 6));
          } catch (_) {}
        }

        if (dbRow == null &&
            downloadTargetUrl.isEmpty &&
            effectiveVideo.isDownloadBlocked) {
          throw Exception('ይህ video download እንዳይሆን ተደርጓል።');
        }

        if (dbRow == null && downloadTargetUrl.isEmpty) {
          throw Exception(
              'ይህ ቪዲዮ በዳታቤዝ ውስጥ አልተገኘም! (Video not found in database)');
        }

        if (dbRow != null) {
          final String? dbPlayLink = (dbRow['play_link'] as String?)?.trim();
          final String? dbDownloadLink =
              (dbRow['download_url'] as String?)?.trim();
          final String? dbUrl = (dbRow['video_url'] as String?)?.trim();
          final String? dbYtId = (dbRow['youtube_video_id'] as String?)?.trim();
          final String? dbStorage = (dbRow['storage_path'] as String?)?.trim();

          effectiveVideo = effectiveVideo.copyWith(
            playLink: (dbPlayLink != null && dbPlayLink.isNotEmpty)
                ? dbPlayLink
                : effectiveVideo.playLink,
            downloadLink: (dbDownloadLink != null && dbDownloadLink.isNotEmpty)
                ? dbDownloadLink
                : effectiveVideo.downloadLink,
            videoUrl: (dbUrl != null && dbUrl.isNotEmpty)
                ? dbUrl
                : effectiveVideo.videoUrl,
            storagePath: (dbStorage != null && dbStorage.isNotEmpty)
                ? dbStorage
                : effectiveVideo.storagePath,
            youtubeVideoId: (dbYtId != null && dbYtId.isNotEmpty)
                ? dbYtId
                : effectiveVideo.youtubeVideoId,
          );
          downloadTargetUrl = effectiveVideo.downloadUrl.trim();
        }
      } catch (e) {
        if (e.toString().contains('Video not found') ||
            e.toString().contains('ቪዲዮ') ||
            e.toString().contains('download እንዳይሆን') ||
            e.toString().contains('empty in database')) {
          rethrow;
        }
        debugPrint('[OfflineManager] DB presence check warning: $e');
      }
    }

    if (downloadTargetUrl.isEmpty) {
      if (effectiveVideo.isDownloadBlocked) {
        throw Exception('ይህ video download እንዳይሆን ተደርጓል።');
      }
      throw Exception(
          'ይህ ቪዲዮ በዳታቤዝ ውስጥ ገና አልተጫነም! (Video download link is not available)');
    }

    if (!downloadTargetUrl.startsWith('http')) {
      throw Exception(
          'ይህ ቪዲዮ በዳታቤዝ ውስጥ ገና አልተጫነም! (Video download link is not available)');
    }

    final String cleanId = video.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

    if (!kIsWeb) {
      // 1. Cover image downloads IN PARALLEL with the video (never blocks it).
      final String coverUrl = effectiveVideo.effectiveCoverUrl;
      final Future<void> coverTask = () async {
        if (coverUrl.isEmpty || !coverUrl.startsWith('http')) return;
        try {
          final thumbResponse = await HuggingFaceService.get(
            coverUrl,
            timeout: const Duration(seconds: 20),
          );
          if (thumbResponse.statusCode >= 200 &&
              thumbResponse.statusCode < 300 &&
              thumbResponse.bodyBytes.isNotEmpty) {
            final thumbDir =
                await getProtectedDirectory('downloads/video_thumbnails');
            final thumbFile = File('${thumbDir.path}/$cleanId.jpg');
            await thumbFile.writeAsBytes(thumbResponse.bodyBytes, flush: true);
            localThumbPath = thumbFile.path;
          }
        } catch (e) {
          debugPrint('[OfflineManager] Cover thumbnail cache notice: $e');
        }
      }();

      // 2. Video: parallel chunked download straight to disk (FastDownloader).
      if (downloadTargetUrl.isNotEmpty &&
          downloadTargetUrl.startsWith('http')) {
        try {
          final videoDir = await getProtectedDirectory('downloads/videos');
          final tmpFile = File('${videoDir.path}/$cleanId.mp4.tmp');
          final targetFile = File('${videoDir.path}/$cleanId.mp4');

          fileSize = await FastDownloader.download(
            url: downloadTargetUrl,
            target: tmpFile,
            onProgress: (received, total) {
              final progress =
                  total > 0 ? (received / total).clamp(0.05, 0.98) : 0.55;
              onProgress?.call(progress, received, total);
            },
          );

          if (await targetFile.exists()) {
            await targetFile.delete();
          }
          await tmpFile.rename(targetFile.path);
          localPath = targetFile.path;
        } catch (e) {
          debugPrint('[OfflineManager] Video download error: $e');
          throw Exception('ቪዲዮውን ማውረድ አልተሳካም። እባክዎ ኢንተርኔት ያረጋግጡ።');
        }
        await coverTask;
      } else {
        throw Exception('ይህ video download እንዳይሆን ተደርጓል።');
      }
    } else {
      if (onProgress != null) {
        onProgress(0.4, 800000, 2000000);
        await Future.delayed(const Duration(milliseconds: 250));
        onProgress(0.85, 1700000, 2000000);
        await Future.delayed(const Duration(milliseconds: 200));
        onProgress(1.0, 2000000, 2000000);
      }
      fileSize = 1024 * 1024 * 3;
    }

    if (!kIsWeb && localPath.isNotEmpty) {
      final checkFile = File(localPath);
      if (!await checkFile.exists() || await checkFile.length() == 0) {
        throw Exception('ቪዲዮው ሙሉ ለሙሉ አልወረደም፤ እባክዎ ደግመው ይሞክሩ።');
      }
    }

    updatedVideo = video.copyWith(
      localFilePath: localPath.isNotEmpty ? localPath : video.localFilePath,
      localThumbnailPath:
          localThumbPath.isNotEmpty ? localThumbPath : video.localThumbnailPath,
      fileSize: fileSize > 0 ? fileSize : (video.fileSize ?? 1024 * 1024 * 3),
    );

    await saveOfflineVideo(updatedVideo);
    if (onProgress != null) {
      onProgress(1.0, updatedVideo.fileSize ?? fileSize,
          updatedVideo.fileSize ?? fileSize);
    }
    return updatedVideo;
  }

  static Future<VideoModel?> getOfflineVideoById(
    String videoId, {
    bool checkExpiry = false,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('offline_video_$videoId');
      if (str != null && str.isNotEmpty) {
        final v = VideoModel.fromJson(jsonDecode(str) as Map<String, dynamic>);
        if (checkExpiry &&
            v.grade > 0 &&
            !v.isHowToStart &&
            !v.isMotivation &&
            v.unitNumber > 1) {
          final allowed = await SubscriptionService.isVideoUnitAccessible(
            v.grade,
            v.unitNumber,
            subject: v.subject,
          );
          if (!allowed) return null;
        }
        return v;
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> isOfflineVideoDownloaded(String videoId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> list = prefs.getStringList('offline_video_ids') ?? [];
      return list.contains(videoId) &&
          prefs.containsKey('offline_video_$videoId');
    } catch (_) {
      return false;
    }
  }

  static Future<void> removeOfflineVideo(String videoId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('offline_video_$videoId');
      if (str != null && !kIsWeb) {
        try {
          final data = jsonDecode(str) as Map<String, dynamic>;
          final localPath = data['local_file_path']?.toString() ??
              data['localPath']?.toString() ??
              '';
          if (localPath.isNotEmpty) {
            final f = File(localPath);
            if (await f.exists()) {
              await f.delete();
            }
          }
          final localThumb = data['local_thumbnail_path']?.toString() ??
              data['localThumbnailPath']?.toString() ??
              '';
          if (localThumb.isNotEmpty) {
            final tf = File(localThumb);
            if (await tf.exists()) {
              await tf.delete();
            }
          }
        } catch (_) {}
      }
      await prefs.remove('offline_video_$videoId');
      final List<String> list = prefs.getStringList('offline_video_ids') ?? [];
      list.remove(videoId);
      await prefs.setStringList('offline_video_ids', list);
      _notifyListeners();
    } catch (_) {}
  }

  static final Map<String, String> _memoryImageCache = {};

  static Future<String?> getCachedImagePath(String url) async {
    if (url.isEmpty || !url.startsWith('http')) return null;
    if (_memoryImageCache.containsKey(url)) {
      return _memoryImageCache[url];
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final local = prefs.getString('img_cache_$url');
      if (local != null && local.isNotEmpty) {
        final f = File(local);
        if (await f.exists()) {
          _memoryImageCache[url] = local;
          return local;
        }
      }
      final hasConn = await isNetworkAvailable();
      if (hasConn) {
        final resp = await HuggingFaceService.get(
          url,
          timeout: const Duration(seconds: 12),
        );
        if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
          final dir = await getApplicationDocumentsDirectory();
          final cacheDir = Directory('${dir.path}/cached_images');
          if (!await cacheDir.exists()) {
            await cacheDir.create(recursive: true);
          }
          final filename = 'cover_${url.hashCode.abs()}.jpg';
          final savedFile = File('${cacheDir.path}/$filename');
          await savedFile.writeAsBytes(resp.bodyBytes);
          await prefs.setString('img_cache_$url', savedFile.path);
          _memoryImageCache[url] = savedFile.path;
          return savedFile.path;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<void> cacheSubjectCovers(
      int grade, Map<String, String> covers) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          'cached_subject_covers_g$grade', jsonEncode(covers));
      for (final url in covers.values) {
        if (url.isNotEmpty && url.startsWith('http')) {
          getCachedImagePath(url);
        }
      }
    } catch (_) {}
  }

  static Future<Map<String, String>> getCachedSubjectCovers(int grade) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('cached_subject_covers_g$grade');
      if (str != null && str.isNotEmpty) {
        final decoded = jsonDecode(str) as Map<String, dynamic>;
        return decoded.map((k, v) => MapEntry(k, v.toString()));
      }
    } catch (_) {}
    return {};
  }

  static String? getCachedImagePathSync(String url) => _memoryImageCache[url];

  static Future<void> warmQuestionImages(List<QuestionModel> questions) async {
    for (final q in questions) {
      final url = q.questionImageUrl?.trim() ?? '';
      if (url.isNotEmpty && url.startsWith('http')) {
        try {
          await getCachedImagePath(url);
        } catch (_) {}
      }
    }
  }

  // ==========================================
  // Unified Offline Sync Queue & Auto-Sync
  // ==========================================
  static const String _syncQueueKey = 'offline_sync_queue_v1';
  static StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  static bool _isFlushingQueue = false;
  static VoidCallback? onOnlineReconnectCallback;

  static void startAutoSyncListener() {
    _connectivitySub?.cancel();
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final online = !results.contains(ConnectivityResult.none);
      if (online) {
        unawaited(flushSyncQueue());
        try {
          onOnlineReconnectCallback?.call();
        } catch (_) {}
      }
    });
    unawaited(flushSyncQueue());
  }

  static Future<void> enqueueSyncTask({
    required String type,
    required Map<String, dynamic> payload,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_syncQueueKey) ?? [];
      final item = {
        'id': '${type}_${DateTime.now().millisecondsSinceEpoch}_${raw.length}',
        'type': type,
        'payload': payload,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };
      raw.add(jsonEncode(item));
      if (raw.length > 200) {
        raw.removeRange(0, raw.length - 200);
      }
      await prefs.setStringList(_syncQueueKey, raw);
    } catch (e) {
      debugPrint('[OfflineManager] enqueueSyncTask error: $e');
    }
  }

  static Future<void> enqueueOrSyncQuizResult(
      Map<String, dynamic> payload) async {
    final online = await isNetworkAvailable();
    if (online) {
      final ok = await _pushQuizResultToSupabase(payload);
      if (ok) return;
    }
    await enqueueSyncTask(type: 'quiz_result', payload: payload);
  }

  static Future<bool> enqueueOrSyncQuestionReport(
      Map<String, dynamic> payload) async {
    final online = await isNetworkAvailable();
    if (online) {
      try {
        await SupabaseFailoverService.client
            .from('feedback_reports')
            .insert(payload)
            .timeout(const Duration(seconds: 6));
        return true;
      } catch (e) {
        if (e.toString().contains('23505')) return true;
        debugPrint('[OfflineManager] question_report online notice: $e');
      }
    }
    await enqueueSyncTask(type: 'question_report', payload: payload);
    return false;
  }

  static Future<bool> _pushQuizResultToSupabase(
      Map<String, dynamic> payload) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final phone = (prefs.getString('user_phoneNumber') ??
              prefs.getString('phone_number') ??
              prefs.getString('registered_phone') ??
              prefs.getString('device_unique_id') ??
              'guest_student')
          .trim();
      final name = (prefs.getString('user_fullName') ??
              prefs.getString('user_name') ??
              'Student')
          .trim();

      final int grade = (payload['grade'] as num?)?.toInt() ?? 9;
      final String subject = payload['subject']?.toString() ?? 'General';
      final String mode = payload['mode']?.toString() ?? 'practice';
      final int percent = (payload['percent'] as num?)?.toInt() ?? 0;
      final int totalQ = (payload['total_questions'] as num?)?.toInt() ?? 0;
      final String rowId = '${phone}_g${grade}_${subject.toLowerCase()}';
      final String nowIso = DateTime.now().toUtc().toIso8601String();

      int prevSolved = 0;
      int prevExamAttempts = 0;
      int prevExamAvg = 0;
      int prevPracticeAcc = 0;

      try {
        final existing = await SupabaseFailoverService.client
            .from('student_progress')
            .select(
                'practice_questions_solved, practice_accuracy, exam_attempts, exam_average_score')
            .eq('id', rowId)
            .eq('record_type', 'progress')
            .maybeSingle()
            .timeout(const Duration(seconds: 5));
        if (existing != null) {
          prevSolved =
              (existing['practice_questions_solved'] as num?)?.toInt() ?? 0;
          prevPracticeAcc =
              (existing['practice_accuracy'] as num?)?.toInt() ?? 0;
          prevExamAttempts = (existing['exam_attempts'] as num?)?.toInt() ?? 0;
          prevExamAvg = (existing['exam_average_score'] as num?)?.toInt() ?? 0;
        }
      } catch (_) {}

      final int nextSolved =
          mode == 'practice' ? prevSolved + totalQ : prevSolved;
      final int nextPracticeAcc = mode == 'practice'
          ? (prevPracticeAcc > 0
              ? ((prevPracticeAcc + percent) / 2).round()
              : percent)
          : prevPracticeAcc;
      final int nextExamAttempts =
          mode == 'exam' ? prevExamAttempts + 1 : prevExamAttempts;
      final int nextExamAvg = mode == 'exam'
          ? (prevExamAttempts > 0
              ? (((prevExamAvg * prevExamAttempts) + percent) /
                      nextExamAttempts)
                  .round()
              : percent)
          : prevExamAvg;

      await SupabaseFailoverService.client.from('student_progress').upsert({
        'id': rowId,
        'record_type': 'progress',
        'student_phone': phone,
        'student_name': name,
        'grade': grade,
        'subject': subject,
        'practice_questions_solved': nextSolved,
        'practice_accuracy': nextPracticeAcc,
        'exam_attempts': nextExamAttempts,
        'exam_average_score': nextExamAvg,
        'report': jsonEncode(payload),
        'last_activity_at': nowIso,
        'updated_at': nowIso,
      }).timeout(const Duration(seconds: 6));

      return true;
    } catch (e) {
      debugPrint('[OfflineManager] _pushQuizResultToSupabase notice: $e');
      return false;
    }
  }

  static Future<int> flushSyncQueue() async {
    if (_isFlushingQueue) return 0;
    final online = await isNetworkAvailable();
    if (!online) return 0;

    _isFlushingQueue = true;
    int syncedCount = 0;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_syncQueueKey) ?? [];
      if (raw.isEmpty) return 0;

      final List<String> remaining = [];
      for (final itemStr in raw) {
        try {
          final item = jsonDecode(itemStr) as Map<String, dynamic>;
          final type = item['type']?.toString() ?? '';
          final payload =
              Map<String, dynamic>.from(item['payload'] as Map? ?? {});

          bool ok = false;
          if (type == 'quiz_result') {
            ok = await _pushQuizResultToSupabase(payload);
          } else if (type == 'question_report') {
            try {
              await SupabaseFailoverService.client
                  .from('feedback_reports')
                  .insert(payload)
                  .timeout(const Duration(seconds: 6));
            } catch (e) {
              if (!e.toString().contains('23505')) rethrow;
            }
            ok = true;
          } else if (type == 'download_event') {
            await SupabaseFailoverService.client
                .from('student_progress')
                .upsert(payload)
                .timeout(const Duration(seconds: 6));
            ok = true;
          } else {
            ok = true;
          }

          if (ok) {
            syncedCount++;
          } else {
            remaining.add(itemStr);
          }
        } catch (_) {
          remaining.add(itemStr);
        }
      }

      await prefs.setStringList(_syncQueueKey, remaining);
    } catch (e) {
      debugPrint('[OfflineManager] flushSyncQueue notice: $e');
    } finally {
      _isFlushingQueue = false;
    }
    return syncedCount;
  }

  static Future<void> cacheTutorialsList(List<VideoModel> videos) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final listJson = jsonEncode(videos.map((v) => v.toJson()).toList());
      await prefs.setString('cached_tutorial_videos_v2', listJson);
    } catch (_) {}
  }

  static Future<List<VideoModel>> getCachedTutorialsList(
      {String? videoType}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('cached_tutorial_videos_v2');
      List<VideoModel> list = [];
      if (str != null && str.isNotEmpty) {
        final decoded = jsonDecode(str) as List<dynamic>;
        list = decoded
            .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
            .toList();
      }

      if (list.isEmpty) {
        list = _getDefaultStarterTutorials();
      }

      final offlineVideos = await getOfflineVideos();
      final offlineMap = {for (final v in offlineVideos) v.id: v};
      list = list.map((v) {
        final saved = offlineMap[v.id];
        if (saved != null) {
          return v.copyWith(
            localFilePath: saved.localFilePath,
            localThumbnailPath: saved.localThumbnailPath,
            fileSize: saved.fileSize,
          );
        }
        return v;
      }).toList();

      if (videoType != null &&
          videoType.isNotEmpty &&
          videoType.toLowerCase() != 'all') {
        return list.where((v) {
          if (videoType == 'motivation') return v.isMotivation;
          if (videoType == 'how_to_start') return v.isHowToStart;
          return v.videoType.toLowerCase() == videoType.toLowerCase();
        }).toList();
      }
      return list;
    } catch (_) {
      return _getDefaultStarterTutorials();
    }
  }

  static List<VideoModel> _getDefaultStarterTutorials() => [];

  static Future<List<VideoModel>> getOfflineVideos() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> ids = prefs.getStringList('offline_video_ids') ?? [];
      final List<VideoModel> videos = [];
      for (final id in ids) {
        final str = prefs.getString('offline_video_$id');
        if (str != null && str.isNotEmpty) {
          try {
            videos.add(
                VideoModel.fromJson(jsonDecode(str) as Map<String, dynamic>));
          } catch (_) {}
        }
      }
      return videos;
    } catch (_) {
      return [];
    }
  }

  static Future<void> clearAll() async {
    final persistentDeviceId = await DeviceService.getPersistentDeviceId();
    await deleteAllDownloads();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString(
        'smart_learn_persistent_device_id', persistentDeviceId);
    await SubscriptionService.revokeSession();
    _downloadedUnitIds.clear();
    _downloadedNoteIds.clear();
    _downloadedQuizIds.clear();
    _isLoaded = false;
    _notifyListeners();
  }
}