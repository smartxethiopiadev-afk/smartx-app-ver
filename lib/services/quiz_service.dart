import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/question_model.dart';
import 'offline_manager.dart';

enum QuizMode {
  practice,
  exam,
}

class QuizService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  static final Map<String, List<QuestionModel>> _practiceQuestionCache = {};
  static final Map<String, List<QuestionModel>> _examQuestionCache = {};

  static Future<void> preFetchQuestions({
    required int grade,
    required String subject,
    required int unit,
  }) async {
    try {
      fetchPracticeQuestions(grade: grade, subject: subject, unit: unit);
      fetchExamQuestions(grade: grade, subject: subject, unit: unit);
    } catch (_) {}
  }

  static String _normalizeSubject(String rawSubject) {
    final s = rawSubject.toLowerCase().trim();
    if (s.contains('math')) return 'Mathematics';
    if (s.contains('phys')) return 'Physics';
    if (s.contains('chem')) return 'Chemistry';
    if (s.contains('bio')) return 'Biology';
    if (s.contains('civ')) return 'Civics';
    if (s.contains('eng')) return 'English';
    if (s.contains('econ')) return 'Economics';
    if (s.contains('geog') || s.contains('geo')) return 'Geography';
    if (s.contains('hist')) return 'History';
    if (s.contains('agri') || s.contains('agr')) return 'Agriculture';
    if (s.contains('ict') || s.contains('it') || s.contains('info') || s.contains('comp')) {
      return 'ICT';
    }
    return rawSubject;
  }

  static List<String> _getSubjectSearchTerms(String rawSubject) {
    final s = rawSubject.toLowerCase().trim();
    if (s.contains('math')) return ['math', 'mathematics'];
    if (s.contains('phys')) return ['phys', 'physics'];
    if (s.contains('chem')) return ['chem', 'chemistry'];
    if (s.contains('bio')) return ['bio', 'biology'];
    if (s.contains('civ')) return ['civ', 'civics'];
    if (s.contains('eng')) return ['eng', 'english'];
    if (s.contains('econ')) return ['econ', 'economics'];
    if (s.contains('geog') || s.contains('geo')) return ['geo', 'geography'];
    if (s.contains('hist')) return ['hist', 'history'];
    if (s.contains('agri') || s.contains('agr')) return ['agr', 'agriculture'];
    if (s.contains('ict') || s.contains('it') || s.contains('info') || s.contains('comp')) {
      return ['ict', 'it', 'computer'];
    }
    if (s.contains('bus')) return ['bus', 'business'];
    if (s.contains('sci')) return ['sci', 'science'];
    if (s.contains('amh')) return ['amh', 'amharic'];
    return [s];
  }

  static List<QuestionModel> deduplicateAndValidate({
    required List<QuestionModel> questions,
    required int expectedGrade,
    int? expectedUnit,
  }) {
    final seenIds = <String>{};
    final seenTexts = <String>{};
    final List<QuestionModel> filtered = [];

    for (final q in questions) {
      if (q.grade != null && q.grade != expectedGrade) {
        continue;
      }
      if (expectedUnit != null && q.unitNumber != null && q.unitNumber != expectedUnit) {
        continue;
      }

      final String idKey = q.id.trim();
      final String textKey = q.questionText.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

      if (idKey.isNotEmpty && seenIds.contains(idKey)) {
        continue;
      }
      if (textKey.isNotEmpty && seenTexts.contains(textKey)) {
        continue;
      }

      if (idKey.isNotEmpty) seenIds.add(idKey);
      if (textKey.isNotEmpty) seenTexts.add(textKey);
      filtered.add(q);
    }

    return filtered;
  }

  /// Fetches questions for Practice Mode strictly from the unified `questions` table.
  static Future<List<QuestionModel>> fetchPracticeQuestions({
    required int grade,
    required String subject,
    required int unit,
    String? questionType,
  }) async {
    final normSubject = _normalizeSubject(subject);
    final cacheKey = 'g${grade}_${normSubject}_u${unit}_${questionType ?? 'all'}';

    if (_practiceQuestionCache.containsKey(cacheKey) && _practiceQuestionCache[cacheKey]!.isNotEmpty) {
      return _practiceQuestionCache[cacheKey]!;
    }

    final bool hasConn = await OfflineManager.isNetworkAvailable();
    List<QuestionModel> results = [];

    if (hasConn) {
      final stems = _getSubjectSearchTerms(subject);
      final primaryStem = stems.first;

      for (final stem in [primaryStem, if (stems.length > 1) stems.last]) {
        if (results.isNotEmpty) break;
        try {
          final response = await _supabase
              .from('questions')
              .select('*')
              .eq('grade', grade)
              .ilike('subject', '%$stem%')
              .eq('unit_number', unit)
              .eq('exam_category', 'practice')
              .order('question_number', ascending: true)
              .timeout(const Duration(seconds: 6));

          if (response.isNotEmpty) {
            results = (response as List<dynamic>)
                .map((json) => QuestionModel.fromJson(json as Map<String, dynamic>))
                .toList();
            break;
          }
        } catch (_) {}

        if (results.isEmpty) {
          try {
            final response = await _supabase
                .from('questions')
                .select('*')
                .eq('grade', grade)
                .ilike('subject', '%$stem%')
                .eq('unit_number', unit)
                .order('question_number', ascending: true)
                .timeout(const Duration(seconds: 6));

            if (response.isNotEmpty) {
              results = (response as List<dynamic>)
                  .map((json) => QuestionModel.fromJson(json as Map<String, dynamic>))
                  .toList();
              break;
            }
          } catch (_) {}
        }
      }
    }

    if (questionType != null && questionType.isNotEmpty && questionType != 'all') {
      results = results.where((q) {
        if (questionType == 'multiple_choice') return q.isMultipleChoice;
        if (questionType == 'true_false') return q.isTrueFalse;
        if (questionType == 'blank_space') return q.isBlankSpace;
        if (questionType == 'matching') return q.questionType == QuestionType.matching;
        return true;
      }).toList();
    }

    final validated = deduplicateAndValidate(
      questions: results,
      expectedGrade: grade,
      expectedUnit: unit,
    );

    validated.sort((a, b) {
      if (a.orderIndex != b.orderIndex) return a.orderIndex.compareTo(b.orderIndex);
      if (a.questionNumber != b.questionNumber) return a.questionNumber.compareTo(b.questionNumber);
      return a.id.compareTo(b.id);
    });

    if (validated.isNotEmpty) {
      _practiceQuestionCache[cacheKey] = validated;
    }

    return validated;
  }

  /// Fetches questions for Exam Mode strictly from the unified `questions` table.
  static Future<List<QuestionModel>> fetchExamQuestions({
    required int grade,
    required String subject,
    int? unit,
    String? year,
    int limit = 50,
  }) async {
    final normSubject = _normalizeSubject(subject);
    final cacheKey = 'g${grade}_${normSubject}_u${unit ?? 1}_y${year ?? 'all'}';

    if (_examQuestionCache.containsKey(cacheKey) && _examQuestionCache[cacheKey]!.isNotEmpty) {
      return _examQuestionCache[cacheKey]!;
    }

    final bool hasConn = await OfflineManager.isNetworkAvailable();
    List<QuestionModel> results = [];

    if (hasConn) {
      final stems = _getSubjectSearchTerms(subject);
      final primaryStem = stems.first;

      for (final stem in [primaryStem, if (stems.length > 1) stems.last]) {
        if (results.isNotEmpty) break;
        try {
          var query = _supabase
              .from('questions')
              .select('*')
              .eq('grade', grade)
              .ilike('subject', '%$stem%')
              .inFilter('exam_category', ['exam', 'entrance_12']);

          if (unit != null && unit > 0) {
            query = query.eq('unit_number', unit);
          }

          if (year != null && year.isNotEmpty && year != 'all') {
            query = query.eq('year', year);
          }

          final response = await query
              .order('question_number', ascending: true)
              .limit(limit)
              .timeout(const Duration(seconds: 6));

          if (response.isNotEmpty) {
            results = (response as List<dynamic>)
                .map((json) => QuestionModel.fromJson(json as Map<String, dynamic>))
                .toList();
            break;
          }
        } catch (_) {
          try {
            var query = _supabase
                .from('questions')
                .select('*')
                .eq('grade', grade)
                .ilike('subject', '%$stem%');

            if (unit != null && unit > 0) {
              query = query.eq('unit_number', unit);
            }

            if (year != null && year.isNotEmpty && year != 'all') {
              query = query.eq('year', year);
            }

            final response = await query
                .order('question_number', ascending: true)
                .limit(limit)
                .timeout(const Duration(seconds: 6));

            if (response.isNotEmpty) {
              results = (response as List<dynamic>)
                  .map((json) => QuestionModel.fromJson(json as Map<String, dynamic>))
                  .toList();
              break;
            }
          } catch (_) {}
        }
      }
    }

    final validated = deduplicateAndValidate(
      questions: results,
      expectedGrade: grade,
      expectedUnit: unit,
    );

    validated.sort((a, b) {
      if (a.orderIndex != b.orderIndex) return a.orderIndex.compareTo(b.orderIndex);
      if (a.questionNumber != b.questionNumber) return a.questionNumber.compareTo(b.questionNumber);
      return a.id.compareTo(b.id);
    });

    final finalResult = validated.take(limit).toList();
    if (finalResult.isNotEmpty) {
      _examQuestionCache[cacheKey] = finalResult;
    }

    return finalResult;
  }

  static Future<List<QuestionModel>> fetchQuestions({
    required int grade,
    required String subject,
    required int unit,
    QuizMode mode = QuizMode.practice,
    String? questionType,
  }) async {
    if (mode == QuizMode.exam) {
      return fetchExamQuestions(grade: grade, subject: subject, unit: unit);
    } else {
      return fetchPracticeQuestions(
        grade: grade,
        subject: subject,
        unit: unit,
        questionType: questionType,
      );
    }
  }

  static Future<int> getQuizAttemptCount(String unitId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt('quiz_attempt_count_$unitId') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<int> incrementQuizAttemptCount(String unitId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getInt('quiz_attempt_count_$unitId') ?? 0;
      final next = current + 1;
      await prefs.setInt('quiz_attempt_count_$unitId', next);
      return next;
    } catch (_) {
      return 1;
    }
  }
}
