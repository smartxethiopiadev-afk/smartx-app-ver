// ignore_for_file: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import '../screens/how_to_start_screen.dart';

/// Clean "How to Start" (እንዴት ልጀምር?) Action Box for Home Screen.
class HowToStartBanner extends StatelessWidget {
  final VideoModel? video;
  final bool isDarkMode;
  final String languageCode;
  final Function(int grade)? onGradeSelected;
  final VoidCallback? onContinuePressed;

  const HowToStartBanner({
    super.key,
    this.video,
    required this.isDarkMode,
    required this.languageCode,
    this.onGradeSelected,
    this.onContinuePressed,
  });

  static void openTutorialScreen(
    BuildContext context, {
    VideoModel? video,
    required bool isDarkMode,
    required String languageCode,
    String category = 'how_to_start',
  }) {
    HowToStartScreen.open(
      context,
      video: video,
      isDarkMode: isDarkMode,
      languageCode: languageCode,
      initialCategory: category,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = languageCode == 'am';

    final String displayTitle = isAm ? 'እንዴት ልጀምር?' : 'How to Start';
    final String displayDesc = isAm
        ? 'የክፍል፣ የፈተና፣ ኖቶች እና የጥናት አጠቃቀም መመሪያ'
        : 'Quick guide for lessons, quizzes & offline study';
    final String buttonLabel = isAm ? 'ይጀምሩ' : 'Start';

    final Color cardBg = isDarkMode ? const Color(0xFF1E293B) : Colors.white;
    final Color textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final Color subTextColor =
        isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color borderColor =
        isDarkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    const Color brandColor = Color(0xFF0284C7);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6.0),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(
          color: borderColor,
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDarkMode ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (onContinuePressed != null) {
              onContinuePressed!();
            } else {
              openTutorialScreen(
                context,
                video: video,
                isDarkMode: isDarkMode,
                languageCode: languageCode,
                category: video?.videoType ?? 'how_to_start',
              );
            }
          },
          borderRadius: BorderRadius.circular(14.0),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDarkMode
                        ? brandColor.withValues(alpha: 0.18)
                        : const Color(0xFFF0F9FF),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: brandColor.withValues(alpha: 0.25),
                      width: 1.0,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.explore_rounded,
                      color: brandColor,
                      size: 23,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        displayTitle,
                        style: isAm
                            ? GoogleFonts.notoSansEthiopic(
                                color: textColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              )
                            : GoogleFonts.plusJakartaSans(
                                color: textColor,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        displayDesc,
                        style: isAm
                            ? GoogleFonts.notoSansEthiopic(
                                color: subTextColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              )
                            : GoogleFonts.plusJakartaSans(
                                color: subTextColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: brandColor,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        buttonLabel,
                        style: isAm
                            ? GoogleFonts.notoSansEthiopic(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              )
                            : GoogleFonts.plusJakartaSans(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 13,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable animated 3D Center-Aligned Bento Subject Card.
class InteractiveSubjectCard extends StatefulWidget {
  final String amTitle;
  final String enTitle;
  final Color color;
  final Widget illustration;
  final bool isLight;
  final Color gradeColor;
  final String languageCode;
  final int grade;
  final String btnText;
  final VoidCallback onTap;

  const InteractiveSubjectCard({
    super.key,
    required this.amTitle,
    required this.enTitle,
    required this.color,
    required this.illustration,
    required this.isLight,
    required this.gradeColor,
    required this.languageCode,
    required this.grade,
    required this.btnText,
    required this.onTap,
  });

  @override
  State<InteractiveSubjectCard> createState() => _InteractiveSubjectCardState();
}

class _InteractiveSubjectCardState extends State<InteractiveSubjectCard>
    with SingleTickerProviderStateMixin {
  double _tiltX = 0.0;
  double _tiltY = 0.0;
  double _scale = 1.0;
  late AnimationController _levitateController;

  @override
  void initState() {
    super.initState();
    _levitateController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _levitateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _levitateController,
      builder: (context, child) {
        final double pulse = _levitateController.value;
        final double floatOffsetY = (pulse - 0.5) * 5.0;
        final double autoTilt = (pulse - 0.5) * 0.015;

        return Listener(
          onPointerDown: (event) {
            final RenderBox? box = context.findRenderObject() as RenderBox?;
            if (box == null) return;
            final Offset localPos = box.globalToLocal(event.position);
            final double midX = box.size.width / 2;
            final double midY = box.size.height / 2;
            setState(() {
              _scale = 0.94;
              _tiltY = ((localPos.dx - midX) / midX) * 0.08;
              _tiltX = -((localPos.dy - midY) / midY) * 0.08;
            });
          },
          onPointerMove: (event) {
            final RenderBox? box = context.findRenderObject() as RenderBox?;
            if (box == null) return;
            final Offset localPos = box.globalToLocal(event.position);
            final double midX = box.size.width / 2;
            final double midY = box.size.height / 2;
            setState(() {
              _tiltY = ((localPos.dx - midX) / midX) * 0.08;
              _tiltX = -((localPos.dy - midY) / midY) * 0.08;
            });
          },
          onPointerUp: (event) {
            setState(() {
              _scale = 1.0;
              _tiltX = 0.0;
              _tiltY = 0.0;
            });
          },
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..translate(0.0, floatOffsetY)
                ..scale(_scale)
                ..rotateX(_tiltX)
                ..rotateY(_tiltY + autoTilt),
              transformAlignment: Alignment.center,
              decoration: BoxDecoration(
                color: widget.isLight ? Colors.white : const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(24.0),
                border: Border.all(
                  color: widget.isLight
                      ? const Color(0xFFF1F5F9)
                      : const Color(0xFF334155),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black
                        .withValues(alpha: widget.isLight ? 0.03 : 0.15),
                    blurRadius: 18.0,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.only(top: 16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            height: 42.0,
                            width: 42.0,
                            padding: const EdgeInsets.all(7.0),
                            decoration: BoxDecoration(
                              color: widget.color.withValues(alpha: 0.08),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: SizedBox(
                                width: 24.0,
                                height: 24.0,
                                child: FittedBox(
                                  fit: BoxFit.contain,
                                  child: widget.illustration,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10.0),
                          Text(
                            widget.languageCode == 'en'
                                ? widget.enTitle
                                : widget.amTitle,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.0,
                              fontWeight: FontWeight.w900,
                              color: widget.isLight
                                  ? const Color(0xFF0F172A)
                                  : Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3.0),
                          Text(
                            widget.languageCode == 'en'
                                ? 'Grade ${widget.grade}'
                                : 'ክፍል ${widget.grade}',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: widget.isLight
                                  ? const Color(0xFF64748B)
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8.0),
                    Padding(
                      padding: const EdgeInsets.only(
                          left: 8.0, right: 8.0, bottom: 14.0, top: 4.0),
                      child: Container(
                        width: double.infinity,
                        height: 36.0,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFF48CEAD),
                              widget.color,
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(30.0),
                          boxShadow: [
                            BoxShadow(
                              color: widget.color.withValues(alpha: 0.24),
                              blurRadius: 8.0,
                              offset: const Offset(0, 3),
                            )
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              widget.btnText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(width: 4.0),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white,
                              size: 13.0,
                            ),
                          ],
                        ),
                      ),
                    ),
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
