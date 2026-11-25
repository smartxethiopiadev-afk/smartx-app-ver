import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'entrance_exam_db.dart';
import 'offline_manager.dart';

/// Represents a student's progress across multiple learning dimensions for a subject
class SubjectProgressModel {
  final String subject;
  final int grade;
  final int totalUnits;
  final int notesDownloaded;
  final int practiceQuestionsAttempted;
  final int practiceAccuracy; // 0 - 100
  final int examAttempts;
  final int examAverageScore; // 0 - 100
  final int videosWatched;
  final int videosDownloaded;

  SubjectProgressModel({
    required this.subject,
    required this.grade,
    required this.totalUnits,
    required this.notesDownloaded,
    required this.practiceQuestionsAttempted,
    required this.practiceAccuracy,
    required this.examAttempts,
    required this.examAverageScore,
    required this.videosWatched,
    required this.videosDownloaded,
  });

  /// Computes composite mastery percentage (0 - 100)
  int get compositeMastery {
    final noteWeight = (notesDownloaded / (totalUnits > 0 ? totalUnits : 1)).clamp(0.0, 1.0) * 25;
    final practiceWeight = (practiceAccuracy / 100.0).clamp(0.0, 1.0) * 35;
    final examWeight = (examAverageScore / 100.0).clamp(0.0, 1.0) * 25;
    final videoWeight = (videosWatched / (totalUnits > 0 ? totalUnits : 1)).clamp(0.0, 1.0) * 15;
    return (noteWeight + practiceWeight + examWeight + videoWeight).round().clamp(0, 100);
  }

  /// Status badge key: mastered, advanced, in_progress, needs_work
  String get masteryLevel {
    final score = compositeMastery;
    if (score >= 80) return 'mastered';
    if (score >= 50) return 'advanced';
    if (score > 15) return 'in_progress';
    return 'needs_work';
  }
}

/// Represents a row in the Supabase public.student_learning_progress table
class StudentProgressDbRecord {
  final String id;
  final String studentPhone;
  final String studentName;
  final int grade;
  final String subject;
  final int totalUnits;
  final int notesDownloaded;
  final int practiceQuestionsSolved;
  final int practiceAccuracy;
  final int examAttempts;
  final int examAverageScore;
  final int exam12Score;
  final int exam12TimeSeconds;
  final int videosWatched;
  final int videosDownloaded;
  final int studyStreakDays;
  final int compositeMastery;
  final String masteryLevel;
  final bool isLiked;
  final String report;
  final DateTime? lastActivityAt;

  StudentProgressDbRecord({
    required this.id,
    required this.studentPhone,
    required this.studentName,
    required this.grade,
    required this.subject,
    required this.totalUnits,
    required this.notesDownloaded,
    required this.practiceQuestionsSolved,
    required this.practiceAccuracy,
    required this.examAttempts,
    required this.examAverageScore,
    this.exam12Score = 0,
    this.exam12TimeSeconds = 0,
    required this.videosWatched,
    required this.videosDownloaded,
    required this.studyStreakDays,
    required this.compositeMastery,
    required this.masteryLevel,
    this.isLiked = false,
    this.report = '',
    this.lastActivityAt,
  });

