// ignore_for_file: prefer_final_fields, prefer_const_constructors, prefer_const_literals_to_create_immutables, use_build_context_synchronously
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/question_model.dart';
import '../services/quiz_service.dart';
import '../services/offline_manager.dart';
import '../services/screen_security_service.dart';
import '../main.dart';
import '../widgets/quiz_dialogs.dart';
import '../widgets/question_flag_report.dart';
import '../widgets/math_text.dart';
import '../services/analytics_service.dart';

class QuizScreen extends StatefulWidget {
  final int grade;
  final String? subject;
  final int? unit;
  final bool isOffline;
  final String? offlineUnitId;
  final QuizMode mode;
  final String initialQuestionType;

  const QuizScreen({
    super.key,
    required this.grade,
    this.subject,
    this.unit,
    this.isOffline = false,
    this.offlineUnitId,
    this.mode = QuizMode.practice,
    this.initialQuestionType = 'all',
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<QuestionModel> _questions = [];
  late String _selectedTypeFilter;
  int _attemptCount = 0;
  bool _isRandomized = false;

  int _currentIndex = 0;
  final Map<int, int> _selectedAnswers =
      {}; // For MCQ and True/False (option index)
  final Map<int, String> _blankInputAnswers =
      {}; // For Blank Space (typed string)
  final Map<int, Map<int, String>> _matchingAnswers =
      {}; // For Matching (question index -> pair index -> chosen right item)
  final Map<int, TextEditingController> _blankControllers = {};
  final Set<int> _revealedHints = {};
  final Set<int> _submittedQuestions =
      {}; // Only for practice mode (already checked)
  bool _showAnswersAndExplanations =
      false; // Set to true after exam is finished/submitted

  
String _getUnitId() {
    if (widget.offlineUnitId != null && widget.offlineUnitId!.isNotEmpty) {
      return OfflineManager.cleanKey(widget.offlineUnitId!);
    }
    return OfflineManager.buildQuestionPackageId(
      grade: widget.grade,
      subject: widget.subject ?? 'Physics',
      unit: widget.unit ?? 1,
    );
}
  
  // Timer fields
  Timer? _quizTimer;
  int _timeLeftSeconds = 0;

  final ScrollController _scrollController = ScrollController();
  List<GlobalKey> _questionKeys = [];



@override
  void initState() {
    super.initState();
    ScreenSecurityService.enable();
    _selectedTypeFilter = widget.initialQuestionType;
    logScreen('QuizScreen');
    _checkAndRestoreProgress();
  }

  @override
  void dispose() {
    ScreenSecurityService.disable();
    _quizTimer?.cancel();
    _scrollController.dispose();
    for (final controller in _blankControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _getBlankController(int index) {
    if (!_blankControllers.containsKey(index)) {
      final initialText = _blankInputAnswers[index] ?? '';
      final controller = TextEditingController(text: initialText);
      controller.addListener(() {
        _blankInputAnswers[index] = controller.text;
      });
      _blankControllers[index] = controller;
    }
    return _blankControllers[index]!;
  }

  Color _getSubjectThemeColor() {
    final sub = (widget.subject ?? '').toLowerCase();
    if (sub.contains('phys')) return const Color(0xFFF59E0B); // Amber
    if (sub.contains('chem')) return const Color(0xFF10B981); // Emerald
    if (sub.contains('bio')) return const Color(0xFFEC4899); // Pink
    if (sub.contains('math')) return const Color(0xFF3B82F6); // Blue
    return const Color(0xFF6366F1); // Indigo default
  }

  Future<void> _loadQuestions() async {
    for (final controller in _blankControllers.values) {
      controller.dispose();
    }
    _blankControllers.clear();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _selectedAnswers.clear();
      _blankInputAnswers.clear();
      _matchingAnswers.clear();
      _revealedHints.clear();
      _submittedQuestions.clear();
      _showAnswersAndExplanations = false;
      _currentIndex = 0;
    });

    try {
      final List<QuestionModel> fetched;
      final String unitId = _getUnitId();
      final String modeStr = widget.mode == QuizMode.exam ? 'exam' : 'practice';

      // 1. Check if questions for this specific mode and type are downloaded offline
      final offlineModeQuestions =
          await OfflineManager.getOfflineQuestionsByMode(
        unitId: unitId,
        mode: modeStr,
        questionType:
            widget.mode == QuizMode.practice ? _selectedTypeFilter : null,
      );

      // Saved copy of this unit (used when the server cannot be reached).
      var saved = offlineModeQuestions;
      if (saved.isEmpty && widget.mode == QuizMode.practice) {
        saved = await OfflineManager.getOfflineQuestionsByMode(
          unitId: unitId,
          mode: 'practice',
          questionType: 'all',
        );
      }

      // Online: always request a fresh copy from the database.
      List<QuestionModel> fresh = [];
      if (await OfflineManager.isNetworkAvailable()) {
        try {
          final request = widget.mode == QuizMode.exam
              ? QuizService.fetchExamQuestions(
                  grade: widget.grade,
                  subject: widget.subject ?? 'unknown',
                  unit: widget.unit ?? 1,
                )
              : QuizService.fetchPracticeQuestions(
                  grade: widget.grade,
                  subject: widget.subject ?? 'unknown',
                  unit: widget.unit ?? 1,
                  questionType: 'all',
                );
          fresh = saved.isEmpty
              ? await request
              : await request.timeout(const Duration(seconds: 20));
        } catch (e) {
          debugPrint('[QuizScreen] Fresh question request failed: $e');
        }
      }

      // Keep an already downloaded unit up to date.
      if (fresh.isNotEmpty && saved.isNotEmpty) {
        final package = await OfflineManager.getQuestionPackage(unitId);
        await OfflineManager.saveOfflineQuestionsByMode(
          unitId: unitId,
          mode: modeStr,
          questionType: 'all',
          questions: fresh,
          grade: widget.grade,
          unit: widget.unit,
          title: package?.title,
          subject: package?.subject ?? widget.subject,
        );
      }
      fetched = fresh.isNotEmpty ? fresh : saved;
      if (!mounted) return;

      // Local type filtering if needed for Practice Mode
      List<QuestionModel> typeFiltered = fetched;
      if (_selectedTypeFilter != 'all' && widget.mode == QuizMode.practice) {
        
        
          final matches = fetched.where((q) {
        if (_selectedTypeFilter == 'multiple_choice') {
          return q.isMultipleChoice;
        }
        if (_selectedTypeFilter == 'true_false') return q.isTrueFalse;
        if (_selectedTypeFilter == 'blank_space') return q.isBlankSpace;
        if (_selectedTypeFilter == 'matching') {
          return q.questionType == QuestionType.matching;
        }
        return true;
          
          
        }).toList();

        if (matches.isNotEmpty) {
          typeFiltered = matches;
        } else if (fetched.isNotEmpty) {
          // Auto-adjust filter so practice mode NEVER refuses to open!
          typeFiltered = fetched;
          _selectedTypeFilter = 'all';
        }
      }

      if (typeFiltered.isEmpty) {
        final isAm = AppStateProvider.of(context).languageCode == 'am';
        setState(() {
          _questions = [];
          _isLoading = false;
          _errorMessage = widget.mode == QuizMode.exam
              ? (isAm
                  ? 'የዚህ ምዕራፍ የፈተና ጥያቄዎች (Exam Questions) በዳታቤዙ ውስጥ ገና አልተገኙም / Exam questions are not yet available for this unit.'
                  : 'Exam questions are not yet available for this unit in the database.')
              : (isAm
                  ? 'ለዚህ የተመረጠ የጥያቄ ዓይነት ምንም ጥያቄዎች አልተገኙም / No questions found for this selected question type.'
                  : 'No questions found for this selected question type.');
        });
        return;
      }

      // Strict Deduplication to eliminate repeated or duplicated questions
      final seenKeys = <String>{};
      final List<QuestionModel> uniqueQuestions = [];
      for (final q in typeFiltered) {
        if (!seenKeys.contains(q.uniqueKey)) {
          seenKeys.add(q.uniqueKey);
          uniqueQuestions.add(q);
        }
      }

      final int attemptCount = await QuizService.getQuizAttemptCount(unitId);
      final bool shouldRandomize =
          (attemptCount >= 3) && (widget.mode == QuizMode.exam);

      List<QuestionModel> processedQuestions =
          List<QuestionModel>.from(uniqueQuestions);

      if (shouldRandomize) {
        // After 3 attempts and in Exam Mode: Randomize question sequence and shuffle choices
        final random = Random();
        processedQuestions.shuffle(random);
        processedQuestions = processedQuestions
            .map((q) => q.copyWithShuffledOptions(random))
            .toList();
      } else {
        // Initial 3 attempts (or Practice Mode): Strictly sequential ordering by orderIndex, questionNumber, id
        processedQuestions.sort((a, b) {
          if (a.orderIndex != b.orderIndex) {
            return a.orderIndex.compareTo(b.orderIndex);
          }
          if (a.questionNumber != b.questionNumber) {
            return a.questionNumber.compareTo(b.questionNumber);
          }
          return a.id.compareTo(b.id);
        });
      }

      // Always present question types in a fixed teaching order:
      // True/False -> Multiple Choice -> Fill in the blank -> Matching.
      // (Original order, or the shuffle, is kept INSIDE each type group.)
      processedQuestions = _groupByQuestionType(processedQuestions);

      if (mounted) {
        setState(() {
          _attemptCount = attemptCount;
          _isRandomized = shouldRandomize;
          _questions = processedQuestions;
          _questionKeys =
              List.generate(processedQuestions.length, (_) => GlobalKey());
          _isLoading = false;
        });

        // Initialize blank controllers
        for (int i = 0; i < processedQuestions.length; i++) {
          if (processedQuestions[i].isBlankSpace) {
            _getBlankController(i);
          }
        }

        // Start countdown timer for Exam Mode
        if (widget.mode == QuizMode.exam) {
          _timeLeftSeconds =
              _questions.length * 90; // 90 seconds per question in exam mode
          _startTimer();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
      debugPrint("Error loading questions: $e");
    }
  }

  /// Stable grouping: True/False first, then Multiple Choice, Blank, Matching.
  List<QuestionModel> _groupByQuestionType(List<QuestionModel> input) {
    const order = <QuestionType>[
      QuestionType.trueFalse,
      QuestionType.multipleChoice,
      QuestionType.blankSpace,
      QuestionType.matching,
    ];
    final List<QuestionModel> out = [];
    for (final t in order) {
      out.addAll(input.where((q) => q.questionType == t));
    }
    // Safety net: never lose a question of an unexpected type.
    for (final q in input) {
      if (!out.contains(q)) out.add(q);
    }
    return out;
  }

  void _startTimer() {
    _quizTimer?.cancel();
    _quizTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_timeLeftSeconds > 0) {
        setState(() {
          _timeLeftSeconds--;
        });
      } else {
        timer.cancel();
        _onTimeExpired();
      }
    });
  }

  Future<void> _downloadCurrentModeQuestions() async {
    if (_questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'ጥያቄዎች ገና አልተጫኑም (Questions still loading)',
            style: GoogleFonts.notoSansEthiopic(),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final unitId = _getUnitId();
    final modeStr = widget.mode == QuizMode.exam ? 'exam' : 'practice';
    final type = widget.mode == QuizMode.practice ? _selectedTypeFilter : null;

    await OfflineManager.saveOfflineQuestionsByMode(
      unitId: unitId,
      mode: modeStr,
      questionType: type,
      questions: _questions,
      grade: widget.grade,
      unit: widget.unit,
    );

    if (mounted) {
      final isAm = AppStateProvider.of(context).languageCode == 'am';
      final typeLabel = widget.mode == QuizMode.exam
          ? (isAm ? "የፈተና ጥያቄዎች (Exam Mode)" : "Exam Questions")
          : (isAm
              ? "የልምምድ ጥያቄዎች (${_selectedTypeFilter.toUpperCase()})"
              : "Practice Questions (${_selectedTypeFilter.toUpperCase()})");

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$typeLabel ከመስመር ውጭ ተቀምጠዋል! (Downloaded for Offline)',
            style: GoogleFonts.notoSansEthiopic(),
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _onTimeExpired() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Time has expired! Submitting your exam..."),
        backgroundColor: Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
      ),
    );
    _showResults();
  }
 String _formatTime(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
  
  
  void _onOptionSelected(int optionIndex) {
    if (_questions.isEmpty ||
        _currentIndex >= _questions.length ||
        _currentIndex < 0) {
      return;
    }
    if (_showAnswersAndExplanations) return;
    if (widget.mode == QuizMode.practice &&
        _submittedQuestions.contains(_currentIndex)) {
      return;
    }

    setState(() {
      _selectedAnswers[_currentIndex] = optionIndex;
    });

    _saveProgress();

    if (widget.mode == QuizMode.exam) {
      _scrollToShiftExamQuestionUp();
    }
  }

  void _submitPracticeAnswer() {
    if (_questions.isEmpty || _currentIndex >= _questions.length) return;
    final q = _questions[_currentIndex];

    if (q.isBlankSpace) {
      final text = _blankInputAnswers[_currentIndex]?.trim() ?? '';
      if (text.isEmpty) return;
    } else if (q.questionType == QuestionType.matching) {
      final userPairs = _matchingAnswers[_currentIndex];
      if (userPairs == null || userPairs.length < q.matchingPairs.length) {
        return;
      }
    } else {
      final selectedIdx = _selectedAnswers[_currentIndex];
      if (selectedIdx == null) return;
    }

    setState(() {
      _submittedQuestions.add(_currentIndex);
    });

    _saveProgress();
    _scrollToExplanation();
  } 




  bool _hasUserAnswered(int index) {
    if (index >= _questions.length || index < 0) return false;
    final q = _questions[index];
    if (q.isBlankSpace) {
      return (_blankInputAnswers[index]?.trim().isNotEmpty ?? false);
    }
    if (q.questionType == QuestionType.matching) {
      final userPairs = _matchingAnswers[index];
      if (userPairs == null || userPairs.isEmpty) return false;
      return userPairs.length >= q.matchingPairs.length;
    }
    return _selectedAnswers.containsKey(index);
  }

  void _jumpToQuestion(int targetIndex) {
    if (targetIndex >= 0 && targetIndex < _questions.length) {
      setState(() {
        _currentIndex = targetIndex;
      });
      _saveProgress();
      _scrollToActiveQuestion();
    }
  }

  void _scrollToActiveQuestion() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_currentIndex == 0 && _scrollController.hasClients) {
        _scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
        return;
      }
      if (_currentIndex < _questionKeys.length &&
          _questionKeys[_currentIndex].currentContext != null) {
        Scrollable.ensureVisible(
          _questionKeys[_currentIndex].currentContext!,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOutCubic,
          alignment: 0.08,
        );
      } else if (_scrollController.hasClients && _questions.isNotEmpty) {
        final targetOffset = (_currentIndex / _questions.length) *
            _scrollController.position.maxScrollExtent;
        _scrollController.animateTo(
          targetOffset.clamp(0.0, _scrollController.position.maxScrollExtent),
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _scrollToExplanation() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_currentIndex < _questionKeys.length &&
          _questionKeys[_currentIndex].currentContext != null) {
        Scrollable.ensureVisible(
          _questionKeys[_currentIndex].currentContext!,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOutCubic,
          alignment: 0.5,
        );
      }
    });
  }

  void _scrollToShiftExamQuestionUp() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_currentIndex < _questionKeys.length &&
          _questionKeys[_currentIndex].currentContext != null) {
        Scrollable.ensureVisible(
          _questionKeys[_currentIndex].currentContext!,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          alignment: 0.25,
        );
      }
    });
  }

  void _advanceToNext() {
    if (_currentIndex < _questions.length - 1) {
      final int nextIndex = _currentIndex + 1;
      if (nextIndex == 20) {
        _showBreakDialog();
        return;
      }
      setState(() {
        _currentIndex = nextIndex;
      });
      _saveProgress();
      _scrollToActiveQuestion();
    } else {
      _showResults();
    }
  }

  void _advanceToPrevious() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
      });
      _saveProgress();
      _scrollToActiveQuestion();
    }
  }

  bool _shouldShowExplanation(int index) {
    if (_showAnswersAndExplanations) return true;
    if (widget.mode == QuizMode.practice) {
      return _submittedQuestions.contains(index);
    }
    return false;
  }

  void _showExitConfirmationDialog() {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final isExam = widget.mode == QuizMode.exam;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isLight ? Colors.white : const Color(0xFF0F172A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isExam ? "Exit Exam?" : "Exit Quiz?",
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Text(
          isExam
              ? "Are you sure you want to quit this exam? Your progress will be lost and your score won't be saved."
              : "Are you sure you want to quit this practice session? Your progress will be lost.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text("Cancel",
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
            },
            child: const Text("Exit",
                style: TextStyle(
                    color: Color(0xFFEF4444), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _clearProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('quiz_session_progress_${_getUnitId()}');
    } catch (e) {
      debugPrint("QuizScreen: Failed to clear progress: $e");
    }
  }

  Future<void> _saveProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'quiz_session_progress_${_getUnitId()}';

      final Map<String, dynamic> data = {
        'questions': _questions.map((q) => q.toJson()).toList(),
        'currentIndex': _currentIndex,
        'selectedAnswers':
            _selectedAnswers.map((k, v) => MapEntry(k.toString(), v)),
        'blankInputAnswers':
            _blankInputAnswers.map((k, v) => MapEntry(k.toString(), v)),
        'matchingAnswers': _matchingAnswers.map(
          (k, v) => MapEntry(
              k.toString(), v.map((k2, v2) => MapEntry(k2.toString(), v2))),
        ),
        'submittedQuestions':
            _submittedQuestions.map((e) => e.toString()).toList(),
        'revealedHints': _revealedHints.map((e) => e.toString()).toList(),
        'timeLeftSeconds': _timeLeftSeconds,
        'mode': widget.mode.toString(),
      };

      await prefs.setString(key, jsonEncode(data));
    } catch (e) {
      debugPrint("QuizScreen: Failed to save progress: $e");
    }
  }

  Future<void> _checkAndRestoreProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'quiz_session_progress_${_getUnitId()}';
      if (!prefs.containsKey(key)) {
        await _loadQuestions();
        return;
      }

      final String? dataStr = prefs.getString(key);
      if (dataStr == null) {
        await _loadQuestions();
        return;
      }

      final Map<String, dynamic> data =
          jsonDecode(dataStr) as Map<String, dynamic>;

      if (!mounted) return;

      final bool isLight = Theme.of(context).brightness == Brightness.light;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
            title: Row(
              children: [
                const Icon(Icons.restore_rounded,
                    color: Color(0xFFFF6D00), size: 28),
                const SizedBox(width: 10),
                const Text(
                  "Resume Quiz?",
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
                ),
              ],
            ),
            content: const Text(
              "We found a saved quiz session for this unit. Would you like to resume where you left off or start a new session?",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await _clearProgress();
                  await _loadQuestions();
                },
                child: Text(
                  "Start New Session",
                  style: TextStyle(
                      color: isLight ? Colors.black54 : Colors.white70,
                      fontWeight: FontWeight.bold),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _restoreSessionFromData(data);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6D00),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text(
                  "Resume",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        },
      );
    } catch (e) {
      debugPrint("QuizScreen: Error checking progress: $e");
      await _loadQuestions();
    }
  }

  void _restoreSessionFromData(Map<String, dynamic> data) {
    try {
      final List<dynamic> questionsJson = data['questions'] as List<dynamic>;
      final List<QuestionModel> restoredQuestions = questionsJson
          .map((item) => QuestionModel.fromJson(item as Map<String, dynamic>))
          .toList();

      final int savedIndex = data['currentIndex'] as int? ?? 0;
      final int savedTime =
          data['timeLeftSeconds'] as int? ?? (restoredQuestions.length * 90);

      final Map<String, dynamic> answersJson =
          data['selectedAnswers'] as Map<String, dynamic>? ?? {};
      final Map<int, int> restoredAnswers = {};
      answersJson.forEach((k, v) {
        final intIndex = int.tryParse(k);
        if (intIndex != null) {
          restoredAnswers[intIndex] = v as int;
        }
      });

      final Map<String, dynamic> blankJson =
          data['blankInputAnswers'] as Map<String, dynamic>? ?? {};
      final Map<int, String> restoredBlankAnswers = {};
      blankJson.forEach((k, v) {
        final intIndex = int.tryParse(k);
        if (intIndex != null) {
          restoredBlankAnswers[intIndex] = v.toString();
        }
      });

      final Map<String, dynamic> matchingJson =
          data['matchingAnswers'] as Map<String, dynamic>? ?? {};
      final Map<int, Map<int, String>> restoredMatching = {};
      matchingJson.forEach((qKey, mapVal) {
        final qIdx = int.tryParse(qKey);
        if (qIdx != null && mapVal is Map) {
          final Map<int, String> pairMap = {};
          mapVal.forEach((pKey, pVal) {
            final pIdx = int.tryParse(pKey.toString());
            if (pIdx != null) {
              pairMap[pIdx] = pVal.toString();
            }
          });
          restoredMatching[qIdx] = pairMap;
        }
      });

      setState(() {
        _questions = restoredQuestions;
        _currentIndex = savedIndex;
        _timeLeftSeconds = savedTime;
        _selectedAnswers.clear();
        _selectedAnswers.addAll(restoredAnswers);
        _blankInputAnswers.clear();
        _blankInputAnswers.addAll(restoredBlankAnswers);
        _matchingAnswers.clear();
        _matchingAnswers.addAll(restoredMatching);
        _questionKeys =
            List.generate(restoredQuestions.length, (_) => GlobalKey());
        _isLoading = false;

        _submittedQuestions.clear();
        if (data.containsKey('submittedQuestions') &&
            data['submittedQuestions'] is List) {
          final List<dynamic> subList =
              data['submittedQuestions'] as List<dynamic>;
          for (final item in subList) {
            final parsedIdx = int.tryParse(item.toString());
            if (parsedIdx != null) {
              _submittedQuestions.add(parsedIdx);
            }
          }
        } else if (widget.mode == QuizMode.practice) {
          _submittedQuestions.addAll(restoredAnswers.keys);
          _submittedQuestions.addAll(restoredBlankAnswers.keys);
        }

        _revealedHints.clear();
        if (data.containsKey('revealedHints') &&
            data['revealedHints'] is List) {
          final List<dynamic> hintList = data['revealedHints'] as List<dynamic>;
          for (final item in hintList) {
            final parsedIdx = int.tryParse(item.toString());
            if (parsedIdx != null) {
              _revealedHints.add(parsedIdx);
            }
          }
        }
      });

      // Synchronize controllers
      for (int i = 0; i < restoredQuestions.length; i++) {
        if (restoredQuestions[i].isBlankSpace) {
          final controller = _getBlankController(i);
          if (restoredBlankAnswers.containsKey(i)) {
            controller.text = restoredBlankAnswers[i]!;
          }
        }
      }

      if (widget.mode == QuizMode.exam) {
        _startTimer();
      }
    } catch (e) {
      debugPrint(
          "QuizScreen: Failed to restore session data: $e. Loading fresh instead.");
      _loadQuestions();
    }
  }

  bool _hasShownBreakDialog = false;

  void _showBreakDialog() {
    if (_hasShownBreakDialog) {
      setState(() {
        _currentIndex = 20;
      });
      _saveProgress();
      _scrollToActiveQuestion();
      return;
    }
    _hasShownBreakDialog = true;
    _quizTimer?.cancel();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        final bool isLight = Theme.of(context).brightness == Brightness.light;
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
          title: Row(
            children: [
              const Icon(Icons.coffee_rounded,
                  color: Color(0xFFFF6D00), size: 28),
              const SizedBox(width: 10),
              Text(
                "Take a Quick Rest!",
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                  color: isLight ? const Color(0xFF0F172A) : Colors.white,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "You have completed 20 questions! Outstanding effort. Take a deep breath and rest your eyes before continuing.",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  height: 1.4,
                  color: isLight
                      ? const Color(0xFF475569)
                      : const Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Your progress has been automatically saved.",
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: isLight ? Colors.grey[600] : Colors.grey[400],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await _saveProgress();
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                }
                if (mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text(
                "Rest/Pause",
                style: TextStyle(
                    color: Colors.redAccent, fontWeight: FontWeight.bold),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                if (widget.mode == QuizMode.exam) {
                  _startTimer();
                }
                setState(() {
                  _currentIndex = 20;
                });
                _saveProgress();
                _scrollToActiveQuestion();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6D00),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text(
                "Continue",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  bool _resolveTrueFalseCorrectBool(QuestionModel q) {
    if (q.correctBoolean != null) return q.correctBoolean!;
    for (final opt in q.options) {
      if (opt.isCorrect) {
        final t = opt.text.trim().toLowerCase();
        if (t.contains('false') || t.contains('ሐሰት')) return false;
        if (t.contains('true') || t.contains('እውነት')) return true;
      }
    }
    if (q.options.isNotEmpty) return q.options[0].isCorrect;
    return true;
  }

  bool _isQuestionCorrect(int index) {
    if (index < 0 || index >= _questions.length) return false;
    final q = _questions[index];
    if (q.isBlankSpace) {
      return q.checkBlankAnswer(_blankInputAnswers[index] ?? '');
    } else if (q.questionType == QuestionType.matching) {
      final userPairs = _matchingAnswers[index] ?? {};
      if (q.matchingPairs.isEmpty) return false;
      for (int pIdx = 0; pIdx < q.matchingPairs.length; pIdx++) {
        final userVal = userPairs[pIdx]?.trim().toLowerCase() ?? '';
        final expectedVal = q.matchingPairs[pIdx].right.trim().toLowerCase();
        if (userVal.isEmpty || userVal != expectedVal) {
          return false;
        }
      }
      return true;
    } else if (q.questionType == QuestionType.trueFalse) {
      if (!_selectedAnswers.containsKey(index)) return false;
      final selectedIdx = _selectedAnswers[index]!;
      final bool correctBool = _resolveTrueFalseCorrectBool(q);
      return (selectedIdx == 0 && correctBool) ||
          (selectedIdx == 1 && !correctBool);
    } else {
      if (!_selectedAnswers.containsKey(index)) return false;
      final selectedIdx = _selectedAnswers[index]!;
      if (selectedIdx >= 0 && selectedIdx < q.options.length) {
        return q.options[selectedIdx].isCorrect;
      }
      return false;
    }
  }

  int _computeTotalScore() {
    int score = 0;
    for (int i = 0; i < _questions.length; i++) {
      if (_isQuestionCorrect(i)) score++;
    }
    return score;
  }

  String _getUserAnswerSummary(int index, bool isAm) {
    final q = _questions[index];
    if (!_hasUserAnswered(index)) {
      return isAm ? 'አልተመለሰም (Not answered)' : 'Not answered';
    }
    if (q.questionType == QuestionType.trueFalse) {
      final sel = _selectedAnswers[index];
      if (sel == 0) return isAm ? 'እውነት (True)' : 'True';
      if (sel == 1) return isAm ? 'ሐሰት (False)' : 'False';
      return isAm ? 'አልተመለሰም' : 'Not answered';
    } else if (q.questionType == QuestionType.multipleChoice) {
      final sel = _selectedAnswers[index];
      if (sel != null && sel >= 0 && sel < q.options.length) {
        final opt = q.options[sel];
        final letter = opt.key ?? String.fromCharCode(65 + sel);
        return '[ $letter ] ${opt.text}';
      }
      return isAm ? 'አልተመለሰም' : 'Not answered';
    } else if (q.questionType == QuestionType.blankSpace) {
      return (_blankInputAnswers[index] ?? '').trim();
    } else {
      final userPairs = _matchingAnswers[index] ?? {};
      int matched = 0;
      for (int pIdx = 0; pIdx < q.matchingPairs.length; pIdx++) {
        final userVal = userPairs[pIdx]?.trim().toLowerCase() ?? '';
        final expectedVal = q.matchingPairs[pIdx].right.trim().toLowerCase();
        if (userVal.isNotEmpty && userVal == expectedVal) matched++;
      }
      return isAm
          ? '$matched / ${q.matchingPairs.length} ትክክል ተዛምዷል'
          : '$matched / ${q.matchingPairs.length} pairs matched';
    }
  }

  String _getCorrectAnswerSummary(QuestionModel q, bool isAm) {
    if (q.questionType == QuestionType.trueFalse) {
      final bool isTrue = _resolveTrueFalseCorrectBool(q);
      return isTrue
          ? (isAm ? 'እውነት (True)' : 'True')
          : (isAm ? 'ሐሰት (False)' : 'False');
    } else if (q.questionType == QuestionType.multipleChoice) {
      for (int i = 0; i < q.options.length; i++) {
        if (q.options[i].isCorrect) {
          final opt = q.options[i];
          final letter = opt.key ?? String.fromCharCode(65 + i);
          return '[ $letter ] ${opt.text}';
        }
      }
      return isAm ? 'ከላይ ይመልከቱ' : 'See highlighted option';
    } else if (q.questionType == QuestionType.blankSpace) {
      if (q.acceptedAnswers.isNotEmpty) {
        return q.acceptedAnswers.join(' / ');
      }
      return q.blankAnswer ?? '';
    } else {
      return q.matchingPairs.map((p) => '${p.left} -> ${p.right}').join(' • ');
    }
  }

  
  Future<void> _showResults() async {
    _quizTimer?.cancel();
    if (_questions.isEmpty) return;

    await QuizService.incrementQuizAttemptCount(_getUnitId());

    final bool isAm = AppStateProvider.of(context).languageCode == 'am';
    final int score = _computeTotalScore();
    final int percent = (score / _questions.length * 100).round();

    // Capture full per-question answers + metadata before clearing in-progress draft
    final List<Map<String, dynamic>> answerRecords = [];
    for (int i = 0; i < _questions.length; i++) {
      final q = _questions[i];
      answerRecords.add({
        'question_id': q.id,
        'question_number': q.questionNumber,
        'question_type': q.questionType.name,
        'user_answer': _getUserAnswerSummary(i, isAm),
        'correct_answer': _getCorrectAnswerSummary(q, isAm),
        'is_correct': _isQuestionCorrect(i),
      });
    }

    await _clearProgress();

    if (!mounted) return;

    logEvent(
      name: 'quiz_completed',
      parameters: {
        'subject': widget.subject ?? 'General',
        'score': score,
        'total_questions': _questions.length,
        'percent': percent,
        'grade': widget.grade,
        'unit': widget.unit ?? 1,
        'mode': widget.mode == QuizMode.exam ? 'exam' : 'practice',
      },
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      final String subKey = widget.subject ?? '';
      final int unitNum = widget.unit ?? 1;
      if (widget.mode == QuizMode.exam) {
        final String examKey = 'exam_score_${widget.grade}_${subKey}_u$unitNum';
        final int prevExam = prefs.getInt(examKey) ?? 0;
        if (percent > prevExam) {
          await prefs.setInt(examKey, percent);
        }
      } else {
        final String scoreKey =
            'best_score_${widget.grade}_${subKey}_u$unitNum';
        final int existingBest = prefs.getInt(scoreKey) ?? 0;
        if (percent > existingBest) {
          await prefs.setInt(scoreKey, percent);
        }
      }
    } catch (_) {}

    // Queue or immediately sync detailed answers + score to Supabase
    unawaited(
      OfflineManager.enqueueOrSyncQuizResult({
        'grade': widget.grade,
        'subject': widget.subject ?? 'General',
        'unit': widget.unit ?? 1,
        'mode': widget.mode == QuizMode.exam ? 'exam' : 'practice',
        'score': score,
        'total_questions': _questions.length,
        'percent': percent,
        'completed_at': DateTime.now().toUtc().toIso8601String(),
        'answers': answerRecords,
      }),
    );

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String langCode = AppStateProvider.of(context).languageCode;

    QuizResultDialog.show(
      context,
      score: score,
      totalQuestions: _questions.length,
      isExam: widget.mode == QuizMode.exam,
      grade: widget.grade,
      unit: widget.unit,
      subject: widget.subject,
      languageCode: langCode,
      isDark: isDark,
      onReview: () {
        setState(() {
          _showAnswersAndExplanations = true;
          _currentIndex = 0;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              0.0,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
            );
          }
        });
      },
      onDone: () {
        Navigator.of(context).pop();
      },
    );
  }



  @override
  Widget build(BuildContext context) {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final backgroundColor =
        isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final titleTextColor = isLight ? const Color(0xFF0F172A) : Colors.white;

    return PopScope(
      canPop: _showAnswersAndExplanations ||
          widget.mode == QuizMode.practice ||
          _questions.isEmpty,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _showExitConfirmationDialog();
      },
      child: Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            tooltip: "Exit",
            onPressed: () {
              if (_showAnswersAndExplanations ||
                  widget.mode == QuizMode.practice ||
                  _questions.isEmpty) {
                Navigator.of(context).pop();
              } else {
                _showExitConfirmationDialog();
              }
            },
          ),
          title: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.subject != null
                    ? "${widget.subject!.toUpperCase()} QUIZ"
                    : "QUIZ",
                style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    letterSpacing: 0.5),
              ),
              const SizedBox(height: 3),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 2.5),
                decoration: BoxDecoration(
                  color: _showAnswersAndExplanations
                      ? const Color(0xFF10B981).withValues(alpha: 0.12)
                      : (widget.mode == QuizMode.exam
                          ? const Color(0xFFEF4444).withValues(alpha: 0.12)
                          : const Color(0xFF3B82F6).withValues(alpha: 0.12)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _showAnswersAndExplanations
                      ? "REVIEW MODE"
                      : (widget.mode == QuizMode.exam
                          ? (_isRandomized
                              ? "EXAM MODE • RANDOMIZED"
                              : "EXAM MODE • ATTEMPT ${_attemptCount + 1}/3 (IN ORDER)")
                          : "PRACTICE MODE (IN ORDER)"),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: _showAnswersAndExplanations
                        ? const Color(0xFF10B981)
                        : (widget.mode == QuizMode.exam
                            ? const Color(0xFFEF4444)
                            : const Color(0xFF3B82F6)),
                  ),
                ),
              ),
            ],
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: titleTextColor,
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(
                Icons.download_for_offline_rounded,
                color: Color(0xFF2563EB),
                size: 22,
              ),
              tooltip: "Download Current Mode Questions Offline",
              onPressed: _downloadCurrentModeQuestions,
            ),
            IconButton(
              icon: Icon(
                isLight ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                color:
                    isLight ? const Color(0xFF0F172A) : const Color(0xFFFBBF24),
                size: 22,
              ),
              tooltip: isLight ? "Dark Mode" : "Light Mode",
              onPressed: () {
                try {
                  AppStateProvider.of(context).onToggleTheme();
                } catch (_) {}
              },
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(top: false, child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child: CircularProgressIndicator(
                strokeWidth: 3.5,
                valueColor:
                    AlwaysStoppedAnimation<Color>(_getSubjectThemeColor()),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              AppStateProvider.of(context).languageCode == 'am'
                  ? "ጥያቄዎችን በመጫን ላይ..."
                  : "Loading quiz questions...",
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null || _questions.isEmpty) {
      final bool isLight = Theme.of(context).brightness == Brightness.light;
      final bool isAm = AppStateProvider.of(context).languageCode == 'am';
      final String unitLabel =
          'Grade ${widget.grade} • Unit ${widget.unit ?? 1}';

      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 480),
            padding: const EdgeInsets.all(28.0),
            decoration: BoxDecoration(
              color: isLight ? Colors.white : const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color:
                    isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.2),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _getSubjectThemeColor().withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.hourglass_top_rounded,
                      size: 48, color: _getSubjectThemeColor()),
                ),
                const SizedBox(height: 18),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getSubjectThemeColor().withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    unitLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _getSubjectThemeColor(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isAm ? "በቅርቡ ይጫናል (Coming Soon)" : "Coming Soon",
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 20),
                ),
                const SizedBox(height: 10),
                Text(
                  _errorMessage ??
                      (isAm
                          ? "ለዚህ የትምህርት ክፍል የተዘጋጁ ጥያቄዎች በቅርቡ በዳታቤዝ ውስጥ ይጫናሉ። እባክዎ ትንሽ ቆይተው እንደገና ይሞክሩ።"
                          : "Curriculum questions for this unit are being prepared and will be available soon. Please check back later."),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: isLight
                        ? const Color(0xFF64748B)
                        : const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: Text(isAm ? "ተመለስ" : "Go Back"),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: _loadQuestions,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(isAm ? "እንደገና ሞክር" : "Retry"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _getSubjectThemeColor(),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final bool isAmHeader = AppStateProvider.of(context).languageCode == 'am';
    final int reviewScore =
        _showAnswersAndExplanations ? _computeTotalScore() : 0;
    final int reviewPercent =
        (_showAnswersAndExplanations && _questions.isNotEmpty)
            ? (reviewScore / _questions.length * 100).round()
            : 0;

    return Column(
      children: [
        if (_showAnswersAndExplanations)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: const Color(0xFF10B981).withValues(alpha: 0.12),
            child: Row(
              children: [
                const Icon(Icons.fact_check_rounded,
                    color: Color(0xFF10B981), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isAmHeader
                        ? "የመልሶች ግምገማ • ውጤት: $reviewScore/${_questions.length} ($reviewPercent%)"
                        : "Review Mode • Score: $reviewScore/${_questions.length} ($reviewPercent%)",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF10B981),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    minimumSize: Size.zero,
                  ),
                  child: Text(
                    isAmHeader ? "ውጣ (Exit)" : "Exit",
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, color: Color(0xFF10B981)),
                  ),
                ),
              ],
            ),
          ),
        _buildQuestionNumberStrip(),
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding:
                const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            itemCount:
                _questions.length + 1 + (_showAnswersAndExplanations ? 1 : 0),
            itemBuilder: (context, rawIndex) {
              if (_showAnswersAndExplanations) {
                if (rawIndex == 0) {
                  return _buildReviewSummaryCard(
                      reviewScore, reviewPercent, isAmHeader);
                }
                final index = rawIndex - 1;
                if (index == _questions.length) {
                  return _buildFinishedSection();
                }
                return _buildQuestionItem(index);
              }
              if (rawIndex == _questions.length) {
                return _buildFinishedSection();
              }
              return _buildQuestionItem(rawIndex);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionNumberStrip() {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: isLight ? Colors.white : const Color(0xFF1E293B),
        border: Border(
          bottom: BorderSide(
            color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
            width: 1,
          ),
        ),
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _questions.length,
        itemBuilder: (context, idx) {
          final isCurrent = idx == _currentIndex;
          final isAnswered = _hasUserAnswered(idx);

          Color bgColor;
          Color textColor;
          Border? border;

          if (isCurrent) {
            bgColor = _getSubjectThemeColor();
            textColor = Colors.white;
          } else if (_shouldShowExplanation(idx)) {
            final bool isCorrect = _isQuestionCorrect(idx);
            bgColor = isCorrect
                ? const Color(0xFF10B981).withValues(alpha: 0.15)
                : const Color(0xFFEF4444).withValues(alpha: 0.15);
            textColor =
                isCorrect ? const Color(0xFF10B981) : const Color(0xFFEF4444);
            border = Border.all(
              color:
                  isCorrect ? const Color(0xFF10B981) : const Color(0xFFEF4444),
              width: 1.5,
            );
          } else if (isAnswered) {
            bgColor =
                isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
            textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
          } else {
            bgColor = Colors.transparent;
            textColor =
                isLight ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              onTap: () => _jumpToQuestion(idx),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(10),
                  border: border,
                ),
                child: Text(
                  "${idx + 1}",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isCurrent ? FontWeight.w900 : FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuestionItem(int index) {
    final q = _questions[index];
    final bool isActive = index == _currentIndex;
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final bool showFeedback = _shouldShowExplanation(index);
    final bool isSubmitted = _submittedQuestions.contains(index);
    final bool isReviewMode = _showAnswersAndExplanations;
    final bool isAm = AppStateProvider.of(context).languageCode == 'am';
    final bool isExamActive =
        widget.mode == QuizMode.exam && !_showAnswersAndExplanations;
    final bool answered = _hasUserAnswered(index);

    return Container(
      key: _questionKeys[index],
      margin: const EdgeInsets.only(bottom: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Bar with Question Number & Type Tag
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    "Question ${index + 1} of ${_questions.length}",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _getSubjectThemeColor(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Question Type Pill
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color:
                          _getTypeColor(q.questionType).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _getTypeLabel(q.questionType, isAm),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _getTypeColor(q.questionType),
                      ),
                    ),
                  ),
                  if (isExamActive && !isActive) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: answered
                            ? const Color(0xFF10B981).withValues(alpha: 0.12)
                            : (isLight
                                ? const Color(0xFFE2E8F0)
                                : const Color(0xFF334155)),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            answered
                                ? Icons.check_circle_rounded
                                : Icons.visibility_off_rounded,
                            size: 11,
                            color: answered
                                ? const Color(0xFF10B981)
                                : const Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            answered
                                ? (isAm ? "ተመልሷል" : "Answered")
                                : (isAm ? "የተሸፈነ" : "Hidden"),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: answered
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              if (widget.mode == QuizMode.exam && isActive)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.timer_rounded,
                          size: 14, color: Color(0xFFEF4444)),
                      const SizedBox(width: 5),
                      Text(
                        _formatTime(_timeLeftSeconds),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: (index + 1) / _questions.length,
              backgroundColor:
                  isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
              valueColor:
                  AlwaysStoppedAnimation<Color>(_getSubjectThemeColor()),
              minHeight: 5,
            ),
          ),
          const SizedBox(height: 16),

          // Question Card Box (with Frosted Blur Overlay for non-active exam questions)
          Stack(
            children: [
              // Full question card structure so it preserves full natural height and smooth scrolling
              Container(
                padding: const EdgeInsets.all(18.0),
                decoration: BoxDecoration(
                  color: isLight ? Colors.white : const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(20.0),
                  border: Border.all(
                    color: isActive
                        ? _getSubjectThemeColor().withValues(alpha: 0.6)
                        : (isLight
                            ? const Color(0xFFEDF2F7)
                            : const Color(0xFF334155)),
                    width: isActive ? 2.0 : 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isActive
                          ? _getSubjectThemeColor().withValues(alpha: 0.12)
                          : Colors.black
                              .withValues(alpha: isLight ? 0.04 : 0.16),
                      blurRadius: isActive ? 18.0 : 14.0,
                      offset: const Offset(0, 4),
                    )
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Flag (personal review mark) + Report (send to admin)
                    QuestionFlagReportBar(
                      questionKey: q.uniqueKey,
                      questionPreview: q.questionText,
                      questionNumber: index + 1,
                      grade: 'Grade ${widget.grade}',
                      subject: widget.subject ?? 'General',
                      unit: widget.unit ?? 1,
                      isDarkMode: !isLight,
                      isAmharic: isAm,
                    ),
                    const SizedBox(height: 10),
                    // Question text with bold, clear, 8% enlarged modern typography
                    _buildMathText(
                      q.questionText,
                      GoogleFonts.inter(
                        fontSize: 17.5, // 8% enlarged from 16.0
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                        letterSpacing: -0.1,
                        color: isLight ? const Color(0xFF0F172A) : Colors.white,
                      ).copyWith(
                        fontFamilyFallback: const [
                          'Roboto',
                          'Inter',
                          'SF Pro Display',
                          'SF Pro Text',
                          '-apple-system',
                          'sans-serif',
                          'Noto Sans Ethiopic'
                        ],
                      ),
                    ),
                    if (q.questionImageUrl != null &&
                        q.questionImageUrl!.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      QuestionImageBox(
                        imageUrl: q.questionImageUrl!,
                        isDarkMode: !isLight,
                      ),
                    ],
                    const SizedBox(height: 14),  
                    

                    
                    
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: isLight
                          ? const Color(0xFFEDF2F7)
                          : const Color(0xFF334155),
                    ),
                    const SizedBox(height: 14),
                    
                    
                

                    // Render based on Question Type
                    if (q.questionType == QuestionType.multipleChoice)
                      _buildMultipleChoiceContent(
                          q, index, isActive, showFeedback, isLight)
                    else if (q.questionType == QuestionType.trueFalse)
                      _buildTrueFalseContent(
                          q, index, isActive, showFeedback, isLight, isAm)
                    else if (q.questionType == QuestionType.blankSpace)
                      _buildBlankSpaceContent(
                          q, index, isActive, showFeedback, isLight, isAm)
                    else if (q.questionType == QuestionType.matching)
                      _buildMatchingContent(
                          q, index, isActive, showFeedback, isLight, isAm),
                  ],
                ),
              ),

              // Frosted Blur Overlay for non-active exam questions (holds full place and unblurs on click/progression)
              if (isExamActive && !isActive)
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20.0),
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 8.0, sigmaY: 8.0),
                      child: Container(
                        color: isLight
                            ? const Color(0xFFF8FAFC).withValues(alpha: 0.70)
                            : const Color(0xFF0F172A).withValues(alpha: 0.75),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _jumpToQuestion(index),
                            borderRadius: BorderRadius.circular(20.0),
                            child: Center(
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 16.0, vertical: 12.0),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 18.0, vertical: 14.0),
                                decoration: BoxDecoration(
                                  color: isLight
                                      ? Colors.white.withValues(alpha: 0.95)
                                      : const Color(0xFF1E293B)
                                          .withValues(alpha: 0.95),
                                  borderRadius: BorderRadius.circular(16.0),
                                  border: Border.all(
                                    color: answered
                                        ? const Color(0xFF10B981)
                                            .withValues(alpha: 0.4)
                                        : (isLight
                                            ? const Color(0xFFCBD5E1)
                                            : const Color(0xFF475569)),
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.08),
                                      blurRadius: 12.0,
                                      offset: const Offset(0, 4),
                                    )
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: answered
                                            ? const Color(0xFF10B981)
                                                .withValues(alpha: 0.14)
                                            : _getSubjectThemeColor()
                                                .withValues(alpha: 0.12),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        answered
                                            ? Icons.check_circle_rounded
                                            : Icons.visibility_off_rounded,
                                        size: 20,
                                        color: answered
                                            ? const Color(0xFF10B981)
                                            : _getSubjectThemeColor(),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Flexible(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            answered
                                                ? (isAm
                                                    ? "ጥያቄ ${index + 1} ተመልሷል"
                                                    : "Question ${index + 1} Answered")
                                                : (isAm
                                                    ? "ጥያቄ ${index + 1} ተሸፍኗል (Hidden)"
                                                    : "Question ${index + 1} Hidden"),
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: isLight
                                                  ? const Color(0xFF0F172A)
                                                  : Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            answered
                                                ? (isAm
                                                    ? "መልስ ለመቀየር ወይም ለማየት ይንኩ"
                                                    : "Tap to view or change answer")
                                                : (isAm
                                                    ? "ይህንን ጥያቄ ለመክፈት ይንኩ"
                                                    : "Tap to open and focus"),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: answered
                                                  ? const Color(0xFF10B981)
                                                  : const Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 13,
                                      color: isLight
                                          ? const Color(0xFF94A3B8)
                                          : const Color(0xFF64748B),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),

          // Practice Mode Check Answer Button
          if (widget.mode == QuizMode.practice && !isSubmitted && isActive) ...[
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed:
                    _hasUserAnswered(index) ? _submitPracticeAnswer : null,
                icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: Text(
                  isAm ? "መልስ አረጋግጥ (Check Answer)" : "Check Answer",
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _getSubjectThemeColor(),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: isLight
                      ? const Color(0xFFE2E8F0)
                      : const Color(0xFF334155),
                  disabledForegroundColor: Colors.grey,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
          ],

          // Answer Comparison + Explanations Box (Active submitted or Review mode)
          if (showFeedback && (isActive || isReviewMode)) ...[
            const SizedBox(height: 16),
            _buildAnswerReviewBanner(q, index, isLight, isAm),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isLight
                    ? const Color(0xFFF0F7FF)
                    : const Color(0xFF1E293B).withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(16),
                border: Border(
                  left: BorderSide(color: _getSubjectThemeColor(), width: 4.0),
                  top: BorderSide(
                      color: isLight
                          ? const Color(0xFFDBEAFE)
                          : const Color(0xFF334155),
                      width: 1.0),
                  right: BorderSide(
                      color: isLight
                          ? const Color(0xFFDBEAFE)
                          : const Color(0xFF334155),
                      width: 1.0),
                  bottom: BorderSide(
                      color: isLight
                          ? const Color(0xFFDBEAFE)
                          : const Color(0xFF334155),
                      width: 1.0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.lightbulb_outline_rounded,
                          size: 18, color: _getSubjectThemeColor()),
                      const SizedBox(width: 8),
                      Text(
                        isAm ? "ማብራሪያ (Explanation)" : "Explanation",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: _getSubjectThemeColor(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildMathText(
                    (q.explanation != null && q.explanation!.trim().isNotEmpty)
                        ? q.explanation!.trim()
                        : _buildAutomaticExplanation(q, isAm),
                    GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                      color: isLight
                          ? const Color(0xFF334155)
                          : const Color(0xFFCBD5E1),
                    ).copyWith(
                      fontFamilyFallback: const [
                        'Roboto',
                        'Inter',
                        'SF Pro Text',
                        '-apple-system',
                        'sans-serif',
                        'Noto Sans Ethiopic'
                      ],
                    ),
                    align: TextAlign.left,
                  ),
                ],
              ),
            ),
          ],

          // Navigation Back / Next Buttons
          if (isActive) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                if (index > 0) ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _advanceToPrevious,
                      icon: const Icon(Icons.arrow_back_rounded, size: 16),
                      label: Text(
                        isAm ? "ወደ ኋላ" : "Back",
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isLight
                            ? const Color(0xFFF1F5F9)
                            : const Color(0xFF334155),
                        foregroundColor:
                            isLight ? const Color(0xFF0F172A) : Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: index == _questions.length - 1 && isReviewMode
                        ? () => Navigator.of(context).pop()
                        : _advanceToNext,
                    icon: Icon(
                      index == _questions.length - 1
                          ? (isReviewMode
                              ? Icons.check_circle_rounded
                              : Icons.check_rounded)
                          : Icons.arrow_forward_rounded,
                      size: 16,
                    ),
                    label: Text(
                      index == _questions.length - 1
                          ? (isReviewMode
                              ? (isAm ? "ግምገማ ጨርስ (Done)" : "Finish Review")
                              : (isAm ? "ፈተናውን ጨርስ" : "Finish"))
                          : (isAm ? "ቀጣይ ጥያቄ" : "Next"),
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _getSubjectThemeColor(),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Color _getTypeColor(QuestionType type) {
    switch (type) {
      case QuestionType.multipleChoice:
        return const Color(0xFF3B82F6); // Blue
      case QuestionType.trueFalse:
        return const Color(0xFF10B981); // Emerald
      case QuestionType.blankSpace:
        return const Color(0xFF8B5CF6); // Purple
      case QuestionType.matching:
        return const Color(0xFFF59E0B); // Amber
    }
  }

  String _getTypeLabel(QuestionType type, bool isAm) {
    switch (type) {
      case QuestionType.multipleChoice:
        return isAm ? "ምርጫ (MCQ)" : "Multiple Choice";
      case QuestionType.trueFalse:
        return isAm ? "እውነት / ሐሰት" : "True / False";
      case QuestionType.blankSpace:
        return isAm ? "ባዶ ቦታ ሙላ" : "Fill in the Blank";
      case QuestionType.matching:
        return isAm ? "ማዛመድ" : "Matching";
    }
  }

  // 1. Multiple Choice Option List
  Widget _buildMultipleChoiceContent(
    QuestionModel q,
    int index,
    bool isActive,
    bool showFeedback,
    bool isLight,
  ) {
    if (q.options.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(12.0),
        child: Text("No options provided for this question.",
            style: TextStyle(color: isLight ? Colors.black54 : Colors.white60)),
      );
    }

    return Column(
      children: q.options.asMap().entries.map((entry) {
        final optIdx = entry.key;
        final opt = entry.value;
        final isOptSelected = _selectedAnswers[index] == optIdx;

        Color borderCol;
        Color bgCol;
        Color txtCol;

        if (showFeedback) {
          final isCorrect = opt.isCorrect;
          if (isCorrect) {
            borderCol = const Color(0xFF10B981);
            bgCol = isLight
                ? const Color(0xFFD1FAE5)
                : const Color(0xFF064E3B).withValues(alpha: 0.5);
            txtCol =
                isLight ? const Color(0xFF065F46) : const Color(0xFFA7F3D0);
          } else if (isOptSelected) {
            borderCol = const Color(0xFFEF4444);
            bgCol = isLight
                ? const Color(0xFFFEE2E2)
                : const Color(0xFF7F1D1D).withValues(alpha: 0.5);
            txtCol =
                isLight ? const Color(0xFF991B1B) : const Color(0xFFFECACA);
          } else {
            borderCol =
                isLight ? const Color(0xFFEDF2F7) : const Color(0xFF334155);
            bgCol = isLight
                ? const Color(0xFFF8FAFC).withValues(alpha: 0.5)
                : const Color(0xFF0F172A).withValues(alpha: 0.5);
            txtCol =
                isLight ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
          }
        } else {
          const selectedAmber = Color(0xFFF59E0B);
          borderCol = isOptSelected
              ? selectedAmber
              : (isLight ? const Color(0xFFEDF2F7) : const Color(0xFF334155));
          bgCol = isOptSelected
              ? selectedAmber.withValues(alpha: isLight ? 0.10 : 0.18)
              : (isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A));
          txtCol = isOptSelected
              ? (isLight ? const Color(0xFFB45309) : const Color(0xFFFDE68A))
              : (isLight ? const Color(0xFF334155) : const Color(0xFFE2E8F0));
        }

        final optLetter = opt.key ?? String.fromCharCode(65 + optIdx);

        return GestureDetector(
          onTap: () {
            if (isActive && !showFeedback) {
              _onOptionSelected(optIdx);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.only(bottom: 12.0),
            padding:
                const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
            decoration: BoxDecoration(
              color: bgCol,
              borderRadius: BorderRadius.circular(14.0),
              border: Border.all(
                color: borderCol,
                width: isOptSelected || (showFeedback && opt.isCorrect)
                    ? 2.0
                    : 1.5,
              ),
            ),
            child: Row(
              children: [
                // Option key pill (A, B, C, D)
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isOptSelected
                        ? _getSubjectThemeColor()
                        : (isLight
                            ? const Color(0xFFE2E8F0)
                            : const Color(0xFF334155)),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    optLetter,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: isOptSelected
                          ? Colors.white
                          : (isLight
                              ? const Color(0xFF475569)
                              : Colors.white70),
                    ).copyWith(
                      fontFamilyFallback: const [
                        'Roboto',
                        'SF Pro Text',
                        'sans-serif'
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMathText(
                    opt.text,
                    GoogleFonts.inter(
                      fontSize: 15.8, // 8% enlarged from 14.5
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                      color: txtCol,
                    ).copyWith(
                      fontFamilyFallback: const [
                        'Roboto',
                        'Inter',
                        'SF Pro Text',
                        '-apple-system',
                        'sans-serif',
                        'Noto Sans Ethiopic'
                      ],
                    ),
                    align: TextAlign.left,
                  ),
                ),
                if (showFeedback && opt.isCorrect)
                  const Icon(Icons.check_circle_rounded,
                      color: Color(0xFF10B981), size: 20)
                else if (showFeedback && isOptSelected && !opt.isCorrect)
                  const Icon(Icons.cancel_rounded,
                      color: Color(0xFFEF4444), size: 20),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // 2. True / False Split Option Cards
  Widget _buildTrueFalseContent(
    QuestionModel q,
    int index,
    bool isActive,
    bool showFeedback,
    bool isLight,
    bool isAm,
  ) {
    final isTrueSelected = _selectedAnswers[index] == 0;
    final isFalseSelected = _selectedAnswers[index] == 1;

    final bool correctBool = _resolveTrueFalseCorrectBool(q);
    final bool isCorrectTrue = correctBool == true;
    final bool isCorrectFalse = correctBool == false;

    Widget buildTFButton({
      required bool isTrue,
      required bool isSelected,
      required bool isCorrectOption,
      required VoidCallback onTap,
    }) {
      Color borderCol;
      Color bgCol;
      Color txtCol;
      Color iconCol;

      if (showFeedback) {
        if (isCorrectOption) {
          borderCol = const Color(0xFF10B981);
          bgCol = isLight
              ? const Color(0xFFD1FAE5)
              : const Color(0xFF064E3B).withValues(alpha: 0.5);
          txtCol = isLight ? const Color(0xFF065F46) : const Color(0xFFA7F3D0);
          iconCol = const Color(0xFF10B981);
        } else if (isSelected) {
          borderCol = const Color(0xFFEF4444);
          bgCol = isLight
              ? const Color(0xFFFEE2E2)
              : const Color(0xFF7F1D1D).withValues(alpha: 0.5);
          txtCol = isLight ? const Color(0xFF991B1B) : const Color(0xFFFECACA);
          iconCol = const Color(0xFFEF4444);
        } else {
          borderCol =
              isLight ? const Color(0xFFEDF2F7) : const Color(0xFF334155);
          bgCol = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
          txtCol = isLight ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
          iconCol = txtCol;
        }
      } else {
        if (isSelected) {
          final themeColor =
              isTrue ? const Color(0xFF10B981) : const Color(0xFFEF4444);
          borderCol = themeColor;
          bgCol = themeColor.withValues(alpha: isLight ? 0.12 : 0.22);
          txtCol = isLight
              ? (isTrue ? const Color(0xFF065F46) : const Color(0xFF991B1B))
              : Colors.white;
          iconCol = themeColor;
        } else {
          borderCol =
              isLight ? const Color(0xFFEDF2F7) : const Color(0xFF334155);
          bgCol = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
          txtCol = isLight ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
          iconCol = isTrue ? const Color(0xFF10B981) : const Color(0xFFEF4444);
        }
      }

      String? statusBadge;
      Color statusBg = Colors.transparent;
      Color statusTxt = txtCol;
      if (showFeedback) {
        if (isSelected && isCorrectOption) {
          statusBadge = isAm ? 'ምርጫዎ • ትክክል' : 'Your Pick • Correct';
          statusBg = const Color(0xFF10B981);
          statusTxt = Colors.white;
        } else if (isCorrectOption) {
          statusBadge = isAm ? 'ትክክለኛ መልስ' : 'Correct Answer';
          statusBg = const Color(0xFF10B981);
          statusTxt = Colors.white;
        } else if (isSelected) {
          statusBadge = isAm ? 'የእርስዎ ምርጫ' : 'Your Pick';
          statusBg = const Color(0xFFEF4444);
          statusTxt = Colors.white;
        }
      }

      return Expanded(
        child: GestureDetector(
          onTap: () {
            if (isActive && !showFeedback) {
              onTap();
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding:
                const EdgeInsets.symmetric(vertical: 16.0, horizontal: 12.0),
            decoration: BoxDecoration(
              color: bgCol,
              borderRadius: BorderRadius.circular(16.0),
              border: Border.all(
                color: borderCol,
                width:
                    isSelected || (showFeedback && isCorrectOption) ? 2.5 : 1.5,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  isTrue ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: iconCol,
                  size: 32,
                ),
                const SizedBox(height: 8),
                Text(
                  isTrue
                      ? (isAm ? "እውነት (True)" : "TRUE")
                      : (isAm ? "ሐሰት (False)" : "FALSE"),
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                    color: txtCol,
                  ).copyWith(
                    fontFamilyFallback: const [
                      'Roboto',
                      'SF Pro Display',
                      'sans-serif',
                      'Noto Sans Ethiopic'
                    ],
                  ),
                ),
                if (statusBadge != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      statusBadge,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: statusTxt,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          buildTFButton(
            isTrue: true,
            isSelected: isTrueSelected,
            isCorrectOption: isCorrectTrue,
            onTap: () => _onOptionSelected(0),
          ),
          const SizedBox(width: 14),
          buildTFButton(
            isTrue: false,
            isSelected: isFalseSelected,
            isCorrectOption: isCorrectFalse,
            onTap: () => _onOptionSelected(1),
          ),
        ],
      ),
    );
  }

  // 3. Blank Space (Fill in the Blank / ባዶ ቦታ ሙላ) Input Component
  Widget _buildBlankSpaceContent(
    QuestionModel q,
    int index,
    bool isActive,
    bool showFeedback,
    bool isLight,
    bool isAm,
  ) {
    final controller = _getBlankController(index);
    final isHintRevealed = _revealedHints.contains(index);
    final userInput = _blankInputAnswers[index] ?? '';
    final isCorrect = q.checkBlankAnswer(userInput);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Input text field with clear action
        TextField(
          controller: controller,
          enabled: isActive && !showFeedback,
          onChanged: (val) {
            setState(() {
              _blankInputAnswers[index] = val;
            });
            _saveProgress();
          },
          decoration: InputDecoration(
            hintText: isAm ? "መልስዎን እዚህ ይጻፉ..." : "Type your answer here...",
            hintStyle: TextStyle(
              color:
                  isLight ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              fontSize: 14,
            ),
            filled: true,
            fillColor:
                isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
            prefixIcon:
                const Icon(Icons.edit_note_rounded, color: Color(0xFF8B5CF6)),
            suffixIcon: (userInput.isNotEmpty && isActive && !showFeedback)
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded, size: 18),
                    onPressed: () {
                      controller.clear();
                      setState(() {
                        _blankInputAnswers[index] = '';
                      });
                      _saveProgress();
                    },
                  )
                : null,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color:
                    isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                width: 1.5,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color:
                    isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Color(0xFF8B5CF6),
                width: 2.0,
              ),
            ),
          ),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: isLight ? const Color(0xFF0F172A) : Colors.white,
          ),
        ),

        // Hint button & display
        if (q.hint != null && q.hint!.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    if (isHintRevealed) {
                      _revealedHints.remove(index);
                    } else {
                      _revealedHints.add(index);
                    }
                  });
                  _saveProgress();
                },
                icon: Icon(
                  isHintRevealed
                      ? Icons.lightbulb_rounded
                      : Icons.lightbulb_outline_rounded,
                  color: const Color(0xFFF59E0B),
                  size: 16,
                ),
                label: Text(
                  isHintRevealed
                      ? (isAm ? "ፍንጭ ደብቅ" : "Hide Hint")
                      : (isAm ? "ፍንጭ አሳይ (Show Hint)" : "Show Hint"),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFF59E0B),
                  ),
                ),
              ),
            ],
          ),
          if (isHintRevealed)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B)
                    .withValues(alpha: isLight ? 0.10 : 0.18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 16, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      q.hint!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isLight
                            ? const Color(0xFFB45309)
                            : const Color(0xFFFDE68A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],

        // Feedback Banner in Practice mode or post-review
        if (showFeedback) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isCorrect
                  ? (isLight
                      ? const Color(0xFFD1FAE5)
                      : const Color(0xFF064E3B).withValues(alpha: 0.4))
                  : (isLight
                      ? const Color(0xFFFEE2E2)
                      : const Color(0xFF7F1D1D).withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isCorrect
                    ? const Color(0xFF10B981)
                    : const Color(0xFFEF4444),
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isCorrect
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      color: isCorrect
                          ? const Color(0xFF10B981)
                          : const Color(0xFFEF4444),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isCorrect
                          ? (isAm ? "ትክክል ነው! (Correct)" : "Correct Answer!")
                          : (isAm
                              ? "ትክክል አይደለም (Incorrect)"
                              : "Incorrect Answer"),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: isCorrect
                            ? (isLight
                                ? const Color(0xFF065F46)
                                : const Color(0xFFA7F3D0))
                            : (isLight
                                ? const Color(0xFF991B1B)
                                : const Color(0xFFFECACA)),
                      ),
                    ),
                  ],
                ),
                if (!isCorrect && q.blankAnswer != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    isAm
                        ? "ትክክለኛው መልስ፡ ${q.blankAnswer}"
                        : "Expected Answer: ${q.blankAnswer}",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: isLight ? const Color(0xFF0F172A) : Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReviewSummaryCard(int score, int percent, bool isAm) {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    int correct = 0;
    int wrong = 0;
    int unanswered = 0;
    for (int i = 0; i < _questions.length; i++) {
      if (!_hasUserAnswered(i)) {
        unanswered++;
      } else if (_isQuestionCorrect(i)) {
        correct++;
      } else {
        wrong++;
      }
    }

    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color borderCol =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    final Color titleCol = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subCol =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _getSubjectThemeColor().withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: _getSubjectThemeColor().withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _getSubjectThemeColor().withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.emoji_events_rounded,
                  color: _getSubjectThemeColor(),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAm ? 'የጥያቄ ውጤት እና መልስ ግምገማ' : 'Score & Answer Review',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: titleCol,
                      ),
                    ),
                    Text(
                      isAm
                          ? 'ያገኙት ውጤት: $score / ${_questions.length} ($percent%)'
                          : 'Your Final Score: $score / ${_questions.length} ($percent%)',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: percent >= 50
                            ? const Color(0xFF10B981)
                            : const Color(0xFFEF4444),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildReviewCountTile(
                  label: isAm ? 'ትክክል' : 'Correct',
                  count: '$correct',
                  color: const Color(0xFF10B981),
                  isLight: isLight,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildReviewCountTile(
                  label: isAm ? 'ስህተት' : 'Wrong',
                  count: '$wrong',
                  color: const Color(0xFFEF4444),
                  isLight: isLight,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildReviewCountTile(
                  label: isAm ? 'ያልተመለሰ' : 'Skipped',
                  count: '$unanswered',
                  color: subCol,
                  isLight: isLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(color: borderCol, height: 1),
          const SizedBox(height: 8),
          Text(
            isAm
                ? 'ከታች በእያንዳንዱ ጥያቄ ላይ የመረጡትን መልስ እና ትክክለኛውን መልስ ማነጻጸር ይችላሉ።'
                : 'Scroll below to compare what you answered against the correct answer for every question.',
            style: TextStyle(fontSize: 12, color: subCol, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCountTile({
    required String label,
    required String count,
    required Color color,
    required bool isLight,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isLight ? 0.10 : 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            count,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnswerReviewBanner(
    QuestionModel q,
    int index,
    bool isLight,
    bool isAm,
  ) {
    final bool answered = _hasUserAnswered(index);
    final bool isCorrect = answered && _isQuestionCorrect(index);
    final Color statusColor = !answered
        ? const Color(0xFFF59E0B)
        : (isCorrect ? const Color(0xFF10B981) : const Color(0xFFEF4444));
    final IconData statusIcon = !answered
        ? Icons.remove_circle_outline_rounded
        : (isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded);
    final String statusText = !answered
        ? (isAm ? 'አልተመለሰም (Not Answered • 0/1)' : 'Not Answered (0/1)')
        : (isCorrect
            ? (isAm ? 'ትክክል መልሰዋል! (+1 ነጥብ)' : 'Correct Answer! (+1 pt)')
            : (isAm ? 'ስህተት ነው (0 ነጥብ)' : 'Incorrect Answer (0 pt)'));

    final String userAnswer = _getUserAnswerSummary(index, isAm);
    final String correctAnswer = _getCorrectAnswerSummary(q, isAm);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: isLight ? 0.08 : 0.16),
        borderRadius: BorderRadius.circular(14),
        border:
            Border.all(color: statusColor.withValues(alpha: 0.45), width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(statusIcon, size: 18, color: statusColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAm ? 'የመረጡት መልስ፡ ' : 'Your Answer: ',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isLight
                      ? const Color(0xFF475569)
                      : const Color(0xFF94A3B8),
                ),
              ),
              Expanded(
                child: Text(
                  userAnswer,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAm ? 'ትክክለኛው መልስ፡ ' : 'Correct Answer: ',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isLight
                      ? const Color(0xFF475569)
                      : const Color(0xFF94A3B8),
                ),
              ),
              Expanded(
                child: Text(
                  correctAnswer,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF10B981),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFinishedSection() {
    if (_questions.isEmpty) return const SizedBox.shrink();
    final bool isAm = AppStateProvider.of(context).languageCode == 'am';
    final bool isReviewMode = _showAnswersAndExplanations;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 40.0),
      child: Column(
        children: [
          const Icon(Icons.check_circle_outline_rounded,
              size: 64, color: Color(0xFF10B981)),
          const SizedBox(height: 16),
          Text(
            isReviewMode
                ? (isAm
                    ? "ሁሉንም መልሶች እና ማብራሪያዎች ገምግመዋል!"
                    : "You've reviewed all answers and explanations!")
                : (isAm
                    ? "ሁሉንም ጥያቄዎች አጠናቀዋል!"
                    : "You've completed all questions!"),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed:
                isReviewMode ? () => Navigator.of(context).pop() : _showResults,
            style: ElevatedButton.styleFrom(
              backgroundColor: _getSubjectThemeColor(),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            child: Text(
              isReviewMode
                  ? (isAm ? "ግምገማ ጨርስ / ተመለስ (Exit Review)" : "Finish Review")
                  : (widget.mode == QuizMode.exam
                      ? (isAm ? "ፈተናውን አስገባ (Submit Exam)" : "Submit Exam")
                      : (isAm
                          ? "ውጤትና መልስ ገምግም (Finish & Review)"
                          : "Finish & Review Results")),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds a clear Ethiopian curriculum explanation when database explanation field is empty
  String _buildAutomaticExplanation(QuestionModel q, bool isAm) {
    if (q.questionType == QuestionType.multipleChoice) {
      final correctOpt = q.options.firstWhere(
        (o) => o.isCorrect,
        orElse: () => q.options.isNotEmpty
            ? q.options.first
            : QuestionOption(key: 'A', text: '', isCorrect: true),
      );
      final optLetter = correctOpt.key ?? 'A';
      return isAm
          ? "ትክክለኛው መልስ [ $optLetter ] ${correctOpt.text} ነው።"
          : "The correct answer is [ $optLetter ] ${correctOpt.text}.";
    } else if (q.questionType == QuestionType.trueFalse) {
      final isTrue = _resolveTrueFalseCorrectBool(q);
      return isAm
          ? "ትክክለኛው መልስ ${isTrue ? 'እውነት (True)' : 'ሐሰት (False)'} ነው።"
          : "The correct answer is ${isTrue ? 'True' : 'False'}.";
    } else if (q.questionType == QuestionType.blankSpace) {
      final ans = q.acceptedAnswers.isNotEmpty
          ? q.acceptedAnswers.join(" / ")
          : (q.blankAnswer ?? "");
      return isAm ? "ትክክለኛው ክፍት ቦታ መልስ፡ $ans" : "The correct answer is: $ans";
    }
    return isAm
        ? "ትክክለኛውን ምርጫ ከላይ ይመልከቱ።"
        : "Refer to the correct highlighted choice above.";
  }

  Widget _buildMathText(String text, TextStyle baseStyle,
      {TextAlign align = TextAlign.left}) {
    return MathText(
      text,
      style: baseStyle,
      textAlign: align,
    );
  }

  Widget _buildMatchingContent(
    QuestionModel q,
    int index,
    bool isActive,
    bool showFeedback,
    bool isLight,
    bool isAm,
  ) {
    if (q.matchingPairs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(12.0),
        child: Text(
          isAm ? "ማዛመጃ አልተዘጋጀም" : "No matching pairs provided.",
          style: TextStyle(color: isLight ? Colors.black54 : Colors.white60),
        ),
      );
    }

    final userAnswers = _matchingAnswers[index] ?? {};
    final List<String> rightOptions =
        q.matchingPairs.map((p) => p.right).toSet().toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: Text(
            isAm
                ? "እባክዎ በምድብ ሀ (Column A) ያሉትን ከምድብ ለ (Column B) ጋር ያዛምዱ:"
                : "Match Column A with Column B:",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color:
                  isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8),
            ),
          ),
        ),
        ...q.matchingPairs.asMap().entries.map((entry) {
          final pairIdx = entry.key;
          final pair = entry.value;
          final selectedRight = userAnswers[pairIdx];
          final isCorrect = selectedRight != null &&
              selectedRight.trim().toLowerCase() ==
                  pair.right.trim().toLowerCase();

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color:
                  isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: showFeedback
                    ? (isCorrect
                        ? const Color(0xFF10B981)
                        : const Color(0xFFEF4444))
                    : (selectedRight != null
                        ? _getSubjectThemeColor()
                        : (isLight
                            ? const Color(0xFFE2E8F0)
                            : const Color(0xFF334155))),
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _getSubjectThemeColor().withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${pairIdx + 1}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: _getSubjectThemeColor(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        pair.left,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color:
                              isLight ? const Color(0xFF0F172A) : Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  decoration: BoxDecoration(
                    color: isLight ? Colors.white : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isLight
                          ? const Color(0xFFCBD5E1)
                          : const Color(0xFF334155),
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      hint: Text(
                        isAm
                            ? "-- ከምድብ ለ ይምረጡ --"
                            : "-- Select Match from Column B --",
                        style: TextStyle(
                          fontSize: 12,
                          color: isLight
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B),
                        ),
                      ),
                      value: rightOptions.contains(selectedRight)
                          ? selectedRight
                          : null,
                      onChanged: (isActive && !showFeedback)
                          ? (val) {
                              if (val == null) return;
                              setState(() {
                                if (!_matchingAnswers.containsKey(index)) {
                                  _matchingAnswers[index] = {};
                                }
                                _matchingAnswers[index]![pairIdx] = val;
                              });
                              _saveProgress();
                            }
                          : null,
                      items: rightOptions.map((opt) {
                        return DropdownMenuItem<String>(
                          value: opt,
                          child: Text(
                            opt,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isLight
                                  ? const Color(0xFF0F172A)
                                  : Colors.white,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                if (showFeedback) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        isCorrect
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        size: 16,
                        color: isCorrect
                            ? const Color(0xFF10B981)
                            : const Color(0xFFEF4444),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isCorrect
                              ? (isAm ? "ትክክለኛ ማዛመጃ!" : "Correct match!")
                              : (isAm
                                  ? "ትክክለኛው መልስ: ${pair.right}"
                                  : "Correct match: ${pair.right}"),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isCorrect
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }
}
