import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

/// Aggregates real student progress across multiple learning systems
class StudentProgressService {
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

  /// Loads full progress across all dimensions for a specific grade
  static Future<Map<String, dynamic>> loadFullStudentProgress(int grade) async {
    final prefs = await SharedPreferences.getInstance();

    // 1. Fetch real offline downloaded content
    final allPdfs = await OfflineManager.getAllOfflinePdfs();
    final gradePdfs = allPdfs.where((p) => p.grade == grade).toList();

    final allQuestionPkgs = await OfflineManager.getAllQuestionPackages();
    final gradePkgs = allQuestionPkgs.where((pkg) => pkg.grade == grade).toList();

    final allVideos = await OfflineManager.getOfflineVideos();
    final gradeVideos = allVideos.where((v) => v.grade == grade).toList();

    // 2. Study streak calculation
    final streakDays = await _calculateStreak(prefs);

    // 3. Score collection from SharedPreferences
    final List<String> subjects = (grade >= 11) ? standardSubjectsG11_12 : standardSubjectsG9_10;
    final List<SubjectProgressModel> subjectProgressList = [];

    int totalQuestionsSolved = 0;
    int totalExamAttempts = 0;
    int totalExamScoreSum = 0;

    for (final sub in subjects) {
      final subLower = sub.toLowerCase();

      // Downloaded notes count for this subject
      final subNotes = gradePdfs.where((p) => p.subject.toLowerCase() == subLower).length;

      // Downloaded videos for this subject
      final subVideosDownloaded = gradeVideos.where((v) => v.subject.toLowerCase() == subLower).length;

      // Watched videos counter in prefs
      final watchedCount = prefs.getInt('watched_count_${grade}_$subLower') ?? subVideosDownloaded;

      // Practice questions stats
      int practiceCount = 0;
      int practiceCorrect = 0;
      int examAttempts = 0;
      int examScoreSum = 0;

      for (int unit = 1; unit <= 10; unit++) {
        // Practice / Quiz mode score check across all key formats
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

        // Exam mode score check across all key formats
        final eScore = prefs.getInt('exam_score_${grade}_${subLower}_u$unit') ??
            prefs.getInt('exam_score_${grade}_${sub}_u$unit') ??
            prefs.getInt('exam_score_${grade}_${subLower}_$unit') ??
            prefs.getInt('exam_score_${grade}_${sub}_$unit');
        if (eScore != null && eScore > 0) {
          examAttempts++;
          examScoreSum += eScore;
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

  /// Increments streak when active today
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
