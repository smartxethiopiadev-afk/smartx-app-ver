import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/entrance_exam_models.dart';
import '../models/question_model.dart';
import 'analytics_service.dart';
import 'entrance_exam_db.dart';
import 'offline_manager.dart';
import 'subscription_service.dart';

class EntranceExamService {
  static final SupabaseClient _supabase = Supabase.instance.client;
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
  /// When online, fetches from Supabase `exam_questions`; when offline (or if online empty & cached), loads from SharedPreferences.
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

  /// Downloads all Grade 12 Entrance Exam questions for a stream + subject and persists them in SharedPreferences.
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

    // Log analytics non-blockingly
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
        debugPrint('[EntranceExamService] Batch download skipped ${meta.name}: $e');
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
    if (digits.length == 9 && (digits.startsWith('9') || digits.startsWith('7'))) {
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

  /// Queries Supabase `exam_questions` for Grade 12 questions strictly matching stream & subject.
  static Future<List<QuestionModel>> _fetchRemoteSubjectQuestions(
    EntranceSubjectMeta subjectMeta, {
    required EntranceStream stream,
  }) async {
    final String streamKey = stream.key.toLowerCase();
    final String oppositeStream =
        stream == EntranceStream.natural ? 'social' : 'natural';
    final List<Map<String, dynamic>> rawRows = [];

    for (final stem in subjectMeta.queryStems) {
      if (rawRows.isNotEmpty) break;
      try {
        // 1) Try exact stream match first so Natural & Social Mathematics/SAT stay isolated
        final streamResponse = await _supabase
            .from('questions')
            .select('*')
            .eq('question_mode', 'exam')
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

        // 2) Fallback: fetch Grade 12 exam rows, then exclude the opposite stream client-side
        final allResponse = await _supabase
            .from('questions')
            .select('*')
            .eq('question_mode', 'exam')
            .eq('grade', 12)
            .ilike('subject', '%$stem%')
            .order('order_index', ascending: true)
            .order('question_number', ascending: true)
            .timeout(const Duration(seconds: 8));

        for (final item in allResponse) {
          final map = Map<String, dynamic>.from(item);
          final rowStream = (map['stream'] ?? '').toString().trim().toLowerCase();
          if (rowStream.contains(oppositeStream)) continue;
          rawRows.add(map);
        }
        if (rawRows.isNotEmpty) break;
      } catch (e) {
        debugPrint('[EntranceExamService] Query fallback for $stem ($streamKey): $e');
        try {
          final response = await _supabase
              .from('questions')
              .select('*')
              .eq('question_mode', 'exam')
              .eq('grade', 12)
              .ilike('subject', '%$stem%')
              .order('question_number', ascending: true)
              .timeout(const Duration(seconds: 8));
          for (final item in response) {
            final map = Map<String, dynamic>.from(item);
            final rowStream = (map['stream'] ?? '').toString().trim().toLowerCase();
            if (rowStream.contains(oppositeStream)) continue;
            rawRows.add(map);
          }
          if (rawRows.isNotEmpty) break;
        } catch (_) {}
      }
    }

    // Deduplicate by ID and normalized text while keeping full subject order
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
      if (a.orderIndex != b.orderIndex) return a.orderIndex.compareTo(b.orderIndex);
      if (a.questionNumber != b.questionNumber) {
        return a.questionNumber.compareTo(b.questionNumber);
      }
      return a.id.compareTo(b.id);
    });

