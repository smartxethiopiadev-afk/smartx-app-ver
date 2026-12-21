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
import 'feedback_service.dart';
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

  /// Resolves the identity used for BOTH submitting and reading competition
  /// results, so a student always finds their own row on the leaderboard.
  static ({String phone, String name}) _resolveIdentity(SharedPreferences prefs) {
    final rawPhone = prefs.getString('user_phoneNumber') ??
        prefs.getString('phone_number') ??
        prefs.getString('registered_phone') ??
        prefs.getString('device_unique_id') ??
        '';
    final norm = _normalizeIdentityKey(rawPhone);
    final phone = norm.isNotEmpty ? norm : rawPhone.trim();
    final name = (prefs.getString('user_fullName') ??
            prefs.getString('user_name') ??
            'Student')
        .trim();
    return (phone: phone, name: name.isEmpty ? 'Student' : name);
  }

  /// Sends one competition result to the `submit_competition_score` RPC.
  /// The database keeps the best score (then fastest time) per student/subject.
  static Future<bool> _upsertScoreToSupabase(EntranceExamSubmission sub) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = _resolveIdentity(prefs);
      if (id.phone.isEmpty) return false;

      final dynamic res = await _supabase.rpc('submit_competition_score', params: {
        'p_phone': id.phone,
        'p_name': id.name,
        'p_stream': sub.stream.trim().toLowerCase(),
        'p_subject': sub.subject,
        'p_correct': sub.correctCount,
        'p_total': sub.totalQuestions,
        'p_time_seconds': sub.timeSpentSeconds,
      }).timeout(const Duration(seconds: 8));

      if (res is Map && res['success'] == true) return true;
      debugPrint('[EntranceExamService] Score rejected: $res');
      return false;
    } catch (e) {
      debugPrint('[EntranceExamService] Score sync error: $e');
      return false;
    }
  }

  /// Sends a question error report through the shared report system
  /// (`FeedbackService` -> `feedback_reports`). Works offline: the report is
  /// stored on the device and re-sent automatically later.
  static Future<({bool success, bool isOffline, String message})>
      submitQuestionReport(QuestionReportPayload payload) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = _resolveIdentity(prefs);
      final excerpt = payload.questionExcerpt.trim();

      final item = FeedbackReportItem(
        id: FeedbackService.generateTicketId(),
        type: 'question_report',
        category: payload.reportReason,
        grade: 'Grade 12',
        subject: payload.subject,
        title: 'Q${payload.questionNumber} - ${payload.reportReason}',
        description: payload.details.trim(),
        authorName: id.name,
        authorPhone: id.phone,
        urgency: payload.reportReason.toLowerCase().contains('wrong')
            ? 'high'
            : 'normal',
        status: 'under_review',
        createdAt: DateTime.now(),
        questionId: payload.questionId,
        stream: payload.stream,
        questionNumber: payload.questionNumber,
        questionExcerpt:
            excerpt.length > 240 ? '${excerpt.substring(0, 237)}...' : excerpt,
        reportReason: payload.reportReason,
      );

      final res = await FeedbackService.submitItemWithStatus(item);
      return (
        success: res.savedLocally,
        isOffline: !res.syncedToCloud,
        message: res.syncedToCloud
            ? 'Thank you! Your report has been sent for review.'
            : (res.savedLocally
                ? 'Saved on your phone. It will be sent when internet returns.'
                : 'Could not save report right now. Please try again.'),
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

  static String _leaderboardCacheKey(String subject, String? stream) =>
      'ee_lb_cache_v2_${subject.trim().toLowerCase()}_${(stream ?? 'all').trim().toLowerCase()}';

  static Future<EntranceLeaderboardResult?> _readLeaderboardCache(
    SharedPreferences prefs,
    String subject,
    String? stream, {
    required bool offline,
    required bool hasError,
  }) async {
    final raw = prefs.getString(_leaderboardCacheKey(subject, stream));
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final entries = (m['entries'] as List? ?? const [])
          .whereType<Map>()
          .map((e) =>
              EntranceLeaderboardEntry.fromRpc(Map<String, dynamic>.from(e)))
          .toList();
      final meRaw = m['me'];
      return EntranceLeaderboardResult(
        entries: entries,
        currentUserEntry: meRaw is Map
            ? EntranceLeaderboardEntry.fromRpc(Map<String, dynamic>.from(meRaw))
            : null,
        totalParticipants: (m['total'] as num?)?.toInt() ?? entries.length,
        isOffline: offline && entries.isEmpty,
        isCached: true,
        cachedAt: DateTime.tryParse((m['cached_at'] ?? '').toString()),
        hasError: hasError && entries.isEmpty,
      );
    } catch (_) {
      return null;
    }
  }

  /// Fetches the live Grade 12 Entrance Exam leaderboard from the
  /// `get_competition_leaderboard` RPC (ranked inside the database).
  /// Falls back to the last saved copy when offline or when the server fails.
  static Future<EntranceLeaderboardResult> fetchLiveLeaderboard({
    required String subject,
    String? streamFilter,
    int limit = 100,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final String subj = subject.isEmpty ? 'All' : subject;
    final String? streamKey =
        (streamFilter == null || streamFilter.isEmpty || streamFilter == 'All')
            ? null
            : streamFilter;

    final bool hasNet = await OfflineManager.isNetworkAvailable();
    if (!hasNet) {
      return await _readLeaderboardCache(prefs, subj, streamKey,
              offline: true, hasError: false) ??
          const EntranceLeaderboardResult(isOffline: true);
    }

    try {
      final id = _resolveIdentity(prefs);
      final dynamic res =
          await _supabase.rpc('get_competition_leaderboard', params: {
        'p_subject': subj,
        'p_stream': streamKey ?? 'All',
        'p_phone': id.phone,
        'p_limit': limit,
      }).timeout(const Duration(seconds: 10));

      if (res is! Map) throw Exception('Unexpected leaderboard response');
      final map = Map<String, dynamic>.from(res);

      final entries = (map['entries'] as List? ?? const [])
          .whereType<Map>()
          .map((e) =>
              EntranceLeaderboardEntry.fromRpc(Map<String, dynamic>.from(e)))
          .toList();
      final int total = (map['total'] as num?)?.toInt() ?? entries.length;
      EntranceLeaderboardEntry? me = map['me'] is Map
          ? EntranceLeaderboardEntry.fromRpc(
              Map<String, dynamic>.from(map['me'] as Map))
          : null;

      // Save a copy so the board can still be viewed offline.
      await prefs.setString(
        _leaderboardCacheKey(subj, streamKey),
        jsonEncode({
          'cached_at': DateTime.now().toUtc().toIso8601String(),
          'total': total,
          'entries': entries.map((e) => e.toRpcJson()).toList(),
          'me': me?.toRpcJson(),
        }),
      );

      // Score earned offline and not synced yet: show it as a local estimate.
      if (me == null && subj != 'All') {
        final localBest = await EntranceExamDb.getBestLocalSubmission(
          subject: subj,
          streamFilter: streamKey,
        );
        if (localBest != null && localBest.scorePercent > 0 && !localBest.isSynced) {
          int estimatedRank = 1;
          for (final e in entries) {
            final bool better = e.scorePercent > localBest.scorePercent ||
                (e.scorePercent == localBest.scorePercent &&
                    e.timeSpentSeconds > 0 &&
                    localBest.timeSpentSeconds > 0 &&
                    e.timeSpentSeconds < localBest.timeSpentSeconds);
            if (better) estimatedRank++;
          }
          me = EntranceLeaderboardEntry(
            rank: estimatedRank,
            studentPhone: '',
            studentName: id.name,
            stream: localBest.stream,
            subject: localBest.subject,
            scorePercent: localBest.scorePercent,
            timeSpentSeconds: localBest.timeSpentSeconds,
            correctCount: localBest.correctCount,
            totalQuestions: localBest.totalQuestions,
            updatedAt: localBest.submittedAt,
            isCurrentUser: true,
            isPendingLocal: true,
          );
        }
      }

      return EntranceLeaderboardResult(
        entries: entries,
        currentUserEntry: me,
        totalParticipants: total,
      );
    } catch (e) {
      debugPrint('[EntranceExamService] fetchLiveLeaderboard error: $e');
      return await _readLeaderboardCache(prefs, subj, streamKey,
              offline: false, hasError: true) ??
          const EntranceLeaderboardResult(hasError: true);
    }
  }
}
