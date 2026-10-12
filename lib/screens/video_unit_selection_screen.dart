import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../data/curriculum_units.dart';
import '../models/video_model.dart';
import '../services/subscription_service.dart';
import '../services/short_note_service.dart';
import '../widgets/locked_unit_paywall_dialog.dart';
import '../widgets/quiz_selection_dialogs.dart';
import 'video_lesson_screen.dart';
import 'pdf_viewer_screen.dart';
import 'quiz_screen.dart';

class VideoUnitSelectionScreen extends StatefulWidget {
  final int grade;
  final String subject;
  final Color subjectColor;
  final bool isDarkMode;
  final String languageCode;

  const VideoUnitSelectionScreen({
    super.key,
    required this.grade,
    required this.subject,
    required this.subjectColor,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  State<VideoUnitSelectionScreen> createState() =>
      _VideoUnitSelectionScreenState();
}

class _VideoUnitSelectionScreenState extends State<VideoUnitSelectionScreen> {
  bool _isGradeUnlocked = false;

  @override
  void initState() {
    super.initState();
    SubscriptionService.addListener(_onSubscriptionChanged);
    _checkSubscription();
  }

  @override
  void dispose() {
    SubscriptionService.removeListener(_onSubscriptionChanged);
    super.dispose();
  }

  void _onSubscriptionChanged() {
    if (mounted) {
      _checkSubscription();
    }
  }

  Future<void> _checkSubscription() async {
    final unlocked = await SubscriptionService.isGradeUnlocked(
      widget.grade,
      subject: widget.subject,
    );
    if (mounted) {
      setState(() {
        _isGradeUnlocked = unlocked;
      });
    }
  }

  List<Map<String, dynamic>> _getUnits() {
    final list = CurriculumUnits.getUnits(
      subjectId: widget.subject,
      grade: widget.grade,
    );
    if (list.isNotEmpty) return list;

    return List.generate(6, (index) {
      final uNum = index + 1;
      return {
        'id': '${widget.subject.toLowerCase()}_u$uNum',
        'grade': widget.grade,
        'enUnit': 'Unit $uNum: ${widget.subject} Fundamentals Part $uNum',
        'amUnit': 'ክፍል $uNum: የ${widget.subject} መሰረታዊ ትምህርቶች $uNum',
        'enDesc':
            'Core syllabus concepts, lecture breakdown, formulas and exercises.',
        'amDesc': 'የትምህርቱ ዋና ዋና ነጥቦች፣ ማብራሪያዎች እና የፈተና ጥያቄዎች።',
      };
    });
  }

  void _onVideoTap({
    required int unitNumber,
    required String unitTitle,
  }) {
    final bool isUnitFree = unitNumber <= 1;
    final bool isUnlocked = isUnitFree ||
        _isGradeUnlocked ||
        SubscriptionService.isVideoUnitAccessibleSync(
          widget.grade,
          unitNumber,
          subject: widget.subject,
        );

    if (!isUnlocked) {
      LockedUnitPaywallDialog.show(
        context,
        grade: widget.grade,
        subject: widget.subject,
        unitNumber: unitNumber,
        customTitle:
            'Grade ${widget.grade} ${widget.subject} - Unit $unitNumber',
        customSubtitle: widget.languageCode == 'am'
            ? 'ይህ የቪዲዮ ትምህርት የተቆለፈ ነው። ለመክፈት ከታች ካሉት አማራጮች አንዱን ይምረጡ፡'
            : 'This video lesson is locked. Select one of the options below to unlock and continue:',
        languageCode: widget.languageCode,
        isDarkMode: widget.isDarkMode,
        onUnlocked: () {
          _checkSubscription();
        },
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoLessonScreen(
            grade: widget.grade,
            subject: widget.subject,
            unitNumber: unitNumber,
            unitTitle: unitTitle,
            isDarkMode: widget.isDarkMode,
            languageCode: widget.languageCode,
          ),
        ),
      );
    }
  }

  void _openShortNote(int unitNumber, String unitTitle) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(
          pdfUrl: '',
          title: '${widget.subject} - Unit $unitNumber Short Note',
          subject: widget.subject,
          grade: widget.grade,
          unitNumber: unitNumber,
        ),
      ),
    );
  }

  void _openQuiz(int unitNumber, String unitTitle) {
    QuizSelectionDialogs.showModeSelectionModal(
      context: context,
      grade: widget.grade,
      subject: widget.subject,
      unitNumber: unitNumber,
      unitTitle: unitTitle,
      onModeChosen: (mode) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => QuizScreen(
              grade: widget.grade,
              subject: widget.subject,
              unit: unitNumber,
              mode: mode,
              initialQuestionType: 'all',
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isEn = widget.languageCode == 'en';
    final bool isLight = !widget.isDarkMode;

    final Color bgColor =
        isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    final units = _getUnits();

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: isEn ? 'Back to Subjects' : 'ወደ ትምህርቶች ተመለስ',
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isEn
                  ? 'Grade ${widget.grade} • ${widget.subject}'
                  : '${widget.grade}ኛ ክፍል • ${widget.subject}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
            Text(
              isEn
                  ? 'Units & curriculum study options'
                  : 'ምዕራፎች፣ ቪዲዮዎች፣ አጫጭር ማስታወሻዎች እና ጥያቄዎች',
              style: TextStyle(
                fontSize: 11.5,
                color: subColor,
              ),
            ),
          ],
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          children: [
            ...units.asMap().entries.map((entry) {
              final int index = entry.key;
              final unit = entry.value;
              final int unitNumber = index + 1;

              final String unitTitle = isEn
                  ? (unit['enUnit'] as String? ?? 'Unit $unitNumber')
                  : (unit['amUnit'] as String? ?? 'ክፍል $unitNumber');
              final String unitDesc = isEn
                  ? (unit['enDesc'] as String? ?? '')
                  : (unit['amDesc'] as String? ?? '');

              final bool isUnitFree = unitNumber <= 1;
              final bool isUnlocked = isUnitFree ||
                  _isGradeUnlocked ||
                  SubscriptionService.isVideoUnitAccessibleSync(
                    widget.grade,
                    unitNumber,
                    subject: widget.subject,
                  );

              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: !isUnlocked
                        ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
                        : borderColor,
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row: Unit Number badge, Access status, and Unit number
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: widget.subjectColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isEn ? 'Unit $unitNumber' : 'ምዕራፍ $unitNumber',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: widget.subjectColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: isUnitFree
                                  ? const Color(0xFF10B981).withValues(alpha: 0.14)
                                  : (isUnlocked
                                      ? const Color(0xFF0084FF).withValues(alpha: 0.14)
                                      : const Color(0xFFF59E0B).withValues(alpha: 0.14)),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isUnitFree
                                      ? Icons.check_circle_rounded
                                      : (isUnlocked
                                          ? Icons.lock_open_rounded
                                          : Icons.lock_rounded),
                                  size: 12,
                                  color: isUnitFree
                                      ? const Color(0xFF10B981)
                                      : (isUnlocked
                                          ? const Color(0xFF0084FF)
                                          : const Color(0xFFD97706)),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isUnitFree
                                      ? (isEn ? 'FREE' : 'ነጻ')
                                      : (isUnlocked
                                          ? (isEn ? 'UNLOCKED' : 'ክፍት')
                                          : (isEn ? 'LOCKED' : 'ዝግ')),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    color: isUnitFree
                                        ? const Color(0xFF10B981)
                                        : (isUnlocked
                                            ? const Color(0xFF0084FF)
                                            : const Color(0xFFD97706)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Unit Title
                      Text(
                        unitTitle,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w900,
                          color: textColor,
                          letterSpacing: -0.2,
                        ),
                      ),

                      if (unitDesc.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          unitDesc,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: subColor,
                            height: 1.4,
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Beautiful Action Buttons: Video Lessons + Short Note + Quiz
                      Row(
                        children: [
                          // 1. Video Lessons Button (Primary with Gradient)
                          Expanded(
                            flex: 3,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: !isUnlocked
                                      ? [
                                          const Color(0xFFD97706),
                                          const Color(0xFFB45309),
                                        ]
                                      : [
                                          widget.subjectColor,
                                          widget.subjectColor.withValues(alpha: 0.82),
                                        ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: (!isUnlocked
                                            ? const Color(0xFFD97706)
                                            : widget.subjectColor)
                                        .withValues(alpha: 0.35),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => _onVideoTap(
                                    unitNumber: unitNumber,
                                    unitTitle: unitTitle,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                      horizontal: 10,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          !isUnlocked
                                              ? Icons.lock_open_rounded
                                              : Icons.play_circle_fill_rounded,
                                          size: 17,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            !isUnlocked
                                                ? (isEn ? 'Unlock' : 'ክፈት')
                                                : (isEn ? 'Videos' : 'ቪዲዮዎች'),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w900,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // 2. Short Note Button
                          Expanded(
                            flex: 3,
                            child: OutlinedButton.icon(
                              onPressed: () => _openShortNote(unitNumber, unitTitle),
                              icon: const Icon(
                                Icons.description_rounded,
                                size: 16,
                                color: Color(0xFF2563EB),
                              ),
                              label: Text(
                                isEn ? 'Short Note' : 'ማስታወሻ',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF2563EB),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                  color: const Color(0xFF2563EB).withValues(alpha: 0.4),
                                  width: 1.2,
                                ),
                                backgroundColor: const Color(0xFF2563EB).withValues(
                                  alpha: isLight ? 0.06 : 0.12,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // 3. Quiz Button
                          Expanded(
                            flex: 2,
                            child: OutlinedButton.icon(
                              onPressed: () => _openQuiz(unitNumber, unitTitle),
                              icon: const Icon(
                                Icons.quiz_rounded,
                                size: 16,
                                color: Color(0xFF10B981),
                              ),
                              label: Text(
                                isEn ? 'Quiz' : 'ጥያቄ',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF10B981),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.4),
                                  width: 1.2,
                                ),
                                backgroundColor: const Color(0xFF10B981).withValues(
                                  alpha: isLight ? 0.06 : 0.12,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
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
            }),
          ],
        ),
      ),
    );
  }
}
