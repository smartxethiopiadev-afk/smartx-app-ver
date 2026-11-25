import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/entrance_exam_models.dart';
import '../models/question_model.dart';
import '../screens/price_plans_screen.dart';
import '../services/entrance_exam_service.dart';
import '../services/offline_manager.dart';
import '../services/subscription_service.dart';
import 'account_upgrade_dialog.dart';
import 'payment_receipt_dialog.dart';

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
  String? _statusMessage;

  Future<void> _recheckSubscription() async {
    setState(() {
      _checking = true;
      _statusMessage = null;
    });
    await SubscriptionService.validateAndSyncWithDatabase();
    final hasAccess = await EntranceExamService.hasGrade12Access(
      stream: widget.stream,
    );
    if (!mounted) return;
    setState(() => _checking = false);

    if (hasAccess) {
      widget.onUnlocked();
    } else {
      setState(() {
        _statusMessage = widget.languageCode == 'am'
            ? 'የ12ኛ ክፍል ወይም የሁሉም ክፍል ፓኬጅ ገና አልተከፈተም። እባክዎ ፓኬጅ ይግዙ ወይም አካውንትዎን ያረጋግጡ።'
            : 'No active Grade 12 or All-Grades pass found yet. Please complete payment or verify your upgraded account.';
      });
    }
  }

  Future<void> _startUpgradeAndVerifyFlow() async {
    final bool isAm = widget.languageCode == 'am';
    final bool isDark = widget.isHighContrastDark;

    final String? choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: isDark ? const Color(0xFF111827) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF64748B).withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isAm ? 'የ12ኛ ክፍል ኢንትራንስ ፈተና ጥቅል ይክፈቱ' : 'Unlock Grade 12 Exam Mode',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isAm
                    ? 'የክፍል 12 ኢንትራንስ (Exam Mode) ወይም የሁሉም ክፍሎች ፓኬጅ ሲከፈት ጥያቄ 11+ እና ውጤትዎ ወዲያውኑ ይከፈታል።'
                    : 'Grade 12 Exam Mode, Grade 12, or All-Grades pass unlocks Q11+ and reveals your Entrance Exam results.',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => Navigator.of(ctx).pop('receipt'),
                icon: const Icon(Icons.receipt_long_rounded, size: 20),
                label: Text(
                  isAm ? 'የክፍያ ደረሰኝ ላክ (Exam Mode)' : 'Upload Exam Mode Receipt',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(ctx).pop('plans'),
                icon: const Icon(Icons.payments_rounded, size: 19, color: Color(0xFF0284C7)),
                label: Text(
                  isAm ? 'የዋጋ ዝርዝርና ባንኮች (Price Plans)' : 'View Price Plans & Banks',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF0284C7)),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF0284C7)),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(ctx).pop('login'),
                icon: const Icon(Icons.login_rounded, size: 19),
                label: Text(
                  isAm ? 'መለያ አለኝ · በመለያ ግባ (Login)' : 'Have an Account? Sign In',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                  ),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || choice == null) return;

    if (choice == 'receipt') {
      final String canonicalExamPkg = widget.stream == EntranceStream.social
          ? 'pkg_exam_12_social'
          : (widget.stream == EntranceStream.natural
              ? 'pkg_exam_12_natural'
              : 'pkg_exam_12');
      await PaymentReceiptDialog.show(
        context,
        isDarkMode: widget.isHighContrastDark,
        languageCode: widget.languageCode,
        defaultGrade: 12,
        defaultPackage: canonicalExamPkg,
      );
      if (mounted) await _recheckSubscription();
    } else if (choice == 'plans') {
      await PricePlansScreen.open(
        context,
        grade: 12,
        subject: widget.subjectName,
        isLight: !widget.isHighContrastDark,
        languageCode: widget.languageCode,
      );
      if (mounted) await _recheckSubscription();
    } else if (choice == 'login') {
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
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isHighContrastDark;
    final bool isAm = widget.languageCode == 'am';
    final Color surface = isDark ? const Color(0xFF0F172A) : Colors.white;
    final Color cardBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        top: false,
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
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Icon(
                    Icons.lock_rounded,
                    color: Color(0xFFF59E0B),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.triggeredByCompletion
                            ? (isAm ? 'የነፃ 10 ጥያቄዎች ሙከራ ተጠናቋል' : 'Free 10 Questions Completed')
                            : (isAm ? 'ጥያቄ 11+ እና ውጤቶች ተቆልፈዋል' : 'Questions 11+ Locked'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.subjectName} · Grade 12 Entrance Exam',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: subColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.check_circle_rounded,
                          color: Color(0xFF10B981), size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isAm
                              ? 'ከመጀመሪያዎቹ 10 ነፃ ጥያቄዎች ${widget.answeredFreeCount} መልሰዋል'
                              : 'Answered ${widget.answeredFreeCount} of 10 free preview questions',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.workspace_premium_rounded,
                          color: Color(0xFFF59E0B), size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isAm
                              ? 'ውጤትዎን ለማየት እና ከጥያቄ 11-${widget.totalQuestions} ለመቀጠል Grade 12 ወይም All-Grades ፓኬጅ ያግብሩ።'
                              : 'Activate Grade 12 or All-Grades pass to reveal your final score and unlock Q11–Q${widget.totalQuestions}.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: subColor,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded,
                        color: Color(0xFFEF4444), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusMessage!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _checking ? null : _startUpgradeAndVerifyFlow,
                icon: _checking
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.lock_open_rounded, size: 20),
                label: Text(
                  'Upgrade and View My Results',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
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
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _checking ? null : _recheckSubscription,
                    child: Text(
                      isAm ? 'ፓኬጅ አድስ / Refresh Status' : 'Refresh Unlock Status',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF38BDF8),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      isAm ? 'ወደ Q1–Q10 ተመለስ' : 'Review Q1–Q10',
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

/// Inline Report Error bottom sheet that submits directly to Supabase `feedback_reports`
/// without leaving the active exam session. Requires online connectivity.
class ReportErrorBottomSheet extends StatefulWidget {
  final QuestionModel question;
  final int questionDisplayNumber;
  final String subjectName;
  final String streamName;
  final bool isHighContrastDark;
  final String languageCode;

  const ReportErrorBottomSheet({
    super.key,
    required this.question,
    required this.questionDisplayNumber,
    required this.subjectName,
    required this.streamName,
    required this.isHighContrastDark,
    required this.languageCode,
  });

  static Future<void> show(
    BuildContext context, {
    required QuestionModel question,
    required int questionDisplayNumber,
    required String subjectName,
    required String streamName,
    required bool isHighContrastDark,
    required String languageCode,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: ReportErrorBottomSheet(
          question: question,
          questionDisplayNumber: questionDisplayNumber,
          subjectName: subjectName,
          streamName: streamName,
          isHighContrastDark: isHighContrastDark,
          languageCode: languageCode,
        ),
      ),
    );
  }

  @override
  State<ReportErrorBottomSheet> createState() => _ReportErrorBottomSheetState();
}

class _ReportErrorBottomSheetState extends State<ReportErrorBottomSheet> {
  final TextEditingController _detailsController = TextEditingController();
  String _selectedReason = 'Wrong Answer Key';
  bool _isSubmitting = false;
  bool _isOnline = true;
  String? _feedbackMsg;
  bool _submitted = false;

  static const List<String> _reasons = [
    'Wrong Answer Key',
    'Typo / Formula Error',
    'Missing Diagram / Option',
    'Unclear / Duplicate Question',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _checkConnectivity();
  }

  Future<void> _checkConnectivity() async {
    final online = await OfflineManager.isNetworkAvailable();
    if (mounted) {
      setState(() => _isOnline = online);
    }
  }

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    setState(() {
      _isSubmitting = true;
      _feedbackMsg = null;
    });

    final result = await EntranceExamService.submitQuestionReport(
      QuestionReportPayload(
        questionId: widget.question.id,
        subject: widget.subjectName,
        stream: widget.streamName,
        questionNumber: widget.questionDisplayNumber,
        questionExcerpt: widget.question.questionText,
        reportReason: _selectedReason,
        details: _detailsController.text,
      ),
    );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _isOnline = !result.isOffline;
      _feedbackMsg = result.message;
      _submitted = result.success;
    });

    if (result.success) {
      await Future.delayed(const Duration(milliseconds: 900));
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isHighContrastDark;
    final Color surface = isDark ? const Color(0xFF0F172A) : Colors.white;
    final Color fieldBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final Color border = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: border),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF64748B).withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.report_problem_rounded,
                      color: Color(0xFFF59E0B), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Report Question Error',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        Text(
                          '${widget.subjectName} · Question #${widget.questionDisplayNumber}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: subColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: subColor),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              if (!_isOnline) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.wifi_off_rounded,
                          color: Color(0xFFEF4444), size: 18),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Online connection is required to send error reports.',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFEF4444),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _checkConnectivity,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                'What is the issue?',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _reasons.map((reason) {
                  final bool active = _selectedReason == reason;
                  return InkWell(
                    onTap: () => setState(() => _selectedReason = reason),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0xFF0284C7)
                            : fieldBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active ? const Color(0xFF0284C7) : border,
                        ),
                      ),
                      child: Text(
                        reason,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.white : textColor,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _detailsController,
                maxLines: 3,
                style: TextStyle(color: textColor, fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'Add optional details (e.g. Option C should be 9.8 m/s²)...',
                  hintStyle: TextStyle(color: subColor, fontSize: 13),
                  filled: true,
                  fillColor: fieldBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.5),
                  ),
                ),
              ),
              if (_feedbackMsg != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (_submitted
                            ? const Color(0xFF10B981)
                            : const Color(0xFFEF4444))
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _submitted
                            ? Icons.check_circle_rounded
                            : Icons.error_outline_rounded,
                        size: 18,
                        color: _submitted
                            ? const Color(0xFF10B981)
                            : const Color(0xFFEF4444),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _feedbackMsg!,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _submitted
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: (_isSubmitting || _submitted) ? null : _submitReport,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    _submitted ? 'Report Sent' : 'Send Report Online',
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
            ],
          ),
        ),
      ),
    );
  }
}