  factory StudentProgressDbRecord.fromMap(Map<String, dynamic> map) {
    return StudentProgressDbRecord(
      id: map['id']?.toString() ?? '',
      studentPhone: map['student_phone']?.toString() ?? '',
      studentName: map['student_name']?.toString() ?? 'Student',
      grade: (map['grade'] as num?)?.toInt() ?? 12,
      subject: map['subject']?.toString() ?? 'Mathematics',
      totalUnits: (map['total_units'] as num?)?.toInt() ?? 6,
      notesDownloaded: (map['notes_downloaded'] as num?)?.toInt() ?? 0,
      practiceQuestionsSolved: (map['practice_questions_solved'] as num?)?.toInt() ?? 0,
      practiceAccuracy: (map['practice_accuracy'] as num?)?.toInt() ?? 0,
      examAttempts: (map['exam_attempts'] as num?)?.toInt() ?? 0,
      examAverageScore: (map['exam_average_score'] as num?)?.toInt() ?? 0,
      exam12Score: (map['exam_12_score'] as num?)?.toInt() ?? 0,
      exam12TimeSeconds: (map['exam_12_time_seconds'] as num?)?.toInt() ?? 0,
      videosWatched: (map['videos_watched'] as num?)?.toInt() ?? 0,
      videosDownloaded: (map['videos_downloaded'] as num?)?.toInt() ?? 0,
      studyStreakDays: (map['study_streak_days'] as num?)?.toInt() ?? 1,
      compositeMastery: (map['composite_mastery'] as num?)?.toInt() ?? 0,
      masteryLevel: map['mastery_level']?.toString() ?? 'needs_work',
      isLiked: map['is_liked'] == true,
      report: map['report']?.toString() ?? '',
      lastActivityAt: map['last_activity_at'] != null
          ? DateTime.tryParse(map['last_activity_at'].toString())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'student_phone': studentPhone,
      'student_name': studentName,
      'grade': grade,
      'subject': subject,
      'total_units': totalUnits,
      'notes_downloaded': notesDownloaded,
      'practice_questions_solved': practiceQuestionsSolved,
      'practice_accuracy': practiceAccuracy,
      'exam_attempts': examAttempts,
      'exam_average_score': examAverageScore,
      'exam_12_score': exam12Score,
      'exam_12_time_seconds': exam12TimeSeconds,
      'videos_watched': videosWatched,
      'videos_downloaded': videosDownloaded,
      'study_streak_days': studyStreakDays,
      'composite_mastery': compositeMastery,
      'mastery_level': masteryLevel,
      'is_liked': isLiked,
      'report': report,
      'last_activity_at': lastActivityAt?.toIso8601String(),
    };
  }
}

/// Aggregates real student progress across multiple learning systems (zero seed/mock records).
class StudentProgressService {
  static const String _homeLikedKey = 'home_progressive_liked_v1';
  static const String _homeLikesCountKey = 'home_progressive_likes_count_v1';

  static const List<String> standardSubjectsG9_10 = [
    'Mathematics',
    'Physics',
    'Chemistry',
    'Biology',
    'English',
    'Civics',
    'Geography',
    'History',
    'ICT',
  ];

  static const List<String> standardSubjectsG11_12 = [
    'Mathematics',
    'Physics',
    'Chemistry',
    'Biology',
    'English',
    'Economics',
    'Agriculture',
    'Geography',
    'History',
    'ICT',
  ];

  /// Reads current Home progressive Like state & syncs count from Supabase if online.
  static Future<Map<String, dynamic>> getHomeLikeState() async {
    final prefs = await SharedPreferences.getInstance();
    bool liked = prefs.getBool(_homeLikedKey) ?? false;
    int likesCount = prefs.getInt(_homeLikesCountKey) ?? 0;

    try {
      final online = await OfflineManager.isNetworkAvailable();
      if (online) {
        final phone = prefs.getString('user_phoneNumber') ??
            prefs.getString('registered_phone') ??
            prefs.getString('student_phone') ??
            '';
        if (phone.isNotEmpty) {
          final res = await Supabase.instance.client
              .from('students')
              .select('liked_app, likes_count')
              .eq('phone_number', phone)
              .limit(1)
              .timeout(const Duration(seconds: 4));
          if (res.isNotEmpty) {
            liked = res.first['liked_app'] == true;
            likesCount = (res.first['likes_count'] as num?)?.toInt() ?? likesCount;
            await prefs.setBool(_homeLikedKey, liked);
            await prefs.setInt(_homeLikesCountKey, likesCount);
          }
        }
      }
    } catch (e) {
      debugPrint('[StudentProgressService] getHomeLikeState notice: $e');
    }

    return {'liked': liked, 'likesCount': likesCount};
  }

