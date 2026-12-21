import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/entrance_exam_models.dart';
import '../models/question_model.dart';
import '../screens/price_plans_screen.dart';
import '../services/entrance_exam_service.dart';
import '../services/subscription_service.dart';
import 'account_upgrade_dialog.dart';

/// Clean Paywall Gate Prompt shown at Q11 or after finishing Q10 for free users.
/// Features the primary CTA: "Upgrade and View My Results".
class EntranceExamPaywallPrompt extends StatefulWidget {
  final EntranceStream? stream;
  final String subjectName;
  final int answeredFreeCount;
  final int totalQuestions;
  final bool triggeredByCompletion;
  final bool isHighContrastDark;
  final String languageCode;
  final VoidCallback onUnlocked;

  const EntranceExamPaywallPrompt({
    super.key,
    this.stream,
    required this.subjectName,
    required this.answeredFreeCount,
    required this.totalQuestions,
    required this.triggeredByCompletion,
    required this.isHighContrastDark,
    required this.languageCode,
    required this.onUnlocked,
  });

  static Future<bool> show(
    BuildContext context, {
    EntranceStream? stream,
    required String subjectName,
    required int answeredFreeCount,
    required int totalQuestions,
    required bool triggeredByCompletion,
    required bool isHighContrastDark,
    required String languageCode,
  }) async {
    bool unlocked = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => EntranceExamPaywallPrompt(
        stream: stream,
        subjectName: subjectName,
        answeredFreeCount: answeredFreeCount,
        totalQuestions: totalQuestions,
        triggeredByCompletion: triggeredByCompletion,
        isHighContrastDark: isHighContrastDark,
        languageCode: languageCode,
        onUnlocked: () {
          unlocked = true;
          if (Navigator.of(ctx).canPop()) {
            Navigator.of(ctx).pop();
          }
        },
      ),
    );
    return unlocked;
  }

  @override
  State<EntranceExamPaywallPrompt> createState() =>
      _EntranceExamPaywallPromptState();
}

class _EntranceExamPaywallPromptState extends State<EntranceExamPaywallPrompt> {
  bool _checking = false;
  bool _notUnlockedYet = false;

  bool get _isAm => widget.languageCode == 'am';

  /// Re-reads the subscription from the database. Called automatically after the
  /// student comes back from the plans page or signs in, so no extra
  /// "refresh" button is needed.
  Future<void> _recheckSubscription() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _notUnlockedYet = false;
    });
    try {
      await SubscriptionService.validateAndSyncWithDatabase();
    } catch (_) {}
    final hasAccess = await EntranceExamService.hasGrade12Access(
      stream: widget.stream,
    );
    if (!mounted) return;
    setState(() {
      _checking = false;
      _notUnlockedYet = !hasAccess;
    });
    if (hasAccess) widget.onUnlocked();
  }

  Future<void> _openPlans() async {
    await PricePlansScreen.open(
      context,
      grade: 12,
      subject: widget.subjectName,
      isLight: !widget.isHighContrastDark,
      languageCode: widget.languageCode,
    );
    if (mounted) await _recheckSubscription();
  }

  Future<void> _openSignIn() async {
    await AccountUpgradeDialog.show(
      context,
      isDarkMode: widget.isHighContrastDark,
      languageCode: widget.languageCode,
      initialGrade: 12,
      onSuccess: () {
        if (mounted) _recheckSubscription();
      },
    );
    if (mounted) await _recheckSubscription();
  }

  Widget _benefit(IconData icon, String text, Color color, Color textColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: textColor,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isHighContrastDark;
    final bool isAm = _isAm;
    final Color surface = isDark ? const Color(0xFF0F172A) : Colors.white;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor =
        isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569);
    const Color amber = Color(0xFFF59E0B);
    const Color green = Color(0xFF10B981);
    const Color blue = Color(0xFF0284C7);

    final int total = widget.totalQuestions;
    final String title = widget.triggeredByCompletion
        ? (isAm ? 'ነፃ 10 ጥያቄዎች ተጠናቀዋል' : 'Free preview finished')
        : (isAm ? 'ጥያቄ 11+ ተቆልፏል' : 'Questions 11+ are locked');

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: const Color(0xFF64748B).withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Center(
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: amber.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.workspace_premium_rounded,
                      color: amber, size: 30),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.subjectName} · ${isAm ? "የ12ኛ ክፍል ኢንትራንስ" : "Grade 12 Entrance"}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: subColor,
                ),
              ),
              const SizedBox(height: 18),
              _benefit(
                Icons.quiz_rounded,
                isAm
                    ? 'ሁሉንም ጥያቄዎች (11–$total) ይመልሱ'
                    : 'Answer every question (Q11–Q$total)',
                green,
                textColor,
              ),
              _benefit(
                Icons.fact_check_rounded,
                isAm
                    ? 'ውጤትዎን እና ትክክለኛ መልሶችን ይመልከቱ'
                    : 'See your score and correct answers',
                green,
                textColor,
              ),
              _benefit(
                Icons.leaderboard_rounded,
                isAm
                    ? 'በ Leaderboard ደረጃዎን ይወቁ'
                    : 'Get your rank on the Leaderboard',
                green,
                textColor,
              ),
              if (_notUnlockedYet) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isAm
                        ? 'ገና አልተከፈተም። ከከፈሉ፣ ማረጋገጫው ጥቂት ደቂቃዎች ሊወስድ ይችላል።'
                        : 'Not unlocked yet. If you already paid, approval can take a few minutes.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _checking ? null : _openPlans,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: blue,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: blue.withValues(alpha: 0.6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: _checking
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          isAm ? 'ፕሪሚየም ክፈት' : 'Unlock Premium',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: _checking ? null : _openSignIn,
                      child: Text(
                        isAm ? 'ተመዝግበዋል? ይግቡ' : 'Already subscribed? Sign in',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: blue,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        isAm ? 'አሁን አይደለም' : 'Not now',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: subColor,
                        ),
                      ),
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
}

