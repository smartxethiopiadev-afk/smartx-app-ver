import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/entrance_exam_models.dart';
import '../models/question_model.dart';
import 'analytics_service.dart';
import 'content_support_service.dart';
import 'entrance_exam_db.dart';
import 'hugging_face_service.dart';
import 'offline_manager.dart';
import 'subscription_service.dart';
import 'supabase_failover_service.dart';

class EntranceExamService {
  static SupabaseClient get _supabase => SupabaseFailoverService.client;
  static const int freeQuestionLimit = 10;
  static const int secondsPerQuestion = 60; // 1 minute per question

  /// Checks whether the student currently holds a Grade 12 Exam Mode (or stream-specific), Grade 12, or All-Grades pass.
  static Future<bool> hasGrade12Access({EntranceStream? stream}) async {
    await SubscriptionService.init();
    return SubscriptionService.hasExamMode12AccessSync(stream: stream?.key);
  }

  /// Synchronous check for UI rendering.
  static bool hasGrade12AccessSync({EntranceStream? stream}) {
    return SubscriptionService.hasExamMode12AccessSync(stream: stream?.key);
  }

  /// Fetches full-subject Grade 12 Entrance Exam questions strictly scoped by stream.
  static Future<({List<QuestionModel> questions, bool fromOfflineCache})>
      loadSubjectExamQuestions({
    required EntranceSubjectMeta subjectMeta,
    required EntranceStream stream,
    bool preferOffline = false,
  }) async {
    final offlineQuestions = await EntranceExamDb.getOfflineSubjectQuestions(
      subjectMeta.name,
      stream: stream.key,
    );

    if (preferOffline && offlineQuestions.isNotEmpty) {
      return (questions: offlineQuestions, fromOfflineCache: true);
    }

    final bool hasNet = await OfflineManager.isNetworkAvailable();
    if (!hasNet) {
      return (questions: offlineQuestions, fromOfflineCache: true);
    }

    final remoteQuestions = await _fetchRemoteSubjectQuestions(
      subjectMeta,
      stream: stream,
    );
    if (remoteQuestions.isNotEmpty) {
      return (questions: remoteQuestions, fromOfflineCache: false);
    }

    return (
      questions: offlineQuestions,
      fromOfflineCache: offlineQuestions.isNotEmpty,
    );
  }

  /// Downloads all Grade 12 Entrance Exam questions for a stream + subject and persists them locally.
  static Future<int> downloadSubjectForOffline({
    required EntranceSubjectMeta subjectMeta,
    required EntranceStream stream,
  }) async {
    final bool hasNet = await OfflineManager.isNetworkAvailable();
    if (!hasNet) {
      throw Exception('Internet connection required to download questions.');
    }

    final questions = await _fetchRemoteSubjectQuestions(
      subjectMeta,
      stream: stream,
    );
    if (questions.isEmpty) {
      return 0;
    }
    await EntranceExamDb.saveSubjectQuestions(
      subject: subjectMeta.name,
      stream: stream.key,
      questions: questions,
    );
    unawaited(OfflineManager.warmQuestionImages(questions));

    DownloadAnalyticsService.logDownload(
      contentType: 'exam_mode',
      grade: 12,
      subject: subjectMeta.name,
      unitNumber: 0,
      itemTitle: 'Grade 12 ${stream.key} Entrance Exam - ${subjectMeta.name}',
      questionCount: questions.length,
    );

    return questions.length;
  }

  /// Downloads every subject for the selected Grade 12 stream (Natural or Social) for offline practice.
  static Future<({int downloadedSubjects, int totalQuestions})>
      downloadAllStreamSubjects(
    EntranceStream stream, {
    void Function(int completed, int total, String currentSubject)? onProgress,
  }) async {
    final bool hasNet = await OfflineManager.isNetworkAvailable();
    if (!hasNet) {
      throw Exception('Internet connection required to download questions.');
    }

    final subjects = EntranceSubjectMeta.subjectsForStream(stream);
    int downloadedSubjects = 0;
    int totalQuestions = 0;

    for (int i = 0; i < subjects.length; i++) {
      final meta = subjects[i];
      onProgress?.call(i, subjects.length, meta.name);
      try {
        final count = await downloadSubjectForOffline(
          subjectMeta: meta,
          stream: stream,
        );
        if (count > 0) {
          downloadedSubjects++;
          totalQuestions += count;
        }
      } catch (e) {
        debugPrint(
            '[EntranceExamService] Batch download skipped ${meta.name}: $e');
      }
    }
    onProgress?.call(subjects.length, subjects.length, '');
    return (
      downloadedSubjects: downloadedSubjects,
      totalQuestions: totalQuestions,
    );
  }

