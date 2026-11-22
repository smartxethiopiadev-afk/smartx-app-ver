// ignore_for_file: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import '../screens/how_to_start_screen.dart';

/// Clean "How to Start" (እንዴት ልጀምር?) Action Box for Home Screen.
/// Designed as a normal white box with single-language text,
/// without video/play icon and without 5-minute duration badge.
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

  /// Navigates directly to the standalone `HowToStartScreen`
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

    // Single language content (no mixed English/Amharic parentheses)
    final String displayTitle = isAm ? 'እንዴት ልጀምር?' : 'How to Start';
    final String displayDesc = isAm
        ? 'የክፍል፣ የፈተና፣ ኖቶች እና የጥናት አጠቃቀም መመሪያ'
        : 'Quick guide for lessons, quizzes & offline study';
    final String buttonLabel = isAm ? 'ይጀምሩ' : 'Start';

    // Normal clean white box styling
    final Color cardBg = isDarkMode ? const Color(0xFF1E293B) : Colors.white;
    final Color textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final Color subTextColor = isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color borderColor = isDarkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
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
            padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
            child: Row(
              children: [
                // Clean Guide Icon Box (No video play icon, no video thumbnail)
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

                // Single Language Title & Description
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

                // Clean Action Button
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
