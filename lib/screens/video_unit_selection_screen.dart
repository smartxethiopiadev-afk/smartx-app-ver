import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../data/curriculum_units.dart';
import '../models/video_model.dart';
import '../services/subscription_service.dart';
import '../widgets/locked_unit_paywall_dialog.dart';
import 'video_lesson_screen.dart';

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

  void _onUnitTap({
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
    final String subjectCoverUrl =
        VideoModel.defaultCoverForSubject(widget.subject);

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
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            Text(
              isEn
                  ? 'Tap any 16:9 cover banner or Continue to open Video Parts'
                  : 'የቪዲዮ ክፍሎችን ለመክፈት 16:9 ከቨሩን ወይም ቀጥል የሚለውን ይጫኑ',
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
          padding: const EdgeInsets.all(16),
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
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: !isUnlocked
                        ? const Color(0xFFF59E0B).withValues(alpha: 0.4)
                        : borderColor,
                    width: 1.2,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. PURE 16:9 FULL COVER THUMBNAIL (NO INNER SHADOW OR GRADIENT)
                    GestureDetector(
                      onTap: () => _onUnitTap(
                        unitNumber: unitNumber,
                        unitTitle: unitTitle,
                      ),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: subjectCoverUrl.isNotEmpty
                            ? Image.network(
                                subjectCoverUrl,
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return Container(
                                    color: widget.subjectColor.withValues(alpha: 0.15),
                                    alignment: Alignment.center,
                                    child: const CircularProgressIndicator(strokeWidth: 2.2),
                                  );
                                },
                                errorBuilder: (_, __, ___) => Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [widget.subjectColor, widget.subjectColor.withValues(alpha: 0.8)],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.school_rounded, color: Colors.white, size: 36),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${widget.subject} • Unit $unitNumber',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [widget.subjectColor, widget.subjectColor.withValues(alpha: 0.8)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.school_rounded, color: Colors.white, size: 36),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${widget.subject} • Unit $unitNumber',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ),

                    // 2. Clean Unit Footer + Continue Button
                    Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: widget.subjectColor
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isEn ? 'Unit $unitNumber' : 'ምዕራፍ $unitNumber',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: widget.subjectColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isUnitFree
                                      ? const Color(0xFF10B981)
                                          .withValues(alpha: 0.14)
                                      : (isUnlocked
                                          ? const Color(0xFF0084FF)
                                              .withValues(alpha: 0.14)
                                          : const Color(0xFFF59E0B)
                                              .withValues(alpha: 0.14)),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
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
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            unitTitle,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                            ),
                          ),
                          if (unitDesc.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              unitDesc,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: subColor,
                                height: 1.35,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _onUnitTap(
                                unitNumber: unitNumber,
                                unitTitle: unitTitle,
                              ),
                              icon: Icon(
                                !isUnlocked
                                    ? Icons.lock_open_rounded
                                    : Icons.play_circle_fill_rounded,
                                size: 19,
                              ),
                              label: Text(
                                !isUnlocked
                                    ? (isEn ? 'Unlock Unit' : 'ምዕራፉን ይክፈቱ')
                                    : (isEn
                                        ? 'Continue to Video Parts'
                                        : 'ወደ ቪዲዮ ክፍሎች ቀጥል (Continue)'),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: !isUnlocked
                                    ? const Color(0xFFD97706)
                                    : widget.subjectColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