  /// Toggles Home progressive Like button & syncs with Supabase `students` & `student_learning_progress`.
  static Future<Map<String, dynamic>> toggleHomeLike({required int grade}) async {
    final prefs = await SharedPreferences.getInstance();
    final bool currentLiked = prefs.getBool(_homeLikedKey) ?? false;
    final int currentCount = prefs.getInt(_homeLikesCountKey) ?? 0;

    final bool nextLiked = !currentLiked;
    int nextCount = nextLiked ? (currentCount + 1) : (currentCount > 0 ? currentCount - 1 : 0);

    await prefs.setBool(_homeLikedKey, nextLiked);
    await prefs.setInt(_homeLikesCountKey, nextCount);

    try {
      final online = await OfflineManager.isNetworkAvailable();
      if (online) {
        final phone = prefs.getString('user_phoneNumber') ??
            prefs.getString('registered_phone') ??
            prefs.getString('student_phone') ??
            '';
        final name = prefs.getString('user_fullName') ??
            prefs.getString('user_name') ??
            'Student';
        final safeGrade = [9, 10, 11, 12].contains(grade) ? grade : 12;

        if (phone.isNotEmpty) {
          try {
            final rpcRes = await Supabase.instance.client
                .rpc('toggle_student_home_like', params: {
                  'p_phone_number': phone,
                  'p_liked': nextLiked,
                })
                .timeout(const Duration(seconds: 5));
            if (rpcRes is Map && rpcRes['likes_count'] is num) {
              nextCount = (rpcRes['likes_count'] as num).toInt();
              await prefs.setInt(_homeLikesCountKey, nextCount);
            }
          } catch (_) {}

          final nowIso = DateTime.now().toUtc().toIso8601String();
          await Supabase.instance.client.from('student_learning_progress').upsert({
            'id': '${phone}_g${safeGrade}_home_like',
            'student_phone': phone,
            'student_name': name,
            'grade': safeGrade,
            'subject': 'General',
            'is_liked': nextLiked,
            'liked_at': nowIso,
            'last_activity_at': nowIso,
            'updated_at': nowIso,
          }).timeout(const Duration(seconds: 5));
        }
      }
    } catch (e) {
      debugPrint('[StudentProgressService] toggleHomeLike sync notice: $e');
    }

    return {'liked': nextLiked, 'likesCount': nextCount};
  }

  /// Loads full progress across all dimensions for a specific grade
  static Future<Map<String, dynamic>> loadFullStudentProgress(int grade) async {
    final prefs = await SharedPreferences.getInstance();

    final allPdfs = await OfflineManager.getAllOfflinePdfs();
    final gradePdfs = allPdfs.where((p) => p.grade == grade).toList();

    final allVideos = await OfflineManager.getOfflineVideos();
    final gradeVideos = allVideos.where((v) => v.grade == grade).toList();

    final streakDays = await _calculateStreak(prefs);

    final List<String> subjects = (grade >= 11) ? standardSubjectsG11_12 : standardSubjectsG9_10;
    final List<SubjectProgressModel> subjectProgressList = [];

    int totalQuestionsSolved = 0;
    int totalExamAttempts = 0;
    int totalExamScoreSum = 0;

    for (final sub in subjects) {
      final subLower = sub.toLowerCase();
      final subNotes = gradePdfs.where((p) => p.subject.toLowerCase() == subLower).length;
      final subVideosDownloaded = gradeVideos.where((v) => v.subject.toLowerCase() == subLower).length;
      final watchedCount = prefs.getInt('watched_count_${grade}_$subLower') ?? subVideosDownloaded;

      int practiceCount = 0;
      int practiceCorrect = 0;
      int examAttempts = 0;
      int examScoreSum = 0;

      for (int unit = 1; unit <= 10; unit++) {
        final pScore = prefs.getInt('best_score_${grade}_${subLower}_u$unit') ??
            prefs.getInt('best_score_${grade}_${sub}_u$unit') ??
            prefs.getInt('best_score_${grade}_${subLower}_$unit') ??
            prefs.getInt('best_score_${grade}_${sub}_$unit') ??
            prefs.getInt('quiz_score_${grade}_${subLower}_u$unit') ??
            prefs.getInt('quiz_score_${grade}_${sub}_u$unit');
        if (pScore != null && pScore > 0) {
          practiceCount += 10;
          practiceCorrect += (pScore / 10).round();
        }

        final eScore = prefs.getInt('exam_score_${grade}_${subLower}_u$unit') ??
            prefs.getInt('exam_score_${grade}_${sub}_u$unit') ??
            prefs.getInt('exam_score_${grade}_${subLower}_$unit') ??
            prefs.getInt('exam_score_${grade}_${sub}_$unit');
        if (eScore != null && eScore > 0) {
          examAttempts++;
          examScoreSum += eScore;
        }
      }

      if (grade == 12) {
        final eeSub = await EntranceExamDb.getBestLocalSubmission(subject: sub);
        if (eeSub != null && eeSub.scorePercent > 0) {
          examAttempts++;
          examScoreSum += eeSub.scorePercent;
        }
      }

      totalQuestionsSolved += practiceCount;
      totalExamAttempts += examAttempts;
      totalExamScoreSum += examScoreSum;

      final practiceAccuracy = practiceCount > 0 ? ((practiceCorrect / practiceCount) * 100).round() : 0;
      final examAverage = examAttempts > 0 ? (examScoreSum / examAttempts).round() : 0;

      subjectProgressList.add(SubjectProgressModel(
        subject: sub,
        grade: grade,
        totalUnits: 6,
        notesDownloaded: subNotes,
        practiceQuestionsAttempted: practiceCount,
        practiceAccuracy: practiceAccuracy,
        examAttempts: examAttempts,
        examAverageScore: examAverage,
        videosWatched: watchedCount,
        videosDownloaded: subVideosDownloaded,
      ));
    }

    final int overallMastery = subjectProgressList.isNotEmpty
        ? (subjectProgressList.map((s) => s.compositeMastery).reduce((a, b) => a + b) / subjectProgressList.length).round()
        : 0;

    final int overallExamAvg = totalExamAttempts > 0 ? (totalExamScoreSum / totalExamAttempts).round() : 0;

    _syncProgressToSupabase(grade, subjectProgressList, streakDays);

    return {
      'grade': grade,
      'overallMastery': overallMastery,
      'totalNotesDownloaded': gradePdfs.length,
      'totalQuestionsSolved': totalQuestionsSolved,
      'totalExamAttempts': totalExamAttempts,
      'overallExamAvg': overallExamAvg,
      'totalVideosOffline': gradeVideos.length,
      'studyStreakDays': streakDays,
      'subjectProgressList': subjectProgressList,
    };
  }