    return cleaned;
  }

  /// Submits Grade 12 Entrance Exam score to Supabase (`student_learning_progress.exam_12_score`).
  /// Requires an active internet connection; if offline, stores locally as pending sync.
  static Future<EntranceExamSubmission> submitExamScore({
    required EntranceSubjectMeta subjectMeta,
    required EntranceStream stream,
    required int correctCount,
    required int totalQuestions,
    required int timeSpentSeconds,
  }) async {
    final int scorePercent = totalQuestions > 0
        ? ((correctCount / totalQuestions) * 100).round().clamp(0, 100)
        : 0;

    final now = DateTime.now().toUtc();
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

  static Future<bool> _upsertScoreToSupabase(EntranceExamSubmission sub) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawPhone = prefs.getString('user_phoneNumber') ??
          prefs.getString('phone_number') ??
          prefs.getString('device_unique_id') ??
          'guest_student';
      final normPhone = _normalizeIdentityKey(rawPhone);
      final phone = normPhone.isNotEmpty ? normPhone : rawPhone;
      final name = prefs.getString('user_fullName') ??
          prefs.getString('user_name') ??
          'Student';

      final rowId =
          '${phone}_g12_${sub.stream.trim().toLowerCase()}_${sub.subject.toLowerCase()}';

      // Preserve higher score / faster tie-breaker if an existing record exists
      int bestScore = sub.scorePercent;
      int bestTime = sub.timeSpentSeconds;
      int bestCorrect = sub.correctCount;
      int bestTotal = sub.totalQuestions;
      int prevExamAttempts = 0;

      try {
        final existing = await _supabase
            .from('student_learning_progress')
            .select(
                'exam_12_score, exam_12_time_seconds, exam_12_correct_count, exam_12_total_questions, exam_attempts')
            .eq('id', rowId)
            .maybeSingle()
            .timeout(const Duration(seconds: 5));

        if (existing != null) {
          prevExamAttempts = (existing['exam_attempts'] as num?)?.toInt() ?? 0;
          final prevScore = (existing['exam_12_score'] as num?)?.toInt() ?? 0;
          final prevTime = (existing['exam_12_time_seconds'] as num?)?.toInt() ?? 0;
          if (prevScore > bestScore ||
              (prevScore == bestScore && prevTime > 0 && prevTime < bestTime)) {
            bestScore = prevScore;
            bestTime = prevTime;
            bestCorrect = (existing['exam_12_correct_count'] as num?)?.toInt() ?? bestCorrect;
            bestTotal = (existing['exam_12_total_questions'] as num?)?.toInt() ?? bestTotal;
          }
        }
      } catch (_) {}

      final nowIso = DateTime.now().toUtc().toIso8601String();
      await _supabase.from('student_learning_progress').upsert({
        'id': rowId,
        'record_type': 'subject_progress',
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

  /// Sends a question error report to the consolidated `feedback_reports` table.
  /// Requires active online connection.
  static Future<({bool success, bool isOffline, String message})>
      submitQuestionReport(QuestionReportPayload payload) async {
    final bool hasNet = await OfflineManager.isNetworkAvailable();
    if (!hasNet) {
      return (
        success: false,
        isOffline: true,
        message: 'Internet connection is required to submit an error report.',
      );
    }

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
      final excerpt = payload.questionExcerpt.length > 240
          ? '${payload.questionExcerpt.substring(0, 237)}...'
          : payload.questionExcerpt;

      await _supabase.from('feedback_reports').insert({
        'id': reportId,
        'type': 'question_report',
        'category': payload.reportReason,
        'grade': 'Grade 12',
        'subject': payload.subject,
        'unit_number': 1,
        'title': 'Q${payload.questionNumber} (${payload.subject}): ${payload.reportReason}',
        'description': payload.details.trim().isNotEmpty
            ? payload.details.trim()
            : excerpt,
        'author_name': name,
        'author_phone': phone,
        'urgency': 'high',
        'status': 'pending',
        'question_id': payload.questionId,
        'stream': payload.stream,
        'question_number': payload.questionNumber,
        'question_excerpt': excerpt,
        'report_reason': payload.reportReason,
        'created_at': nowIso,
        'updated_at': nowIso,
      }).timeout(const Duration(seconds: 6));

      return (
        success: true,
        isOffline: false,
        message: 'Thank you! Your report has been sent for review.',
      );
    } catch (e) {
      debugPrint('[EntranceExamService] submitQuestionReport error: $e');
      return (
        success: false,
        isOffline: false,
        message: 'Could not send report right now. Please try again.',
      );
    }
  }

  /// Fetches live Grade 12 Entrance Exam Leaderboard ranked by:
  /// 1. Highest score percentage (`exam_12_score` DESC)
  /// 2. Fastest time (`exam_12_time_seconds` ASC)
  /// Always resolves the full ranking list AND locates the current user's exact rank & score.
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
      final identityKeys = _buildUserIdentityKeys(prefs);
      final userName = (prefs.getString('user_fullName') ??
              prefs.getString('user_name') ??
              'You')
          .trim();

      var query = _supabase
          .from('student_learning_progress')
          .select(
              'student_phone, student_name, subject, exam_12_score, exam_12_time_seconds, exam_12_correct_count, exam_12_total_questions, exam_12_stream, exam_12_updated_at')
          .eq('record_type', 'subject_progress')
          .eq('grade', 12)
          .gt('exam_12_score', 0);

      if (subject.isNotEmpty && subject != 'All') {
        query = query.ilike('subject', '%$subject%');
      }

      if (streamFilter != null &&
          streamFilter.isNotEmpty &&
          streamFilter != 'All') {
        query = query.ilike('exam_12_stream', '%$streamFilter%');
      }

      // Fetch up to 500 ranked rows so we accurately compute rank + see all participants
      final response = await query
          .order('exam_12_score', ascending: false)
          .order('exam_12_time_seconds', ascending: true)
          .limit(500)
          .timeout(const Duration(seconds: 10));

      final List<EntranceLeaderboardEntry> allRanked = [];
      EntranceLeaderboardEntry? currentUserEntry;

      int rank = 1;
      for (final row in response) {
        final phone = row['student_phone']?.toString() ?? '';
        final normPhone = _normalizeIdentityKey(phone);
        final isMe = identityKeys.isNotEmpty &&
            (identityKeys.contains(phone.trim().toLowerCase()) ||
                (normPhone.isNotEmpty && identityKeys.contains(normPhone)));

        final entry = EntranceLeaderboardEntry(
          rank: rank++,
          studentPhone: phone,
          studentName: row['student_name']?.toString() ?? 'Student',
          stream: row['exam_12_stream']?.toString() ?? 'Natural',
          subject: row['subject']?.toString() ?? subject,
          scorePercent: (row['exam_12_score'] as num?)?.toInt() ?? 0,
          timeSpentSeconds: (row['exam_12_time_seconds'] as num?)?.toInt() ?? 0,
          correctCount: (row['exam_12_correct_count'] as num?)?.toInt() ?? 0,
          totalQuestions: (row['exam_12_total_questions'] as num?)?.toInt() ?? 0,
          updatedAt: DateTime.tryParse(row['exam_12_updated_at']?.toString() ?? ''),
          isCurrentUser: isMe,
        );
        allRanked.add(entry);
        if (isMe && currentUserEntry == null) {
          currentUserEntry = entry;
        }
      }

      // If current user took an exam locally that is pending sync (or not yet on server),
      // surface their local pending result in their personal summary banner.
      if (currentUserEntry == null) {
        final localBest = await EntranceExamDb.getBestLocalSubmission(
          subject: subject,
          streamFilter: streamFilter,
        );
        if (localBest != null && localBest.scorePercent > 0) {
          int estimatedRank = 1;
          for (final e in allRanked) {
            if (e.scorePercent > localBest.scorePercent ||
                (e.scorePercent == localBest.scorePercent &&
                    e.timeSpentSeconds > 0 &&
                    localBest.timeSpentSeconds > 0 &&
                    e.timeSpentSeconds < localBest.timeSpentSeconds)) {
              estimatedRank++;
            }
          }
          currentUserEntry = EntranceLeaderboardEntry(
            rank: estimatedRank,
            studentPhone: prefs.getString('user_phoneNumber') ??
                prefs.getString('device_unique_id') ??
                '',
            studentName: userName.isEmpty ? 'You' : userName,
            stream: localBest.stream,
            subject: localBest.subject,
            scorePercent: localBest.scorePercent,
            timeSpentSeconds: localBest.timeSpentSeconds,
            correctCount: localBest.correctCount,
            totalQuestions: localBest.totalQuestions,
            updatedAt: localBest.submittedAt,
            isCurrentUser: true,
            isPendingLocal: !localBest.isSynced,
          );
        }
      }

      final visibleEntries =
          allRanked.length > limit ? allRanked.sublist(0, limit) : allRanked;

      return EntranceLeaderboardResult(
        entries: visibleEntries,
        currentUserEntry: currentUserEntry,
        totalParticipants: allRanked.length,
        isOffline: false,
      );
    } catch (e) {
      debugPrint('[EntranceExamService] fetchLiveLeaderboard error: $e');
      return const EntranceLeaderboardResult(isOffline: false);
    }
  }
}
