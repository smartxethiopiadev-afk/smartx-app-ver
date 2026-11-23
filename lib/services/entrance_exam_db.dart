import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/entrance_exam_models.dart';
import '../models/question_model.dart';

/// Unified SharedPreferences persistence layer for Grade 12 Entrance Exam Mode.
/// Works consistently across Android, iOS, and Web without sqflite.
class EntranceExamDb {
  static const String _prefixQuestions = 'ee_g12_questions_';
  static const String _prefixMeta = 'ee_g12_meta_';
  static const String _prefixResult = 'ee_g12_result_';

  static String _subjectKey(String subject) => subject.trim().toLowerCase();

  /// Saves downloaded Grade 12 subject questions to SharedPreferences for offline practice.
  static Future<void> saveSubjectQuestions({
    required String subject,
    required String stream,
    required List<QuestionModel> questions,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _subjectKey(subject);
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    final encoded = questions.map((q) => jsonEncode(q.toJson())).toList();
    await prefs.setStringList('$_prefixQuestions$key', encoded);
    await prefs.setString(
      '$_prefixMeta$key',
      jsonEncode({
        'subject': subject,
        'stream': stream,
        'question_count': questions.length,
        'downloaded_at': nowMs,
      }),
    );
  }

  /// Loads offline subject questions from SharedPreferences.
  static Future<List<QuestionModel>> getOfflineSubjectQuestions(String subject) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _subjectKey(subject);
    final raw = prefs.getStringList('$_prefixQuestions$key') ?? const [];

    final List<QuestionModel> parsed = [];
    for (final item in raw) {
      try {
        final decoded = jsonDecode(item);
        if (decoded is Map<String, dynamic>) {
          parsed.add(QuestionModel.fromJson(decoded));
        } else if (decoded is Map) {
          parsed.add(QuestionModel.fromJson(Map<String, dynamic>.from(decoded)));
        }
      } catch (_) {}
    }

    parsed.sort((a, b) {
      if (a.orderIndex != b.orderIndex) return a.orderIndex.compareTo(b.orderIndex);
      return a.questionNumber.compareTo(b.questionNumber);
    });
    return parsed;
  }

  /// Removes offline cached questions for a subject.
  static Future<void> deleteOfflineSubject(String subject) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _subjectKey(subject);
    await prefs.remove('$_prefixQuestions$key');
    await prefs.remove('$_prefixMeta$key');
  }

  /// Records the student's local result (with pending sync status if offline).
  static Future<void> saveLocalResult(EntranceExamSubmission submission) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefixResult${_subjectKey(submission.subject)}';
    final existingRaw = prefs.getString(key);

    int bestScore = submission.scorePercent;
    int bestTime = submission.timeSpentSeconds;
    int bestCorrect = submission.correctCount;
    int bestTotal = submission.totalQuestions;

    if (existingRaw != null && existingRaw.isNotEmpty) {
      try {
        final existing = jsonDecode(existingRaw) as Map<String, dynamic>;
        final prevScore = (existing['score_percent'] as num?)?.toInt() ?? 0;
        final prevTime = (existing['time_spent_seconds'] as num?)?.toInt() ?? 0;
        if (prevScore > bestScore ||
            (prevScore == bestScore && prevTime > 0 && prevTime < bestTime)) {
          bestScore = prevScore;
          bestTime = prevTime;
          bestCorrect = (existing['correct_count'] as num?)?.toInt() ?? bestCorrect;
          bestTotal = (existing['total_questions'] as num?)?.toInt() ?? bestTotal;
        }
      } catch (_) {}
    }

    await prefs.setString(
      key,
      jsonEncode({
        'subject': submission.subject,
        'stream': submission.stream,
        'score_percent': bestScore,
        'correct_count': bestCorrect,
        'total_questions': bestTotal,
        'time_spent_seconds': bestTime,
        'submitted_at': submission.submittedAt.toIso8601String(),
        'is_synced': submission.isSynced,
      }),
    );
  }

  /// Marks a subject's pending local score as synced online.
  static Future<void> markResultSynced(String subject) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefixResult${_subjectKey(subject)}';
    final raw = prefs.getString(key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        decoded['is_synced'] = true;
        await prefs.setString(key, jsonEncode(decoded));
      } catch (_) {}
    }
  }

  /// Returns any pending unsynced submissions so they can be synced once online.
  static Future<List<EntranceExamSubmission>> getPendingSyncSubmissions() async {
    final prefs = await SharedPreferences.getInstance();
    final List<EntranceExamSubmission> pending = [];

    for (final meta in EntranceSubjectMeta.allUniqueSubjects) {
      final raw = prefs.getString('$_prefixResult${_subjectKey(meta.name)}');
      if (raw != null && raw.isNotEmpty) {
        try {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          if (map['is_synced'] != true && map['is_synced'] != 1) {
            pending.add(EntranceExamSubmission.fromMap(map));
          }
        } catch (_) {}
      }
    }
    return pending;
  }

  /// Fetches offline download + local score status for every subject in a stream.
  static Future<Map<String, OfflineExamSubjectStatus>> getStreamStatuses(
    EntranceStream stream,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final subjects = EntranceSubjectMeta.subjectsForStream(stream);
    final Map<String, OfflineExamSubjectStatus> result = {};

    for (final sub in subjects) {
      final key = _subjectKey(sub.name);
      int qCount = 0;
      DateTime? dlAt;
      int? bestScore;
      bool hasPending = false;

      final metaRaw = prefs.getString('$_prefixMeta$key');
      if (metaRaw != null && metaRaw.isNotEmpty) {
        try {
          final meta = jsonDecode(metaRaw) as Map<String, dynamic>;
          qCount = (meta['question_count'] as num?)?.toInt() ?? 0;
          final ms = (meta['downloaded_at'] as num?)?.toInt();
          if (ms != null) dlAt = DateTime.fromMillisecondsSinceEpoch(ms);
        } catch (_) {}
      }

      final resRaw = prefs.getString('$_prefixResult$key');
      if (resRaw != null && resRaw.isNotEmpty) {
        try {
          final res = jsonDecode(resRaw) as Map<String, dynamic>;
          bestScore = (res['score_percent'] as num?)?.toInt();
          hasPending = res['is_synced'] != true && res['is_synced'] != 1;
        } catch (_) {}
      }

      result[sub.name] = OfflineExamSubjectStatus(
        subject: sub.name,
        stream: stream.key,
        questionCount: qCount,
        downloadedAt: dlAt,
        bestLocalScore: bestScore,
        hasPendingSync: hasPending,
      );
    }

    return result;
  }

  /// Returns all downloaded Grade 12 Entrance Exam subjects across Natural & Social streams.
  static Future<List<OfflineExamSubjectStatus>> getDownloadedOfflineExamStatuses() async {
    final naturalMap = await getStreamStatuses(EntranceStream.natural);
    final socialMap = await getStreamStatuses(EntranceStream.social);
    final Map<String, OfflineExamSubjectStatus> combined = {
      ...naturalMap,
      ...socialMap,
    };
    return combined.values.where((s) => s.questionCount > 0).toList();
  }
}