  /// Syncs only active, non-empty student progress summaries to Supabase
  static Future<void> _syncProgressToSupabase(
    int grade,
    List<SubjectProgressModel> list,
    int streakDays,
  ) async {
    try {
      final online = await OfflineManager.isNetworkAvailable();
      if (!online) return;

      final activeItems = list
          .where((item) =>
              item.notesDownloaded > 0 ||
              item.practiceQuestionsAttempted > 0 ||
              item.examAttempts > 0 ||
              item.videosWatched > 0 ||
              item.videosDownloaded > 0)
          .toList();
      if (activeItems.isEmpty) return;

      final prefs = await SharedPreferences.getInstance();
      final phone = prefs.getString('user_phoneNumber') ??
          prefs.getString('phone_number') ??
          prefs.getString('device_unique_id') ??
          '';
      if (phone.isEmpty) return;

      final name = prefs.getString('user_fullName') ??
          prefs.getString('user_name') ??
          'Student';

      final digest = activeItems
          .map((i) =>
              '${i.subject}:${i.notesDownloaded}:${i.practiceQuestionsAttempted}:${i.practiceAccuracy}:${i.examAttempts}:${i.examAverageScore}:${i.videosWatched}:${i.videosDownloaded}')
          .join('|');
      final hashKey = 'last_progress_sync_hash_g$grade';
      final tsKey = 'last_progress_sync_ts_g$grade';
      final lastHash = prefs.getString(hashKey);
      final lastTs = prefs.getInt(tsKey) ?? 0;
      final nowMs = DateTime.now().millisecondsSinceEpoch;

      if (lastHash == digest && (nowMs - lastTs) < const Duration(minutes: 3).inMilliseconds) {
        return;
      }

      final nowIso = DateTime.now().toUtc().toIso8601String();
      final List<Map<String, dynamic>> batchRows = activeItems.map((item) {
        return {
          'id': '${phone}_g${grade}_${item.subject.toLowerCase()}',
          'student_phone': phone,
          'student_name': name,
          'grade': grade,
          'subject': item.subject,
          'total_units': item.totalUnits,
          'notes_downloaded': item.notesDownloaded,
          'practice_questions_solved': item.practiceQuestionsAttempted,
          'practice_accuracy': item.practiceAccuracy,
          'exam_attempts': item.examAttempts,
          'exam_average_score': item.examAverageScore,
          'videos_watched': item.videosWatched,
          'videos_downloaded': item.videosDownloaded,
          'study_streak_days': streakDays,
          'composite_mastery': item.compositeMastery,
          'mastery_level': item.masteryLevel,
          'last_activity_at': nowIso,
          'updated_at': nowIso,
        };
      }).toList();

      await Supabase.instance.client
          .from('student_learning_progress')
          .upsert(batchRows)
          .timeout(const Duration(seconds: 6));

      await prefs.setString(hashKey, digest);
      await prefs.setInt(tsKey, nowMs);
    } catch (e) {
      debugPrint('[StudentProgressService] Database sync notice: $e');
    }
  }

