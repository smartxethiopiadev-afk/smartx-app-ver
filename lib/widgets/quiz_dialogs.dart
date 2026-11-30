// ignore_for_file: prefer_const_constructors
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../main.dart';

/// Interactive modal sheet for Practice Quiz question format selection.
class QuizSelectionDialogs {
  static Future<void> showQuestionTypeModal({
    required BuildContext context,
    required int grade,
    required String subject,
    required int unitNumber,
    required void Function(String questionType) onTypeSelected,
  }) {
    final bool isDark = AppStateProvider.of(context).isDarkMode;
    final bool isAm = AppStateProvider.of(context).languageCode == 'am';

    final Color sheetBg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subTextColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    final List<Map<String, dynamic>> questionTypes = [
      {
        'id': 'blank_space',
        'title': isAm ? "ባዶ ቦታ (Blank Space)" : "Blank Space (Fill in Blanks)",
        'subtitle': isAm
            ? "ሳይንሳዊ ቃላትንና ትርጓሜዎችን በመፃፍ የማስታወስ ችሎታዎን ይፈትሹ"
            : "Type accurate terms and definitions to test precise recall",
        'icon': Icons.space_bar_rounded,
        'color': const Color(0xFF9333EA),
      },
      {
        'id': 'true_false',
        'title':
            isAm ? "እውነት / ሐሰት (True or False)" : "True or False Questions",
        'subtitle': isAm
            ? "ፅንሰ-ሀሳቦችን በፍጥነት በማረጋገጥ ግንዛቤዎን ይገምግሙ"
            : "Quick conceptual validation to reinforce core syllabus principles",
        'icon': Icons.check_circle_outline_rounded,
        'color': const Color(0xFF059669),
      },
      {
        'id': 'multiple_choice',
        'title':
            isAm ? "ምርጫ ጥያቄዎች (Multiple Choice)" : "Multiple Choice Questions",
        'subtitle': isAm
            ? "ከቀረቡት አማራጮች ትክክለኛውን በመምረጥ ከነማብራሪያው ይማሩ"
            : "Standard 4-choice questions with complete step-by-step rationale",
        'icon': Icons.format_list_bulleted_rounded,
        'color': const Color(0xFF2563EB),
      },
      {
        'id': 'all',
        'title': isAm ? "ሁሉንም በአንድ ላይ (All Questions)" : "All Question Types",
        'subtitle': isAm
            ? "ሁሉንም ዓይነት ጥያቄዎች (ባዶ ቦታ፣ እውነት/ሐሰት፣ ምርጫ) በአንድ ላይ"
            : "Comprehensive mix of Blank Space, True/False, and MCQs",
        'icon': Icons.all_inclusive_rounded,
        'color': const Color(0xFF6366F1),
      },
    ];

    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return Material(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF2563EB).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            "Practice Mode • Unit $unitNumber",
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isAm ? "የጥያቄ ዓይነት ይምረጡ" : "Choose Question Format",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAm
                          ? "ለመለማመድ የሚፈልጉትን የጥያቄ ቅርጸት ይምረጡ"
                          : "Select which question type you want to focus on for this session",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: subTextColor,
                      ),
                    ),
                    const SizedBox(height: 18),
                    ...questionTypes.map((type) {
                      final Color col = type['color'] as Color;
                      final IconData ic = type['icon'] as IconData;
                      final String typeId = type['id'] as String;
                      final String title = type['title'] as String;
                      final String subtitle = type['subtitle'] as String;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: InkWell(
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onTypeSelected(typeId);
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                      .withValues(alpha: 0.5)
                                  : const Color(0xFFF8FAFC),
                              border:
                                  Border.all(color: borderColor, width: 1.5),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: col.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(ic, color: col, size: 22),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        subtitle,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                          color: subTextColor,
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  color: subTextColor.withValues(alpha: 0.6),
                                  size: 14,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class QuizResultDialog extends StatefulWidget {
  final int score;
  final int totalQuestions;
  final int percent;
  final bool isExam;
  final String? subject;
  final int grade;
  final int unit;
  final Color themeColor;
  final String languageCode;
  final bool isDark;
  final VoidCallback onReview;
  final VoidCallback onDone;
  final VoidCallback? onStartRandomQuiz;

  const QuizResultDialog({
    super.key,
    required this.score,
    required this.totalQuestions,
    required this.percent,
    required this.isExam,
    this.subject,
    required this.grade,
    required this.unit,
    required this.themeColor,
    required this.languageCode,
    required this.isDark,
    required this.onReview,
    required this.onDone,
    this.onStartRandomQuiz,
  });

  static Future<void> show(
    BuildContext context, {
    required int score,
    required int totalQuestions,
    int? percent,
    required bool isExam,
    String? subject,
    required int grade,
    int? unit,
    Color? themeColor,
    Color? subjectColor,
    String languageCode = 'en',
    bool? isDark,
    bool? isLight,
    VoidCallback? onReview,
    VoidCallback? onReviewAnswers,
    VoidCallback? onDone,
    VoidCallback? onStartRandomQuiz,
  }) {
    final int calculatedPercent = percent ??
        (totalQuestions > 0 ? (score / totalQuestions * 100).round() : 0);
    final Color effectiveThemeColor =
        subjectColor ?? themeColor ?? const Color(0xFF3B82F6);
    final bool effectiveIsDark = isDark ?? (isLight != null ? !isLight : false);
    final VoidCallback effectiveOnReview =
        onReviewAnswers ?? onReview ?? () => Navigator.of(context).pop();
    final VoidCallback effectiveOnDone = onDone ?? effectiveOnReview;
    final VoidCallback effectiveOnStartRandomQuiz = onStartRandomQuiz ?? () {};

    return showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'QuizResult',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (ctx, anim1, anim2) {
        return PopScope(
          canPop: false,
          child: QuizResultDialog(
            score: score,
            totalQuestions: totalQuestions,
            percent: calculatedPercent,
            isExam: isExam,
            subject: subject,
            grade: grade,
            unit: unit ?? 1,
            themeColor: effectiveThemeColor,
            languageCode: languageCode,
            isDark: effectiveIsDark,
            onReview: effectiveOnReview,
            onDone: effectiveOnDone,
            onStartRandomQuiz: effectiveOnStartRandomQuiz,
          ),
        );
      },
      transitionBuilder: (ctx, anim1, anim2, child) {
        final curved =
            CurvedAnimation(parent: anim1, curve: Curves.easeOutBack);
        return FadeTransition(
          opacity: CurvedAnimation(parent: anim1, curve: Curves.easeOut),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.15),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        );
      },
    );
  }

  @override
  State<QuizResultDialog> createState() => _QuizResultDialogState();
}

class _QuizResultDialogState extends State<QuizResultDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _trophyController;
  late Animation<double> _bounceAnimation;

  @override
  void initState() {
    super.initState();
    _trophyController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();

    _bounceAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _trophyController,
        curve: const Interval(0.0, 0.8, curve: Curves.elasticOut),
      ),
    );
  }

  @override
  void dispose() {
    _trophyController.dispose();
    super.dispose();
  }

  String _getPerformanceTitle(bool isEn) {
    if (widget.percent >= 90) {
      return isEn ? "Outstanding Mastery!" : "ድንቅ ውጤት!";
    } else if (widget.percent >= 70) {
      return isEn ? "Great Job! Keep It Up!" : "በጣም ጥሩ ውጤት!";
    } else if (widget.percent >= 50) {
      return isEn ? "Good Effort!" : "ጥሩ ጥረት!";
    } else {
      return isEn ? "Keep Practicing!" : "ተጨማሪ ልምምድ ያስፈልጋል!";
    }
  }

  Color _getBadgeColor() {
    if (widget.percent >= 85) return const Color(0xFFF59E0B);
    if (widget.percent >= 70) return const Color(0xFF10B981);
    if (widget.percent >= 50) return const Color(0xFF0284C7);
    return const Color(0xFFEF4444);
  }

  @override
  Widget build(BuildContext context) {
    final bool isEn = widget.languageCode == 'en';
    final bool isDark = widget.isDark;

    final Color cardBg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final Color sectionBg =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final Color borderCol =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color badgeCol = _getBadgeColor();

    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 440,
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: borderCol, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: badgeCol.withValues(alpha: isDark ? 0.25 : 0.12),
                blurRadius: 36,
                spreadRadius: 2,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: widget.themeColor
                              .withValues(alpha: isDark ? 0.2 : 0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: widget.themeColor.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.school_rounded,
                                size: 13, color: widget.themeColor),
                            const SizedBox(width: 5),
                            Text(
                              "Grade ${widget.grade} • Unit ${widget.unit}",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: widget.themeColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B),
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          Navigator.of(context).pop();
                          if (widget.isExam) {
                            widget.onReview();
                          } else {
                            widget.onDone();
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AnimatedBuilder(
                    animation: _bounceAnimation,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _bounceAnimation.value,
                        child: Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: badgeCol.withValues(alpha: 0.4),
                                    blurRadius: 28,
                                    spreadRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 86,
                              height: 86,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    badgeCol,
                                    badgeCol.withValues(alpha: 0.75),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.6),
                                  width: 2.5,
                                ),
                              ),
                              child: Icon(
                                widget.percent >= 70
                                    ? Icons.emoji_events_rounded
                                    : Icons.military_tech_rounded,
                                color: Colors.white,
                                size: 48,
                              ),
                            ),
                            Positioned(
                              top: -4,
                              left: -6,
                              child: Icon(
                                Icons.auto_awesome,
                                color: const Color(0xFFFBBF24),
                                size: 22,
                              ),
                            ),
                            Positioned(
                              bottom: -2,
                              right: -4,
                              child: Icon(
                                Icons.star_rounded,
                                color: const Color(0xFF38BDF8),
                                size: 22,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  Text(
                    widget.isExam
                        ? (isEn ? "Exam Completed!" : "ፈተናው ተጠናቋል!")
                        : (isEn ? "Quiz Completed!" : "ልምምዱ ተጠናቋል!"),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.3,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _getPerformanceTitle(isEn),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: badgeCol,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 16, horizontal: 14),
                    decoration: BoxDecoration(
                      color: sectionBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildMetricCol(
                          title: isEn ? "SCORE" : "ውጤት",
                          value: "${widget.score} / ${widget.totalQuestions}",
                          valueColor: titleColor,
                          icon: Icons.check_circle_outline_rounded,
                          subColor: subColor,
                        ),
                        Container(width: 1.2, height: 40, color: borderCol),
                        _buildMetricCol(
                          title: isEn ? "ACCURACY" : "ትክክለኛነት",
                          value: "${widget.percent}%",
                          valueColor: widget.percent >= 70
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444),
                          icon: Icons.pie_chart_outline_rounded,
                          subColor: subColor,
                        ),
                        Container(width: 1.2, height: 40, color: borderCol),
                        _buildMetricCol(
                          title: isEn ? "RESULT" : "ደረጃ",
                          value: widget.percent >= 50
                              ? (isEn ? "PASS" : "አልፏል")
                              : (isEn ? "REVIEW" : "ይድገሙ"),
                          valueColor: widget.percent >= 50
                              ? const Color(0xFF10B981)
                              : const Color(0xFFF59E0B),
                          icon: Icons.verified_rounded,
                          subColor: subColor,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isEn
                        ? "Tap Review Answers to see what you answered, the correct answer, and step-by-step explanations."
                        : "የመረጡትን መልስ፣ ትክክለኛውን መልስ እና ዝርዝር ማብራሪያ ለማየት 'መልሶችን ገምግም' የሚለውን ይጫኑ።",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                      color: subColor,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onReview();
                      },
                      icon: const Icon(
                        Icons.fact_check_rounded,
                        size: 18,
                      ),
                      label: Text(
                        isEn
                            ? "Review Answers & Explanations"
                            : "መልሶችን እና ውጤትን ገምግም",
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.themeColor,
                        foregroundColor: Colors.white,
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onDone();
                      },
                      icon: const Icon(Icons.check_circle_outline_rounded,
                          size: 18),
                      label: Text(
                        isEn ? "Done / Exit" : "ጨርስ / ውጣ",
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: titleColor,
                        side: BorderSide(color: borderCol, width: 1.4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMetricCol({
    required String title,
    required String value,
    required Color valueColor,
    required IconData icon,
    required Color subColor,
  }) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: subColor),
            const SizedBox(width: 4),
            Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: subColor,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
