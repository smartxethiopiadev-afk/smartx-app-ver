import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/entrance_exam_models.dart';
import '../../models/question_model.dart';
import '../../services/entrance_exam_service.dart';
import '../../services/screen_security_service.dart';
import '../../services/offline_manager.dart';
import '../../widgets/entrance_exam_widgets.dart';
import '../../widgets/math_text.dart';
import 'entrance_exam_leaderboard_screen.dart';

class EntranceExamScreen extends StatefulWidget {
  final EntranceStream stream;
  final EntranceSubjectMeta subjectMeta;
  final bool isDarkMode;
  final String languageCode;
  final bool preferOffline;

  /// Competition or practice, plus the practice options.
  final EntranceExamConfig config;

  const EntranceExamScreen({
    super.key,
    required this.stream,
    required this.subjectMeta,
    required this.isDarkMode,
    required this.languageCode,
    this.preferOffline = false,
    this.config = const EntranceExamConfig.competition(),
  });

  @override
  State<EntranceExamScreen> createState() => _EntranceExamScreenState();
}

class _EntranceExamScreenState extends State<EntranceExamScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool _isLoading = true;
  bool _fromOfflineCache = false;
  bool _hasFullAccess = false;
  late bool _isHighContrastDark;

  List<QuestionModel> _questions = [];
  int _currentIndex = 0;
  final Map<int, int> _selectedAnswers = {};
  final Set<int> _flaggedIndices = {};

  // Countdown Timer (1 minute per question)
  Timer? _timer;
  int _totalDurationSeconds = 0;
  int _remainingSeconds = 0;

  // Completion / Results State
  bool _isCompleted = false;
  bool _isSubmitting = false;
  EntranceExamSubmission? _submission;
  bool _reviewMode = false;

  // Break (pause) state: practice only
  bool _isPaused = false;
  Timer? _breakTimer;
  int? _breakSecondsLeft;
  static const int _breakReminderEvery = 25 * 60;
  int _nextBreakReminder = _breakReminderEvery;

  // Time is measured from the wall clock, so leaving the app never stops
  // a competition timer.
  Duration _spentBeforeRun = Duration.zero;
  DateTime? _runStartedAt;

  bool get _isCompetition => widget.config.isCompetition;

  int get _elapsedSeconds {
    final running = _runStartedAt == null
        ? Duration.zero
        : DateTime.now().difference(_runStartedAt!);
    return (_spentBeforeRun + running).inSeconds;
  }

  void _stopClock() {
    _timer?.cancel();
    if (_runStartedAt == null) return;
    _spentBeforeRun += DateTime.now().difference(_runStartedAt!);
    _runStartedAt = null;
  }

  void _resetAttempt(List<QuestionModel> questions) {
    _stopClock();
    _questions = questions;
    _currentIndex = 0;
    _selectedAnswers.clear();
    _flaggedIndices.clear();
    _isCompleted = false;
    _reviewMode = false;
    _isPaused = false;
    _submission = null;
    _spentBeforeRun = Duration.zero;
    _nextBreakReminder = _breakReminderEvery;
    _totalDurationSeconds =
        questions.length * EntranceExamService.secondsPerQuestion;
    _remainingSeconds = _totalDurationSeconds;
  }

  /// Applies practice options. Free preview keeps the original first questions.
  List<QuestionModel> _prepareQuestions(
      List<QuestionModel> all, bool fullAccess) {
    if (_isCompetition || !fullAccess) return all;
    final list = List<QuestionModel>.from(all);
    if (widget.config.shuffle) list.shuffle();
    final limit = widget.config.questionLimit;
    return limit == null ? list : list.take(limit).toList();
  }

  /// Practice: try again with only the questions that were missed.
  List<QuestionModel> get _missedQuestions => [
        for (int i = 0; i < _questions.length; i++)
          if (!_isAnsweredCorrectly(i)) _questions[i],
      ];

  bool _isAnsweredCorrectly(int index) {
    final picked = _selectedAnswers[index];
    final options = _questions[index].options;
    return picked != null &&
        picked >= 0 &&
        picked < options.length &&
        options[picked].isCorrect;
  }

  void _retryMissed() {
    final missed = _missedQuestions;
    if (missed.isEmpty) return;
    setState(() => _resetAttempt(missed));
    _startCountdownTimer();
  }

  @override
  void initState() {
    super.initState();
    ScreenSecurityService.enable(); // block screenshots & screen recording
    _isHighContrastDark = widget.isDarkMode;
    _initializeExam();
  }

  @override
  void didUpdateWidget(covariant EntranceExamScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isDarkMode != widget.isDarkMode) {
      setState(() => _isHighContrastDark = widget.isDarkMode);
    }
  }

  @override
  void dispose() {
    ScreenSecurityService.disable();
    _timer?.cancel();
    _breakTimer?.cancel();
    super.dispose();
  }

  Future<void> _initializeExam() async {
    setState(() => _isLoading = true);

    final access = await EntranceExamService.hasGrade12Access(stream: widget.stream);
    final loaded = await EntranceExamService.loadSubjectExamQuestions(
      subjectMeta: widget.subjectMeta,
      stream: widget.stream,
      preferOffline: widget.preferOffline,
    );

    if (!mounted) return;

    setState(() {
      _hasFullAccess = access;
      _fromOfflineCache = loaded.fromOfflineCache;
      _isLoading = false;
      _resetAttempt(_prepareQuestions(loaded.questions, access));
    });

    if (_questions.isNotEmpty) {
      _startCountdownTimer();
    }
  }

  void _startCountdownTimer() {
    _timer?.cancel();
    _runStartedAt = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _isCompleted) {
        t.cancel();
        return;
      }
      final elapsed = _elapsedSeconds;
      final left = _totalDurationSeconds - elapsed;
      if (widget.config.timed && left <= 0) {
        _stopClock();
        setState(() => _remainingSeconds = 0);
        _handleFinishExam(fromTimeout: true);
        return;
      }
      setState(() => _remainingSeconds = left > 0 ? left : 0);
      if (!_isCompetition && elapsed >= _nextBreakReminder) {
        _nextBreakReminder += _breakReminderEvery;
        _suggestBreak();
      }
    });
  }

  void _suggestBreak() {
    final isAm = widget.languageCode == 'am';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 6),
        content: Text(isAm
            ? '25 ደቂቃ ሠርተዋል። ትንሽ እረፍት ይውሰዱ።'
            : 'You have studied for 25 minutes. Take a short break.'),
        action: SnackBarAction(
          label: isAm ? 'እረፍት' : 'Break',
          onPressed: _pauseExam,
        ),
      ),
    );
  }

  void _pauseExam() {
    if (_isCompetition || _isCompleted || _isPaused || _questions.isEmpty) {
      return;
    }
    _stopClock();
    setState(() {
      _isPaused = true;
      _breakSecondsLeft = null;
    });
  }

  void _startBreakCountdown(int minutes) {
    _breakTimer?.cancel();
    final endsAt = DateTime.now().add(Duration(minutes: minutes));
    setState(() => _breakSecondsLeft = minutes * 60);
    _breakTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || !_isPaused) {
        t.cancel();
        return;
      }
      final left = endsAt.difference(DateTime.now()).inSeconds;
      setState(() => _breakSecondsLeft = left > 0 ? left : 0);
      if (left <= 0) t.cancel();
    });
  }

  void _resumeExam() {
    if (!_isPaused) return;
    _breakTimer?.cancel();
    setState(() => _isPaused = false);
    if (!_isCompleted) _startCountdownTimer();
  }

  bool _isQuestionLocked(int index) {
    if (_hasFullAccess) return false;
    return index >= EntranceExamService.freeQuestionLimit;
  }

  String _formatCountdown(int totalSecs) {
    final hours = totalSecs ~/ 3600;
    final mins = (totalSecs % 3600) ~/ 60;
    final secs = totalSecs % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Future<void> _openPaywallPrompt({
    required bool triggeredByCompletion,
    int? targetIndexAfterUnlock,
  }) async {
    const int freeLimit = EntranceExamService.freeQuestionLimit;
    final int answeredFree =
        _selectedAnswers.keys.where((idx) => idx < freeLimit).length;

    final bool unlocked = await EntranceExamPaywallPrompt.show(
      context,
      stream: widget.stream,
      subjectName: widget.subjectMeta.name,
      answeredFreeCount: answeredFree,
      totalQuestions: _questions.length,
      triggeredByCompletion: triggeredByCompletion,
      isHighContrastDark: _isHighContrastDark,
      languageCode: widget.languageCode,
    );

    if (!mounted || !unlocked) return;

    setState(() {
      _hasFullAccess = true;
    });

    if (targetIndexAfterUnlock != null &&
        targetIndexAfterUnlock < _questions.length) {
      setState(() => _currentIndex = targetIndexAfterUnlock);
    } else if (triggeredByCompletion) {
      await _finalizeAndSubmitScore();
    }
  }

  void _goToQuestion(int index) {
    if (index < 0 || index >= _questions.length) return;
    if (_isQuestionLocked(index)) {
      _openPaywallPrompt(
        triggeredByCompletion: false,
        targetIndexAfterUnlock: index,
      );
      return;
    }
    setState(() => _currentIndex = index);
  }

  void _handleNext() {
    final int nextIdx = _currentIndex + 1;
    if (nextIdx >= _questions.length) {
      _handleFinishExam(fromTimeout: false);
      return;
    }
    if (_isQuestionLocked(nextIdx)) {
      // At Question 11 (after Q10) for free users -> show Paywall Gate
      _openPaywallPrompt(
        triggeredByCompletion: true,
        targetIndexAfterUnlock: nextIdx,
      );
      return;
    }
    setState(() => _currentIndex = nextIdx);
  }

  Future<void> _handleFinishExam({bool fromTimeout = false}) async {
    if (_isCompleted || _isSubmitting) return;

    // Freemium gate: free users must upgrade before viewing results
    if (!_hasFullAccess) {
      await _openPaywallPrompt(triggeredByCompletion: true);
      // Time is up and no plan was bought: leave instead of a frozen exam.
      if (fromTimeout && mounted && !_hasFullAccess) {
        Navigator.of(context).pop();
      }
      return;
    }

    if (!fromTimeout && _selectedAnswers.length < _questions.length) {
      final int unanswered = _questions.length - _selectedAnswers.length;
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor:
              _isHighContrastDark ? const Color(0xFF111827) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            'Submit Exam?',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: _isHighContrastDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          content: Text(
            'You still have $unanswered unanswered question(s). Do you want to submit now?',
            style: TextStyle(
              color: _isHighContrastDark
                  ? const Color(0xFFCBD5E1)
                  : const Color(0xFF475569),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep Reviewing'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
              ),
              child: const Text('Submit Now'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    await _finalizeAndSubmitScore();
  }

  Future<void> _finalizeAndSubmitScore() async {
    if (_isCompleted || _isSubmitting) return;
    _stopClock();
    setState(() => _isSubmitting = true);

    int correct = 0;
    for (int i = 0; i < _questions.length; i++) {
      final selectedOptIdx = _selectedAnswers[i];
      if (selectedOptIdx != null &&
          selectedOptIdx >= 0 &&
          selectedOptIdx < _questions[i].options.length &&
          _questions[i].options[selectedOptIdx].isCorrect) {
        correct++;
      }
    }

    int spent = _elapsedSeconds < 1 ? 1 : _elapsedSeconds;
    if (widget.config.timed && spent > _totalDurationSeconds) {
      spent = _totalDurationSeconds;
    }

    final submission = await EntranceExamService.submitExamScore(
      subjectMeta: widget.subjectMeta,
      stream: widget.stream,
      correctCount: correct,
      totalQuestions: _questions.length,
      timeSpentSeconds: spent,
      saveOnline: _isCompetition,
    );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _isCompleted = true;
      _submission = submission;
    });
  }

  Future<void> _retrySyncScore() async {
    final online = await OfflineManager.isNetworkAvailable();
    if (!online) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Online connection required to submit your score.'),
          backgroundColor: Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final syncedCount = await EntranceExamService.syncPendingScoresOnline();
    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      if (syncedCount > 0 && _submission != null) {
        _submission = EntranceExamSubmission(
          subject: _submission!.subject,
          stream: _submission!.stream,
          scorePercent: _submission!.scorePercent,
          correctCount: _submission!.correctCount,
          totalQuestions: _submission!.totalQuestions,
          timeSpentSeconds: _submission!.timeSpentSeconds,
          submittedAt: _submission!.submittedAt,
          isSynced: true,
        );
      }
    });

    if (syncedCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Score synced to live Leaderboard!'),
          backgroundColor: Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _toggleFlag() {
    if (_isQuestionLocked(_currentIndex)) return;
    setState(() {
      if (_flaggedIndices.contains(_currentIndex)) {
        _flaggedIndices.remove(_currentIndex);
      } else {
        _flaggedIndices.add(_currentIndex);
      }
    });
  }

  void _openReportErrorSheet() {
    if (_questions.isEmpty || _currentIndex >= _questions.length) return;
    ReportErrorBottomSheet.show(
      context,
      question: _questions[_currentIndex],
      questionDisplayNumber: _currentIndex + 1,
      subjectName: widget.subjectMeta.name,
      streamName: widget.stream.key,
      isHighContrastDark: _isHighContrastDark,
      languageCode: widget.languageCode,
    );
  }

  Future<bool> _confirmExitExam() async {
    if (_isCompleted || _questions.isEmpty) return true;
    final bool? leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            _isHighContrastDark ? const Color(0xFF111827) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Exit Exam?',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: _isHighContrastDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        content: Text(
          'Your current exam timer and answers will not be submitted if you exit now.',
          style: TextStyle(
            color: _isHighContrastDark
                ? const Color(0xFFCBD5E1)
                : const Color(0xFF475569),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay in Exam'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    return leave == true;
  }

  @override
  Widget build(BuildContext context) {
    final Color bg = _isHighContrastDark ? const Color(0xFF070B14) : Colors.white;
    final Color cardBg =
        _isHighContrastDark ? const Color(0xFF111827) : const Color(0xFFF8FAFC);
    final Color border = _isHighContrastDark
        ? const Color(0xFF283548)
        : const Color(0xFFCBD5E1);
    final Color textColor =
        _isHighContrastDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = _isHighContrastDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);

    return PopScope(
      canPop: _isCompleted || _questions.isEmpty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        final shouldLeave = await _confirmExitExam();
        if (shouldLeave && mounted) {
          nav.pop();
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: bg,
        endDrawer: _questions.isEmpty || _isCompleted
            ? null
            : EntranceQuestionGridDrawer(
                questions: _questions,
                currentIndex: _currentIndex,
                selectedAnswers: _selectedAnswers,
                flaggedIndices: _flaggedIndices,
                hasFullAccess: _hasFullAccess,
                freeLimit: EntranceExamService.freeQuestionLimit,
                isHighContrastDark: _isHighContrastDark,
                onSelectQuestion: _goToQuestion,
                onSubmitExam: () => _handleFinishExam(fromTimeout: false),
              ),
        appBar: AppBar(
          backgroundColor: _isHighContrastDark
              ? const Color(0xFF0B1120)
              : const Color(0xFFF1F5F9),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.close_rounded, color: textColor),
            onPressed: () async {
              final nav = Navigator.of(context);
              if (_isCompleted || _questions.isEmpty || await _confirmExitExam()) {
                if (mounted) nav.pop();
              }
            },
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.subjectMeta.name,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              if (_questions.isNotEmpty)
                Text(
                  'Q ${_currentIndex + 1} / ${_questions.length} · ${_isCompetition ? 'Competition' : 'Practice'}${_fromOfflineCache ? ' · Offline' : ''}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: subColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          actions: [
            if (_questions.isNotEmpty && !_isCompleted)
              _buildTimerBadge(),
            if (!_isCompetition && _questions.isNotEmpty && !_isCompleted)
              IconButton(
                tooltip: 'Take a break',
                icon: Icon(Icons.free_breakfast_rounded,
                    color: textColor, size: 21),
                onPressed: _pauseExam,
              ),
            IconButton(
              tooltip: _isHighContrastDark
                  ? 'Switch to Daylight Contrast'
                  : 'Switch to Focus Dark Contrast',
              icon: Icon(
                _isHighContrastDark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                color: textColor,
                size: 20,
              ),
              onPressed: () =>
                  setState(() => _isHighContrastDark = !_isHighContrastDark),
            ),
            if (_questions.isNotEmpty && !_isCompleted)
              IconButton(
                tooltip: 'Question Grid',
                icon: Icon(Icons.grid_view_rounded, color: textColor),
                onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
              ),
          ],
        ),
        body: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _questions.isEmpty
                  ? _buildEmptyDatabaseView(textColor, subColor)
                  : (_isPaused && !_isCompleted)
                      ? _buildBreakView(textColor, subColor)
                  : _isCompleted && !_reviewMode
                      ? _buildResultsView(cardBg, border, textColor, subColor)
                      : _buildExamWorkspace(cardBg, border, textColor, subColor),
        ),
      ),
    );
  }

  Widget _buildBreakView(Color textColor, Color subColor) {
    final bool isAm = widget.languageCode == 'am';
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.free_breakfast_rounded,
                  size: 46, color: Color(0xFF38BDF8)),
            ),
            const SizedBox(height: 20),
            Text(
              isAm ? 'እረፍት ላይ ነዎት' : 'You are on a break',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isAm
                  ? 'ሰዓቱ ቆሟል፤ መልሶችዎ ተጠብቀዋል። ዝግጁ ሲሆኑ ይቀጥሉ።'
                  : 'The timer is paused and your answers are saved. Continue when you are ready.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: subColor, height: 1.5),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                widget.config.timed
                    ? '${isAm ? 'የቀረ ሰዓት' : 'Time left'}  ${_formatCountdown(_remainingSeconds)}'
                    : '${isAm ? 'የሠሩበት ሰዓት' : 'Studied'}  ${_formatCountdown(_elapsedSeconds)}',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF38BDF8),
                ),
              ),
            ),
            const SizedBox(height: 18),
            if (_breakSecondsLeft != null) ...[
              Text(
                _breakSecondsLeft == 0
                    ? (isAm ? 'እረፍቱ አልቋል!' : 'Break is over!')
                    : _formatCountdown(_breakSecondsLeft!),
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 10),
            ],
            Wrap(
              spacing: 10,
              children: [
                for (final minutes in const [5, 10, 15])
                  ActionChip(
                    avatar: const Icon(Icons.hourglass_bottom_rounded, size: 16),
                    label: Text(isAm ? '$minutes ደቂቃ' : '$minutes min'),
                    onPressed: () => _startBreakCountdown(minutes),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _resumeExam,
                icon: const Icon(Icons.play_arrow_rounded, size: 24),
                label: Text(
                  isAm ? 'ፈተናውን ቀጥል' : 'Resume Exam',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 15),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimerBadge() {
    final bool timed = widget.config.timed;
    final bool critical = timed && _remainingSeconds <= 60;
    final bool low = timed &&
        _totalDurationSeconds > 0 &&
        _remainingSeconds <= (_totalDurationSeconds * 0.2);

    final Color fg = critical
        ? const Color(0xFFEF4444)
        : (low ? const Color(0xFFF59E0B) : const Color(0xFF38BDF8));

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: fg.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 15, color: fg),
          const SizedBox(width: 5),
          Text(
            _formatCountdown(timed ? _remainingSeconds : _elapsedSeconds),
            style: GoogleFonts.jetBrainsMono(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: fg,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyDatabaseView(Color textColor, Color subColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.quiz_outlined, size: 54, color: subColor),
            const SizedBox(height: 16),
            Text(
              'No ${widget.subjectMeta.name} Questions Available',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Go online to fetch Grade 12 Entrance Exam questions or download this subject for offline practice.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: subColor, height: 1.45),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Back'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _initializeExam,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExamWorkspace(
    Color cardBg,
    Color border,
    Color textColor,
    Color subColor,
  ) {
    final q = _questions[_currentIndex];
    final bool isFlagged = _flaggedIndices.contains(_currentIndex);
    final int? chosenOpt = _selectedAnswers[_currentIndex];
    final bool reveal = _reviewMode ||
        (widget.config.instantFeedback && chosenOpt != null);
    final bool isAtFreeBoundary = !_hasFullAccess &&
        _currentIndex + 1 >= EntranceExamService.freeQuestionLimit;

    return Column(
      children: [
        // Top slim progress bar
        LinearProgressIndicator(
          value: (_currentIndex + 1) / _questions.length,
          minHeight: 3.5,
          backgroundColor: border,
          valueColor: AlwaysStoppedAnimation<Color>(
            _reviewMode ? const Color(0xFF10B981) : const Color(0xFF38BDF8),
          ),
        ),

        // Utility Row: Metadata + Flag + Report Error
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  [
                    'Question ${_currentIndex + 1}',
                    if (q.year != null && q.year!.isNotEmpty) q.year!,
                    if (!_hasFullAccess) 'Free 1–10',
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: subColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              InkWell(
                onTap: _toggleFlag,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isFlagged
                        ? const Color(0xFFF59E0B).withValues(alpha: 0.16)
                        : cardBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isFlagged ? const Color(0xFFF59E0B) : border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isFlagged ? Icons.flag_rounded : Icons.outlined_flag_rounded,
                        size: 16,
                        color: isFlagged ? const Color(0xFFF59E0B) : subColor,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isFlagged ? 'Flagged' : 'Flag',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isFlagged ? const Color(0xFFF59E0B) : textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: _openReportErrorSheet,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.report_problem_outlined,
                          size: 16, color: subColor),
                      const SizedBox(width: 5),
                      Text(
                        'Report Error',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Scrollable Question + Options Canvas
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: border, width: 1.2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MathText(
                        q.questionText,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                          height: 1.55,
                        ),
                      ),
                    if (q.questionImageUrl != null &&
                          q.questionImageUrl!.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        QuestionImageBox(
                          imageUrl: q.questionImageUrl!,
                          isDarkMode: _isHighContrastDark,
                        ),
                      ],  
                      
        
                  //
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                ...List.generate(q.options.length, (optIdx) {
                  final opt = q.options[optIdx];
                  final String letter = opt.key?.isNotEmpty == true
                      ? opt.key!
                      : String.fromCharCode(65 + optIdx);
                  final bool isSelected = chosenOpt == optIdx;
                  final bool isCorrect = opt.isCorrect;

                  Color optBg = cardBg;
                  Color optBorder = border;
                  Color badgeBg = _isHighContrastDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFE2E8F0);
                  Color badgeFg = textColor;

                  if (reveal) {
                    if (isCorrect) {
                      optBg = const Color(0xFF10B981).withValues(alpha: 0.16);
                      optBorder = const Color(0xFF10B981);
                      badgeBg = const Color(0xFF10B981);
                      badgeFg = Colors.white;
                    } else if (isSelected && !isCorrect) {
                      optBg = const Color(0xFFEF4444).withValues(alpha: 0.16);
                      optBorder = const Color(0xFFEF4444);
                      badgeBg = const Color(0xFFEF4444);
                      badgeFg = Colors.white;
                    }
                  } else if (isSelected) {
                    optBg = const Color(0xFF0284C7).withValues(alpha: 0.18);
                    optBorder = const Color(0xFF38BDF8);
                    badgeBg = const Color(0xFF0284C7);
                    badgeFg = Colors.white;
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 11),
                    child: Material(
                      color: optBg,
                      borderRadius: BorderRadius.circular(15),
                      child: InkWell(
                        onTap: reveal
                            ? null
                            : () {
                                setState(() {
                                  _selectedAnswers[_currentIndex] = optIdx;
                                });
                              },
                        borderRadius: BorderRadius.circular(15),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 54),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 13),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: optBorder,
                              width: (isSelected || (reveal && isCorrect))
                                  ? 1.8
                                  : 1.2,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  letter,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: badgeFg,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: MathText(
                                  opt.text,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: textColor,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                              if (reveal && isCorrect)
                                const Icon(Icons.check_circle_rounded,
                                    color: Color(0xFF10B981), size: 20),
                              if (reveal && isSelected && !isCorrect)
                                const Icon(Icons.cancel_rounded,
                                    color: Color(0xFFEF4444), size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),

                if (reveal &&
                    q.explanation != null &&
                    q.explanation!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.lightbulb_rounded,
                                color: Color(0xFF10B981), size: 18),
                            SizedBox(width: 6),
                            Text(
                              'Explanation',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF10B981),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        MathText(
                          q.explanation!,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: textColor,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        // Bottom Navigation Thumb Zone
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            color: cardBg,
            border: Border(top: BorderSide(color: border)),
          ),
          child: Row(
            children: [
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _currentIndex > 0
                      ? () => setState(() => _currentIndex--)
                      : null,
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text(
                    'Previous',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textColor,
                    side: BorderSide(color: border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: _reviewMode
                      ? ElevatedButton.icon(
                          onPressed: _currentIndex + 1 < _questions.length
                              ? () => setState(() => _currentIndex++)
                              : () => setState(() => _reviewMode = false),
                          icon: Icon(
                            _currentIndex + 1 < _questions.length
                                ? Icons.arrow_forward_rounded
                                : Icons.assessment_rounded,
                            size: 19,
                          ),
                          label: Text(
                            _currentIndex + 1 < _questions.length
                                ? 'Next Question'
                                : 'Back to Score Summary',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0284C7),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                        )
                      : ElevatedButton.icon(
                          onPressed: _isSubmitting ? null : _handleNext,
                          icon: Icon(
                            (_currentIndex + 1 >= _questions.length ||
                                    isAtFreeBoundary)
                                ? Icons.task_alt_rounded
                                : Icons.arrow_forward_rounded,
                            size: 19,
                          ),
                          label: Text(
                            isAtFreeBoundary
                                ? 'Finish Free Preview'
                                : (_currentIndex + 1 >= _questions.length
                                    ? 'Submit Exam'
                                    : 'Next Question'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isAtFreeBoundary
                                ? const Color(0xFFF59E0B)
                                : const Color(0xFF0284C7),
                            foregroundColor:
                                isAtFreeBoundary ? Colors.black : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResultsView(
    Color cardBg,
    Color border,
    Color textColor,
    Color subColor,
  ) {
    final sub = _submission;
    if (sub == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final int mins = sub.timeSpentSeconds ~/ 60;
    final int secs = sub.timeSpentSeconds % 60;
    final String timeStr =
        '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 30),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border, width: 1.2),
            ),
            child: Column(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: (sub.scorePercent >= 50
                            ? const Color(0xFF10B981)
                            : const Color(0xFFF59E0B))
                        .withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    sub.scorePercent >= 50
                        ? Icons.emoji_events_rounded
                        : Icons.school_rounded,
                    size: 34,
                    color: sub.scorePercent >= 50
                        ? const Color(0xFF10B981)
                        : const Color(0xFFF59E0B),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '${sub.scorePercent}%',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 44,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.subjectMeta.name} · ${widget.stream.key} Stream',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: subColor,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _statBox(
                        label: 'Correct',
                        value: '${sub.correctCount} / ${sub.totalQuestions}',
                        textColor: textColor,
                        subColor: subColor,
                        border: border,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _statBox(
                        label: 'Time Spent',
                        value: timeStr,
                        textColor: textColor,
                        subColor: subColor,
                        border: border,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Practice mode info OR sync status (competition only)
          if (!_isCompetition)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.school_rounded,
                      color: Color(0xFF0284C7), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Practice mode: this result was not saved to the leaderboard. Choose Competition to record your score.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: (sub.isSynced
                      ? const Color(0xFF10B981)
                      : const Color(0xFFF59E0B))
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: (sub.isSynced
                        ? const Color(0xFF10B981)
                        : const Color(0xFFF59E0B))
                    .withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  sub.isSynced
                      ? Icons.cloud_done_rounded
                      : Icons.cloud_off_rounded,
                  color: sub.isSynced
                      ? const Color(0xFF10B981)
                      : const Color(0xFFF59E0B),
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    sub.isSynced
                        ? 'Your score is on the Leaderboard.'
                        : 'Saved locally. Online sync is required to submit your score to the Leaderboard.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
                if (!sub.isSynced)
                  TextButton(
                    onPressed: _isSubmitting ? null : _retrySyncScore,
                    child: const Text('Sync Now'),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          if (!_isCompetition && _missedQuestions.isNotEmpty) ...[
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _retryMissed,
                icon: const Icon(Icons.replay_rounded, size: 20),
                label: Text(
                  widget.languageCode == 'am'
                      ? 'የተሳሳቱትን ${_missedQuestions.length} ደግመው ይሥሩ'
                      : 'Retry ${_missedQuestions.length} missed question(s)',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                  foregroundColor: const Color(0xFF3B2300),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],

          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => EntranceExamLeaderboardScreen(
                      initialSubject: widget.subjectMeta.name,
                      streamFilter: widget.stream.key,
                      isDarkMode: widget.isDarkMode,
                      languageCode: widget.languageCode,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.leaderboard_rounded, size: 20),
              label: const Text(
                'View Live Leaderboard',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
            ),
          ),

          const SizedBox(height: 10),

          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _reviewMode = true;
                  _currentIndex = 0;
                });
              },
              icon: const Icon(Icons.fact_check_outlined, size: 19),
              label: const Text(
                'Review Answers & Explanations',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: textColor,
                side: BorderSide(color: border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Back to Subjects',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: subColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statBox({
    required String label,
    required String value,
    required Color textColor,
    required Color subColor,
    required Color border,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: subColor, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: textColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
