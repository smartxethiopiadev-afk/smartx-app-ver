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

  static String _scopedKey(String subject, {String? stream}) {
    final s = _subjectKey(subject);
    if (stream == null || stream.trim().isEmpty) return s;
    return '${stream.trim().toLowerCase()}_$s';
  }

  /// Saves downloaded Grade 12 subject questions to SharedPreferences for offline practice.
  static Future<void> saveSubjectQuestions({
    required String subject,
    required String stream,
    required List<QuestionModel> questions,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final scoped = _scopedKey(subject, stream: stream);
    final legacy = _subjectKey(subject);
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    final encoded = questions.map((q) => jsonEncode(q.toJson())).toList();
    final metaJson = jsonEncode({
      'subject': subject,
      'stream': stream,
      'question_count': questions.length,
      'downloaded_at': nowMs,
    });

    await prefs.setStringList('$_prefixQuestions$scoped', encoded);
    await prefs.setString('$_prefixMeta$scoped', metaJson);
    if (stream.trim().isEmpty) {
      await prefs.setStringList('$_prefixQuestions$legacy', encoded);
      await prefs.setString('$_prefixMeta$legacy', metaJson);
    }
  }

  /// Loads offline subject questions from SharedPreferences scoped by stream.
  static Future<List<QuestionModel>> getOfflineSubjectQuestions(
    String subject, {
    String? stream,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final scoped = _scopedKey(subject, stream: stream);
    var raw = prefs.getStringList('$_prefixQuestions$scoped');
    if ((raw == null || raw.isEmpty) && stream != null) {
      final legacyMetaRaw = prefs.getString('$_prefixMeta${_subjectKey(subject)}');
      if (legacyMetaRaw != null && legacyMetaRaw.isNotEmpty) {
        try {
          final meta = jsonDecode(legacyMetaRaw) as Map<String, dynamic>;
          final savedStream = (meta['stream'] ?? '').toString().trim().toLowerCase();
          if (savedStream.isEmpty || savedStream == stream.trim().toLowerCase()) {
            raw = prefs.getStringList('$_prefixQuestions${_subjectKey(subject)}');
          }
        } catch (_) {}
      }
    } else if ((raw == null || raw.isEmpty) && stream == null) {
      for (final st in ['natural', 'social']) {
        final candidate =
            prefs.getStringList('$_prefixQuestions${st}_${_subjectKey(subject)}');
        if (candidate != null && candidate.isNotEmpty) {
          raw = candidate;
          break;
        }
      }
    }
    raw ??= const [];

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

  /// Removes offline cached questions for a stream + subject.
  static Future<void> deleteOfflineSubject(
    String subject, {
    String? stream,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final scoped = _scopedKey(subject, stream: stream);
    await prefs.remove('$_prefixQuestions$scoped');
    await prefs.remove('$_prefixMeta$scoped');
    if (stream == null) {
      final legacy = _subjectKey(subject);
      await prefs.remove('$_prefixQuestions$legacy');
      await prefs.remove('$_prefixMeta$legacy');
      for (final st in ['natural', 'social']) {
        await prefs.remove('$_prefixQuestions${st}_$legacy');
        await prefs.remove('$_prefixMeta${st}_$legacy');
      }
    }
  }

/// Removes ALL Grade 12 Entrance Exam offline questions, metadata, and local results.
  
  /// Removes ALL Grade 12 Entrance Exam offline questions, metadata, and local results.
  static Future<void> clearAllOfflineData() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().toList();
    for (final k in keys) {
      if (k.startsWith(_prefixQuestions) ||
          k.startsWith(_prefixMeta) ||
          k.startsWith(_prefixResult)) {
        await prefs.remove(k);
      }
    }
  }

  

  /// Records the student's local result (with pending sync status if offline).
  static Future<void> saveLocalResult(EntranceExamSubmission submission) async {
    final prefs = await SharedPreferences.getInstance();
    final key =
        '$_prefixResult${_scopedKey(submission.subject, stream: submission.stream)}';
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
  static Future<void> markResultSynced(
    String subject, {
    String? stream,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final keysToUpdate = <String>[
      '$_prefixResult${_scopedKey(subject, stream: stream)}',
      if (stream == null) '$_prefixResult${_scopedKey(subject, stream: 'Natural')}',
      if (stream == null) '$_prefixResult${_scopedKey(subject, stream: 'Social')}',
      '$_prefixResult${_subjectKey(subject)}',
    ];
    for (final key in keysToUpdate) {
      final raw = prefs.getString(key);
      if (raw != null && raw.isNotEmpty) {
        try {
          final decoded = jsonDecode(raw) as Map<String, dynamic>;
          decoded['is_synced'] = true;
          await prefs.setString(key, jsonEncode(decoded));
        } catch (_) {}
      }
    }
  }

  /// Returns any pending unsynced submissions so they can be synced once online.
  static Future<List<EntranceExamSubmission>> getPendingSyncSubmissions() async {
    final prefs = await SharedPreferences.getInstance();
    final List<EntranceExamSubmission> pending = [];
    final seenKeys = <String>{};

    for (final stream in EntranceStream.values) {
      for (final meta in EntranceSubjectMeta.subjectsForStream(stream)) {
        final key = '$_prefixResult${_scopedKey(meta.name, stream: stream.key)}';
        if (seenKeys.contains(key)) continue;
        seenKeys.add(key);
        final raw = prefs.getString(key);
        if (raw != null && raw.isNotEmpty) {
          try {
            final map = jsonDecode(raw) as Map<String, dynamic>;
            if (map['is_synced'] != true && map['is_synced'] != 1) {
              pending.add(EntranceExamSubmission.fromMap(map));
            }
          } catch (_) {}
        }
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
      final scoped = _scopedKey(sub.name, stream: stream.key);
      int qCount = 0;
      DateTime? dlAt;
      int? bestScore;
      bool hasPending = false;

      final metaRaw = prefs.getString('$_prefixMeta$scoped');
      if (metaRaw != null && metaRaw.isNotEmpty) {
        try {
          final meta = jsonDecode(metaRaw) as Map<String, dynamic>;
          qCount = (meta['question_count'] as num?)?.toInt() ?? 0;
          final ms = (meta['downloaded_at'] as num?)?.toInt();
          if (ms != null) dlAt = DateTime.fromMillisecondsSinceEpoch(ms);
        } catch (_) {}
      }

      final resRaw = prefs.getString('$_prefixResult$scoped');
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

  /// Fetches all Grade 12 Entrance Exam subjects currently cached offline across Natural & Social streams.
  static Future<List<OfflineExamSubjectStatus>> getDownloadedOfflineExamStatuses() async {
    final List<OfflineExamSubjectStatus> allDownloaded = [];
    for (final stream in EntranceStream.values) {
      final map = await getStreamStatuses(stream);
      for (final status in map.values) {
        if (status.isDownloaded) {
          allDownloaded.add(status);
        }
      }
    }
    allDownloaded.sort((a, b) {
      final at = a.downloadedAt?.millisecondsSinceEpoch ?? 0;
      final bt = b.downloadedAt?.millisecondsSinceEpoch ?? 0;
      return bt.compareTo(at);
    });
    return allDownloaded;
  }

  /// Returns the user's best local submission matching subject and optional stream filter.
  static Future<EntranceExamSubmission?> getBestLocalSubmission({
    required String subject,
    String? streamFilter,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    EntranceExamSubmission? best;
    for (final stream in EntranceStream.values) {
      if (streamFilter != null &&
          streamFilter.isNotEmpty &&
          streamFilter != 'All' &&
          stream.key.toLowerCase() != streamFilter.toLowerCase()) {
        continue;
      }
      for (final sub in EntranceSubjectMeta.subjectsForStream(stream)) {
        if (subject.isNotEmpty &&
            subject != 'All' &&
            sub.name.toLowerCase() != subject.toLowerCase()) {
          continue;
        }
        final key = '$_prefixResult${_scopedKey(sub.name, stream: stream.key)}';
        final raw = prefs.getString(key);
        if (raw == null || raw.isEmpty) continue;
        try {
          final parsed = EntranceExamSubmission.fromMap(
            jsonDecode(raw) as Map<String, dynamic>,
          );
          if (best == null ||
              parsed.scorePercent > best.scorePercent ||
              (parsed.scorePercent == best.scorePercent &&
                  parsed.timeSpentSeconds > 0 &&
                  (best.timeSpentSeconds <= 0 ||
                      parsed.timeSpentSeconds < best.timeSpentSeconds))) {
            best = parsed;
          }
        } catch (_) {}
      }
    }
    return best;
  }
}
