// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import '../screens/how_to_start_screen.dart';

/// Dedicated Hero Action Button Banner for "How to Start" (እንዴት ልጀምር?)
/// Does NOT take up bulky video player space on the Home screen.
/// Features clean typography, guide preview, duration, and a prominent action button
/// navigating to the standalone `HowToStartScreen`.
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

  /// Navigates directly to the standalone `HowToStartScreen` (never a popup dialog)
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
    final bool isDark = isDarkMode;
    final bool isAm = languageCode == 'am';

    final String displayTitle = (video?.title != null && video!.title.isNotEmpty)
        ? video!.title
        : (isAm
            ? 'እንዴት ልጀምር? (How to Start)'
            : 'How to Start Guide');

    final String displayDesc = (video?.description != null && video!.description!.isNotEmpty)
        ? video!.description!
        : (isAm
            ? 'የክፍል መምረጫ፣ የፈተና እና ጥያቄዎች አሰራር፣ ኖቶችን እና ቪዲዮዎችን ያለ ኢንተርኔት መጠቀም'
            : 'Class navigation, timed matric tests, offline PDF notes, and video lessons');

    final String durationLabel = video?.durationText ?? (isAm ? '8 ደቂቃ' : '8 mins');

    // The user strictly requested: White color background for How to Start button
    const Color cardBg = Colors.white;
    const Color textColor = Color(0xFF0F172A);
    const Color subTextColor = Color(0xFF475569);
    const Color borderColor = Color(0xFFE2E8F0);
    const Color accentColor = Color(0xFF0284C7);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18.0),
        border: Border.all(
          color: borderColor,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 13.0),
            child: Row(
              children: [
                // Left Icon Badge with vibrant gradient & play icon
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),

                // Center Title & Subtitle Preview
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              isAm ? 'የመተግበሪያ መመሪያ' : 'APP GUIDE',
                              style: const TextStyle(
                                color: accentColor,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            durationLabel,
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        displayTitle,
                        style: GoogleFonts.plusJakartaSans(
                          color: textColor,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        displayDesc,
                        style: const TextStyle(
                          color: subTextColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Right Prominent Action Button in Crisp Primary Style
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isAm ? 'መመሪያውን እይ' : 'Watch',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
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