  static String _normalizeIdentityKey(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('251') && digits.length == 12) {
      return '0${digits.substring(3)}';
    }
    if (digits.length == 9 &&
        (digits.startsWith('9') || digits.startsWith('7'))) {
      return '0$digits';
    }
    if (digits.length >= 10 && digits.startsWith('09')) {
      return digits;
    }
    return trimmed.toLowerCase();
  }

  static Set<String> _buildUserIdentityKeys(SharedPreferences prefs) {
    final candidates = [
      prefs.getString('user_phoneNumber') ?? '',
      prefs.getString('phone_number') ?? '',
      prefs.getString('device_unique_id') ?? '',
    ];
    final Set<String> keys = {};
    for (final c in candidates) {
      final trimmed = c.trim();
      if (trimmed.isEmpty) continue;
      keys.add(trimmed.toLowerCase());
      final norm = _normalizeIdentityKey(trimmed);
      if (norm.isNotEmpty) keys.add(norm);
    }
    return keys;
  }

  static List<Map<String, dynamic>> _parseEntranceJsonRows(
    String rawJson, {
    required String subjectName,
  }) {
    final decoded = jsonDecode(rawJson);
    final List<dynamic> list = decoded is List
        ? decoded
        : (decoded is Map && decoded['questions'] is List
            ? decoded['questions'] as List
            : const []);

    return list.whereType<Map>().map((item) {
      final m = Map<String, dynamic>.from(item);
      m['grade'] ??= 12;
      m['subject'] ??= subjectName;
      m['question_category'] ??= 'entrance_12';
      return m;
    }).toList();
  }

  /// Fetches Grade 12 Entrance Exam questions:
  /// 1) Hugging Face JSON via cached `learning_contents` (`content_type = 'entrance_json'`)
  /// 2) Fallback to Supabase `questions` table (via Failover)
  static Future<List<QuestionModel>> _fetchRemoteSubjectQuestions(
    EntranceSubjectMeta subjectMeta, {
    required EntranceStream stream,
  }) async {
    final String streamKey = stream.key.toLowerCase();
    final String oppositeStream =
        stream == EntranceStream.natural ? 'social' : 'natural';
    final List<Map<String, dynamic>> rawRows = [];

    // 1. Try Hugging Face JSON first (0 Supabase question rows transferred!)
    try {
      final jsonUrl = await ContentLinkCache.resolveUrl(
        contentType: 'entrance_json',
        grade: 12,
        subject: subjectMeta.name,
        stream: stream.key,
      );
      if (jsonUrl != null && jsonUrl.isNotEmpty) {
        final resolved = OfflineManager.resolveDirectMediaUrl(jsonUrl);
        final resp = await HuggingFaceService.get(
          resolved,
          timeout: const Duration(seconds: 25),
        );
        if (resp.statusCode >= 200 &&
            resp.statusCode < 300 &&
            resp.body.trim().isNotEmpty) {
          rawRows.addAll(
            _parseEntranceJsonRows(resp.body, subjectName: subjectMeta.name),
          );
        }
      }
    } catch (e) {
      debugPrint('[EntranceExamService] HF JSON notice: $e');
    }

    // 2. Fallback to Supabase `questions` table if HF JSON is not configured yet
    if (rawRows.isEmpty) {
      for (final stem in subjectMeta.queryStems) {
        if (rawRows.isNotEmpty) break;
        try {
          final streamResponse = await _supabase
              .from('questions')
              .select('*')
              .inFilter('question_category', ['entrance_12', 'exam'])
              .eq('grade', 12)
              .ilike('subject', '%$stem%')
              .ilike('stream', '%$streamKey%')
              .order('order_index', ascending: true)
              .order('question_number', ascending: true)
              .timeout(const Duration(seconds: 8));

          if (streamResponse.isNotEmpty) {
            for (final item in streamResponse) {
              rawRows.add(Map<String, dynamic>.from(item));
            }
            break;
          }

          final allResponse = await _supabase
              .from('questions')
              .select('*')
              .inFilter('question_category', ['entrance_12', 'exam'])
              .eq('grade', 12)
              .ilike('subject', '%$stem%')
              .order('order_index', ascending: true)
              .order('question_number', ascending: true)
              .timeout(const Duration(seconds: 8));

          for (final item in allResponse) {
            final map = Map<String, dynamic>.from(item);
            final rowStream =
                (map['stream'] ?? '').toString().trim().toLowerCase();
            if (rowStream.contains(oppositeStream)) continue;
            rawRows.add(map);
          }
          if (rawRows.isNotEmpty) break;
        } catch (e) {
          debugPrint(
              '[EntranceExamService] Query fallback for $stem ($streamKey): $e');
        }
      }
    }

    final seenIds = <String>{};
    final seenTexts = <String>{};
    final List<QuestionModel> cleaned = [];

    for (final row in rawRows) {
      final q = QuestionModel.fromJson(row);
      if (q.grade != null && q.grade != 12) continue;
      final idKey = q.id.trim();
      final textKey =
          q.questionText.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      if (idKey.isNotEmpty && seenIds.contains(idKey)) continue;
      if (textKey.isNotEmpty && seenTexts.contains(textKey)) continue;
      if (idKey.isNotEmpty) seenIds.add(idKey);
      if (textKey.isNotEmpty) seenTexts.add(textKey);
      cleaned.add(q);
    }

    cleaned.sort((a, b) {
      if (a.orderIndex != b.orderIndex) {
        return a.orderIndex.compareTo(b.orderIndex);
      }
      if (a.questionNumber != b.questionNumber) {
        return a.questionNumber.compareTo(b.questionNumber);
      }
      return a.id.compareTo(b.id);
    });

    return cleaned;
  }
  
  
  
  /// Submits Grade 12 Entrance Exam score to Supabase (`student_progress.exam_12_score`).
  static Future<EntranceExamSubmission> submitExamScore({
    required EntranceSubjectMeta subjectMeta,
    required EntranceStream stream,
    required int correctCount,
    required int totalQuestions,
    required int timeSpentSeconds,
    bool saveOnline = true,
  }) async {
    final int scorePercent = totalQuestions > 0
        ? ((correctCount / totalQuestions) * 100).round().clamp(0, 100)
        : 0;

    final now = DateTime.now().toUtc();

    // Practice mode: nothing is stored and nothing is sent to Supabase
    // (saves database bandwidth; only competition scores reach the database).
    if (!saveOnline) {
      return EntranceExamSubmission(
        subject: subjectMeta.name,
        stream: stream.key,
        scorePercent: scorePercent,
        correctCount: correctCount,
        totalQuestions: totalQuestions,
        timeSpentSeconds: timeSpentSeconds,
        submittedAt: now,
        isSynced: false,
      );
    }

    final bool hasNet = await OfflineManager.isNetworkAvailable();

    final localSubmission = EntranceExamSubmission(
      subject: subjectMeta.name,
      stream: stream.key,
      scorePercent: scorePercent,
      correctCount: correctCount,
      totalQuestions: totalQuestions,
      timeSpentSeconds: timeSpentSeconds,
      submittedAt: now,
      isSynced: false,
    );

    await EntranceExamDb.saveLocalResult(localSubmission);

    if (!hasNet) {
      return localSubmission;
    }

    final bool synced = await _upsertScoreToSupabase(localSubmission);
    if (synced) {
      await EntranceExamDb.markResultSynced(
        subjectMeta.name,
        stream: stream.key,
      );
      return EntranceExamSubmission(
        subject: subjectMeta.name,
        stream: stream.key,
        scorePercent: scorePercent,
        correctCount: correctCount,
        totalQuestions: totalQuestions,
        timeSpentSeconds: timeSpentSeconds,
        submittedAt: now,
        isSynced: true,
      );
    }

    return localSubmission;
  }

  /// Syncs any locally saved offline exam scores to Supabase once internet is available.
  static Future<int> syncPendingScoresOnline() async {
    final bool hasNet = await OfflineManager.isNetworkAvailable();
    if (!hasNet) return 0;

    final pending = await EntranceExamDb.getPendingSyncSubmissions();
    int syncedCount = 0;
    for (final item in pending) {
      final ok = await _upsertScoreToSupabase(item);
      if (ok) {
        await EntranceExamDb.markResultSynced(
          item.subject,
          stream: item.stream,
        );
        syncedCount++;
      }
    }
    return syncedCount;
  }

  /// The id this student is ranked under. Guests get their own persistent id
  /// so that they never overwrite each other's scores.
  static Future<String> _studentId(SharedPreferences prefs) async {
    for (final key in ['user_phoneNumber', 'phone_number', 'device_unique_id']) {
      final value = _normalizeIdentityKey(prefs.getString(key) ?? '');
      if (value.isNotEmpty) return value;
    }
    var guest = prefs.getString('ee_guest_id');
    if (guest == null || guest.isEmpty) {
      guest = 'guest_${DateTime.now().microsecondsSinceEpoch}';
      await prefs.setString('ee_guest_id', guest);
    }
    return guest;
  }

  static Future<bool> _upsertScoreToSupabase(EntranceExamSubmission sub) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final phone = await _studentId(prefs);
      final name = prefs.getString('user_fullName') ??
          prefs.getString('user_name') ??
          'Student';

      final rowId =
          '${phone}_g12_${sub.stream.trim().toLowerCase()}_${sub.subject.toLowerCase()}';

      int bestScore = sub.scorePercent;
      int bestTime = sub.timeSpentSeconds;
      int bestCorrect = sub.correctCount;
      int bestTotal = sub.totalQuestions;
      int prevExamAttempts = 0;

      // If this read fails we stop (and retry later) so that a weaker attempt
      // can never overwrite a better score already on the server.
      final existing = await _supabase
          .from('student_progress')
          .select(
              'exam_12_score, exam_12_time_seconds, exam_12_correct_count, exam_12_total_questions, exam_attempts')
          .eq('id', rowId)
          .eq('record_type', 'progress')
          .maybeSingle()
          .timeout(const Duration(seconds: 5));

      if (existing != null) {
        prevExamAttempts = (existing['exam_attempts'] as num?)?.toInt() ?? 0;
        final prevScore = (existing['exam_12_score'] as num?)?.toInt() ?? 0;
        final prevTime =
            (existing['exam_12_time_seconds'] as num?)?.toInt() ?? 0;
        if (prevScore > bestScore ||
            (prevScore == bestScore && prevTime > 0 && prevTime < bestTime)) {
          bestScore = prevScore;
          bestTime = prevTime;
          bestCorrect = (existing['exam_12_correct_count'] as num?)?.toInt() ??
              bestCorrect;
          bestTotal =
              (existing['exam_12_total_questions'] as num?)?.toInt() ??
                  bestTotal;
        }
      }

      final nowIso = DateTime.now().toUtc().toIso8601String();
      await _supabase.from('student_progress').upsert({
        'id': rowId,
        'record_type': 'progress',
        'student_phone': phone,
        'student_name': name,
        'grade': 12,
        'subject': sub.subject,
        'exam_attempts': prevExamAttempts + 1,
        'exam_12_score': bestScore,
        'exam_12_time_seconds': bestTime,
        'exam_12_correct_count': bestCorrect,
        'exam_12_total_questions': bestTotal,
        'exam_12_stream': sub.stream,
        'exam_12_updated_at': nowIso,
        'last_activity_at': nowIso,
        'updated_at': nowIso,
      }).timeout(const Duration(seconds: 6));

      return true;
    } catch (e) {
      debugPrint('[EntranceExamService] Score sync error: $e');
      return false;
    }
  }

  /// Sends a question error report to `feedback_reports`, or queues it offline.
  static Future<({bool success, bool isOffline, String message})>
      submitQuestionReport(QuestionReportPayload payload) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final phone = prefs.getString('user_phoneNumber') ??
          prefs.getString('phone_number') ??
          '';
      final name = prefs.getString('user_fullName') ??
          prefs.getString('user_name') ??
          'Student';

      final reportId =
          'qr_${DateTime.now().millisecondsSinceEpoch}_${payload.questionNumber}';
      final nowIso = DateTime.now().toUtc().toIso8601String();

      final row = {
        'id': reportId,
        'type': 'question_report',
        'category': 'Question Error Report',
        'grade': 'Grade 12',
        'subject': payload.subject,
        'title': 'Q${payload.questionNumber} - ${payload.reportReason}',
        'description': payload.details.trim(),
        'author_phone': phone,
        'author_name': name,
        'question_id': payload.questionId,
        'stream': payload.stream,
        'question_number': payload.questionNumber,
        'question_excerpt': payload.questionExcerpt.length > 240
            ? '${payload.questionExcerpt.substring(0, 237)}...'
            : payload.questionExcerpt,
        'report_reason': payload.reportReason,
        'status': 'pending',
        'created_at': nowIso,
        'updated_at': nowIso,
      };

      final sentNow = await OfflineManager.enqueueOrSyncQuestionReport(row);
      return (
        success: true,
        isOffline: !sentNow,
        message: sentNow
            ? 'Thank you! Your report has been sent for review.'
            : 'Saved offline! Your report will auto-send when internet returns.',
      );
    } catch (e) {
      debugPrint('[EntranceExamService] submitQuestionReport error: $e');
      return (
        success: false,
        isOffline: false,
        message: 'Could not save report right now. Please try again.',
      );
    }
  }

  static int _asInt(Object? v) => (v as num?)?.toInt() ?? 0;

  /// Turns raw `student_progress` rows into a ranked list.
  ///
  /// With [combineSubjects] every student appears once: subject percentages are
  /// added up, then less time wins. Otherwise each student's best result for
  /// the subject is ranked. Exact ties share the same rank.
  static List<EntranceLeaderboardEntry> rankEntries(
    List<Map<String, dynamic>> rows, {
    required bool combineSubjects,
    Set<String> identityKeys = const {},
  }) {
    // student -> subject -> best row
    final grouped = <String, Map<String, Map<String, dynamic>>>{};
    for (final row in rows) {
      final phone = row['student_phone']?.toString() ?? '';
      final stream = (row['exam_12_stream']?.toString() ?? '').toLowerCase();
      final subject = (row['subject']?.toString() ?? '').toLowerCase();
      final student = '${_normalizeIdentityKey(phone)}|$stream';
      final key = combineSubjects ? student : '$student|$subject';
      final subjects = grouped.putIfAbsent(key, () => {});
      final old = subjects[subject];
      final score = _asInt(row['exam_12_score']);
      final time = _asInt(row['exam_12_time_seconds']);
      if (old == null ||
          score > _asInt(old['exam_12_score']) ||
          (score == _asInt(old['exam_12_score']) &&
              time > 0 &&
              time < _asInt(old['exam_12_time_seconds']))) {
        subjects[subject] = row;
      }
    }

    final unranked = grouped.values.map((subjects) {
      final list = subjects.values.toList();
      final first = list.first;
      int sum(String column) =>
          list.fold(0, (total, r) => total + _asInt(r[column]));
      final points = sum('exam_12_score');
      final phone = first['student_phone']?.toString() ?? '';
      return EntranceLeaderboardEntry(
        rank: 0,
        studentPhone: phone,
        studentName: first['student_name']?.toString() ?? 'Student',
        stream: first['exam_12_stream']?.toString() ?? 'Natural',
        subject: list.length == 1
            ? (first['subject']?.toString() ?? '')
            : 'All',
        points: points,
        subjectsCount: list.length,
        scorePercent: (points / list.length).round(),
        timeSpentSeconds: sum('exam_12_time_seconds'),
        correctCount: sum('exam_12_correct_count'),
        totalQuestions: sum('exam_12_total_questions'),
        isCurrentUser: identityKeys.contains(phone.trim().toLowerCase()) ||
            identityKeys.contains(_normalizeIdentityKey(phone)),
        isPendingLocal: list.any((r) => r['pending'] == true),
      );
    }).toList();

    int time(EntranceLeaderboardEntry e) =>
        e.timeSpentSeconds > 0 ? e.timeSpentSeconds : 1 << 30;
    unranked.sort((a, b) {
      if (a.points != b.points) return b.points.compareTo(a.points);
      if (time(a) != time(b)) return time(a).compareTo(time(b));
      return a.studentName.compareTo(b.studentName);
    });

    final ranked = <EntranceLeaderboardEntry>[];
    for (var i = 0; i < unranked.length; i++) {
      final e = unranked[i];
      final tied = i > 0 &&
          ranked[i - 1].points == e.points &&
          ranked[i - 1].timeSpentSeconds == e.timeSpentSeconds;
      ranked.add(EntranceLeaderboardEntry(
        rank: tied ? ranked[i - 1].rank : i + 1,
        studentPhone: e.studentPhone,
        studentName: e.studentName,
        stream: e.stream,
        subject: e.subject,
        points: e.points,
        subjectsCount: e.subjectsCount,
        scorePercent: e.scorePercent,
        timeSpentSeconds: e.timeSpentSeconds,
        correctCount: e.correctCount,
        totalQuestions: e.totalQuestions,
        isCurrentUser: e.isCurrentUser,
        isPendingLocal: e.isPendingLocal,
      ));
    }
    return ranked;
  }

  static EntranceLeaderboardEntry? _currentUserOf(
      List<EntranceLeaderboardEntry> entries) {
    for (final e in entries) {
      if (e.isCurrentUser) return e;
    }
    return null;
  }

  /// Fetches live Grade 12 Entrance Exam Leaderboard.
  static Future<EntranceLeaderboardResult> fetchLiveLeaderboard({
    required String subject,
    String? streamFilter,
    int limit = 100,
  }) async {
    final bool hasNet = await OfflineManager.isNetworkAvailable();
    if (!hasNet) {
      return const EntranceLeaderboardResult(isOffline: true);
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final studentId = await _studentId(prefs);
      final identityKeys = {
        ..._buildUserIdentityKeys(prefs),
        studentId.toLowerCase(),
      };
      final combine = subject.isEmpty || subject == 'All';
      final allStreams = streamFilter == null ||
          streamFilter.isEmpty ||
          streamFilter == 'All';
      final String wantedStream = streamFilter ?? '';

      // Read in pages: one request returns at most 1000 rows.
      const pageSize = 1000;
      const maxPages = 10;
      final rows = <Map<String, dynamic>>[];
      for (var page = 0; page < maxPages; page++) {
        var query = _supabase
            .from('student_progress')
            .select(
                'student_phone, student_name, subject, exam_12_score, exam_12_time_seconds, exam_12_correct_count, exam_12_total_questions, exam_12_stream')
            .eq('record_type', 'progress')
            .eq('grade', 12)
            .gt('exam_12_score', 0);
        if (!combine) query = query.ilike('subject', subject);
        if (!allStreams) query = query.ilike('exam_12_stream', wantedStream);

        final batch = await query
            .order('id', ascending: true)
            .range(page * pageSize, (page + 1) * pageSize - 1)
            .timeout(const Duration(seconds: 10));
        rows.addAll(batch);
        if (batch.length < pageSize) break;
      }

      final ranked = rankEntries(rows,
          combineSubjects: combine, identityKeys: identityKeys);
      EntranceLeaderboardEntry? mine = _currentUserOf(ranked);

      // Scores still waiting to sync only affect the student's own card.
      final pending = (await EntranceExamDb.getPendingSyncSubmissions())
          .where((p) =>
              (combine || p.subject.toLowerCase() == subject.toLowerCase()) &&
              (allStreams ||
                  p.stream.toLowerCase() == wantedStream.toLowerCase()))
          .toList();
      if (pending.isNotEmpty) {
        final withLocal = rankEntries(
          [
            ...rows,
            for (final p in pending)
              {
                'student_phone': studentId,
                'student_name': prefs.getString('user_fullName') ??
                    prefs.getString('user_name') ??
                    'Student',
                'subject': p.subject,
                'exam_12_stream': p.stream,
                'exam_12_score': p.scorePercent,
                'exam_12_time_seconds': p.timeSpentSeconds,
                'exam_12_correct_count': p.correctCount,
                'exam_12_total_questions': p.totalQuestions,
                'pending': true,
              },
          ],
          combineSubjects: combine,
          identityKeys: identityKeys,
        );
        mine = _currentUserOf(withLocal) ?? mine;
      }

      return EntranceLeaderboardResult(
        entries: ranked.take(limit).toList(),
        currentUserEntry: mine,
        totalParticipants: ranked.length,
      );
    } catch (e) {
      debugPrint('[EntranceExamService] fetchLiveLeaderboard error: $e');
      return const EntranceLeaderboardResult(hasError: true);
    }
  }
}
