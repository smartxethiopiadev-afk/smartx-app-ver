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
    final String effectiveThumb = (video?.customThumbnailUrl != null && video!.customThumbnailUrl!.isNotEmpty)
        ? video!.customThumbnailUrl!
        : (video?.coverImageUrl != null && video!.coverImageUrl!.isNotEmpty)
            ? video!.coverImageUrl!
            : 'https://images.unsplash.com/photo-1516321318423-f06f85e504b3?q=80&w=600&auto=format&fit=crop';

    // The user strictly requested: White color background for How to Start button
    final Color cardBg = isDarkMode ? const Color(0xFF1E293B) : Colors.white;
    final Color textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final Color subTextColor = isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF475569);
    final Color borderColor = isDarkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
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
            color: Colors.black.withValues(alpha: isDarkMode ? 0.2 : 0.06),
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
                // Real Educational Video Thumbnail with Play Badge Overlay
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 58,
                    height: 58,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          effectiveThumb,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                        // Dark tint & gleaming play button on top of real image
                        Container(
                          color: Colors.black.withValues(alpha: 0.28),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0284C7).withValues(alpha: 0.95),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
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
                        style: TextStyle(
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