  /// Fetches aggregated learning statistics across students from Supabase
  static Future<Map<String, dynamic>> fetchDatabaseProgressOverview(int grade) async {
    try {
      final response = await Supabase.instance.client
          .from('student_learning_progress')
          .select('student_phone, composite_mastery, notes_downloaded, practice_questions_solved')
          .eq('grade', grade)
          .limit(100)
          .timeout(const Duration(seconds: 4));

      if (response.isNotEmpty) {
        final Set<String> uniqueStudents = {};
        int totalMasterySum = 0;
        int totalNotesDownloaded = 0;
        int totalQuestionsSolved = 0;

        for (final row in response) {
          final map = row;
          final ph = map['student_phone']?.toString() ?? '';
          if (ph.isNotEmpty) uniqueStudents.add(ph);
          totalMasterySum += (map['composite_mastery'] as int? ?? 0);
          totalNotesDownloaded += (map['notes_downloaded'] as int? ?? 0);
          totalQuestionsSolved += (map['practice_questions_solved'] as int? ?? 0);
        }

        final avgMastery = (totalMasterySum / response.length).round();

        return {
          'hasDatabaseData': true,
          'totalActiveStudents': uniqueStudents.length,
          'averageMastery': avgMastery,
          'totalNotesDownloaded': totalNotesDownloaded,
          'totalQuestionsSolved': totalQuestionsSolved,
        };
      }
    } catch (e) {
      debugPrint('[StudentProgressService] fetchDatabaseProgressOverview notice: $e');
    }

    return {
      'hasDatabaseData': false,
      'totalActiveStudents': 0,
      'averageMastery': 0,
      'totalNotesDownloaded': 0,
      'totalQuestionsSolved': 0,
    };
  }

  /// Fetches slim student progress records strictly from Supabase (returns empty when DB empty)
  static Future<List<StudentProgressDbRecord>> fetchAllDatabaseProgressRecords({int? gradeFilter}) async {
    final List<StudentProgressDbRecord> list = [];

    try {
      var query = Supabase.instance.client
          .from('student_learning_progress')
          .select(
              'id, student_phone, student_name, grade, subject, total_units, notes_downloaded, practice_questions_solved, practice_accuracy, exam_attempts, exam_average_score, exam_12_score, exam_12_time_seconds, videos_watched, videos_downloaded, study_streak_days, composite_mastery, mastery_level, is_liked, report, last_activity_at');

      if (gradeFilter != null && gradeFilter > 0) {
        query = query.eq('grade', gradeFilter);
      }

      final response = await query
          .order('composite_mastery', ascending: false)
          .limit(100)
          .timeout(const Duration(seconds: 4));

      if (response.isNotEmpty) {
        for (final row in response) {
          try {
            list.add(StudentProgressDbRecord.fromMap(Map<String, dynamic>.from(row)));
          } catch (e) {
            debugPrint('[StudentProgressService] Error parsing db progress row: $e');
          }
        }
      }
    } catch (e) {
      debugPrint('[StudentProgressService] fetchAllDatabaseProgressRecords notice: $e');
    }

    return list;
  }

  static Future<int> _calculateStreak(SharedPreferences prefs) async {
    final now = DateTime.now();
    final todayStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final lastActiveDate = prefs.getString('last_study_date') ?? '';
    int currentStreak = prefs.getInt('study_streak_days') ?? 1;

    if (lastActiveDate.isEmpty) {
      await prefs.setString('last_study_date', todayStr);
      await prefs.setInt('study_streak_days', 1);
      return 1;
    }

    if (lastActiveDate == todayStr) {
      return currentStreak;
    }

    final lastDate = DateTime.tryParse(lastActiveDate);
    if (lastDate != null) {
      final diff = now.difference(lastDate).inDays;
      if (diff == 1) {
        currentStreak++;
      } else if (diff > 1) {
        currentStreak = 1;
      }
    } else {
      currentStreak = 1;
    }

    await prefs.setString('last_study_date', todayStr);
    await prefs.setInt('study_streak_days', currentStreak);
    return currentStreak;
  }

  /// Logs that a video was watched to update progress table
  static Future<void> recordVideoWatched(int grade, String subject, int unitNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'watched_count_${grade}_${subject.toLowerCase()}';
      final current = prefs.getInt(key) ?? 0;
      await prefs.setInt(key, current + 1);
    } catch (_) {}
  }
}