/// Question Grid Drawer displaying answered, flagged, locked, and current states.
class EntranceQuestionGridDrawer extends StatelessWidget {
  final List<QuestionModel> questions;
  final int currentIndex;
  final Map<int, int> selectedAnswers;
  final Set<int> flaggedIndices;
  final bool hasFullAccess;
  final int freeLimit;
  final bool isHighContrastDark;
  final void Function(int index) onSelectQuestion;
  final VoidCallback onSubmitExam;

  const EntranceQuestionGridDrawer({
    super.key,
    required this.questions,
    required this.currentIndex,
    required this.selectedAnswers,
    required this.flaggedIndices,
    required this.hasFullAccess,
    required this.freeLimit,
    required this.isHighContrastDark,
    required this.onSelectQuestion,
    required this.onSubmitExam,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg = isHighContrastDark ? const Color(0xFF090E1A) : Colors.white;
    final Color border = isHighContrastDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final Color textColor = isHighContrastDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isHighContrastDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);

    final int answeredCount = selectedAnswers.length;
    final int flaggedCount = flaggedIndices.length;
    final int lockedCount =
        hasFullAccess ? 0 : (questions.length > freeLimit ? questions.length - freeLimit : 0);

    return Drawer(
      backgroundColor: bg,
      width: MediaQuery.of(context).size.width * 0.84 > 380
          ? 380
          : MediaQuery.of(context).size.width * 0.84,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Question Navigator',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$answeredCount answered · $flaggedCount flagged${lockedCount > 0 ? ' · $lockedCount locked' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: subColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: textColor),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Wrap(
                spacing: 14,
                runSpacing: 8,
                children: [
                  _legendItem(
                    color: const Color(0xFF10B981),
                    icon: Icons.check_circle_rounded,
                    label: 'Answered',
                    textColor: subColor,
                  ),
                  _legendItem(
                    color: const Color(0xFFF59E0B),
                    icon: Icons.flag_rounded,
                    label: 'Flagged',
                    textColor: subColor,
                  ),
                  _legendItem(
                    color: const Color(0xFF64748B),
                    icon: Icons.lock_rounded,
                    label: 'Locked',
                    textColor: subColor,
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: border),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1,
                ),
                itemCount: questions.length,
                itemBuilder: (ctx, index) {
                  final bool isLocked = !hasFullAccess && index >= freeLimit;
                  final bool isAnswered = selectedAnswers.containsKey(index);
                  final bool isFlagged = flaggedIndices.contains(index);
                  final bool isCurrent = index == currentIndex;

                  Color tileBg;
                  Color tileBorder;
                  Color numColor;

                  if (isLocked) {
                    tileBg = isHighContrastDark
                        ? const Color(0xFF1E293B).withValues(alpha: 0.45)
                        : const Color(0xFFF1F5F9);
                    tileBorder = border;
                    numColor = const Color(0xFF64748B);
                  } else if (isAnswered) {
                    tileBg = const Color(0xFF10B981).withValues(alpha: 0.18);
                    tileBorder = isCurrent
                        ? const Color(0xFF38BDF8)
                        : const Color(0xFF10B981);
                    numColor = isHighContrastDark
                        ? const Color(0xFF34D399)
                        : const Color(0xFF047857);
                  } else {
                    tileBg = isHighContrastDark
                        ? const Color(0xFF1E293B)
                        : const Color(0xFFF8FAFC);
                    tileBorder = isCurrent ? const Color(0xFF38BDF8) : border;
                    numColor = textColor;
                  }

                  if (isFlagged && !isLocked && !isCurrent) {
                    tileBorder = const Color(0xFFF59E0B);
                  }

                  return InkWell(
                    onTap: () {
                      Navigator.of(context).pop();
                      onSelectQuestion(index);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        color: tileBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: tileBorder,
                          width: isCurrent ? 2.2 : 1.2,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Center(
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: numColor,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          if (isLocked)
                            const Positioned(
                              top: 4,
                              right: 4,
                              child: Icon(
                                Icons.lock_rounded,
                                size: 11,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          if (isFlagged && !isLocked)
                            const Positioned(
                              top: 4,
                              right: 4,
                              child: Icon(
                                Icons.flag_rounded,
                                size: 12,
                                color: Color(0xFFF59E0B),
                              ),
                            ),
                          if (isAnswered && !isLocked)
                            const Positioned(
                              bottom: 4,
                              right: 4,
                              child: Icon(
                                Icons.check_circle_rounded,
                                size: 11,
                                color: Color(0xFF10B981),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onSubmitExam();
                  },
                  icon: const Icon(Icons.task_alt_rounded, size: 20),
                  label: Text(
                    hasFullAccess ? 'Submit Exam' : 'Finish & View Results',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendItem({
    required Color color,
    required IconData icon,
    required String label,
    required Color textColor,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ],
    );
  }
}

