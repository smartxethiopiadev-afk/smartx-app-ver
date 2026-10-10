// ignore_for_file: deprecated_member_use, unused_local_variable
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import '../screens/how_to_start_screen.dart';

/// 16:9 Editorial Cover Card Widget for "How to Start" (እንዴት ልጀምር?)
/// Operates as an editorial cover card: no intrusive play icon in-feed.
/// Features clean typography, title, description preview, offline layout lock,
/// and a prominent "ቀጥል / Continue" button navigating to `HowToStartScreen`.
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

    final Color cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final String displayTitle = (video?.title != null && video!.title.isNotEmpty)
        ? video!.title
        : (isAm
            ? 'መተግበሪያውን እንዴት መጠቀም እንዳለብን የተሟላ መመሪያ'
            : 'How to Use Smart Learn Platform Complete Guide');

    final String displayDesc = (video?.description != null && video!.description!.isNotEmpty)
        ? video!.description!
        : (isAm
            ? 'የክፍል መምረጫ፣ የፈተና እና ጥያቄዎች አሰራር፣ አጫጭር ማስታወሻዎችን ማውረድ እና ያለ ኢንተርኔት መጠቀም'
            : 'Explore class selection, timed tests, offline PDF notes, and personalized study tracking');

    final String durationLabel = video?.durationText ?? (isAm ? '8 ደቂቃ' : '8 mins');
    final String thumbUrl = video?.thumbnailUrl ?? '';

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18.0),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Strict 16:9 Cover Thumbnail Card (Zero In-Feed Play Icon)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Dynamic Database Thumbnail or Offline Gradient Art
                    thumbUrl.isNotEmpty
                        ? Image.network(
                            thumbUrl,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            errorBuilder: (_, __, ___) => _buildOfflineCoverArt(isAm),
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return _buildOfflineCoverArt(isAm);
                            },
                          )
                        : _buildOfflineCoverArt(isAm),

                    // Atmospheric Scrim Gradient for text contrast
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.black54,
                            Colors.transparent,
                            Colors.black87,
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),

                    // Top Left: Category Badge & Duration
                    Positioned(
                      top: 10,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.school_rounded, color: Colors.white, size: 12),
                            const SizedBox(width: 5),
                            Text(
                              isAm ? 'የአጠቃቀም መመሪያ' : 'App Guide',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Top Right: Duration Pill
                    Positioned(
                      top: 10,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          durationLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                    // Bottom Overlay: Title Banner inside the 16:9 Cover
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            displayTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              height: 1.25,
                              shadows: const [
                                Shadow(color: Colors.black87, blurRadius: 6),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Metadata & Prominent Continue Button Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Description preview
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayDesc,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: textSecondary,
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Beautiful "ቀጥል / Continue" Button
                    ElevatedButton(
                      onPressed: () {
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
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isAm ? 'ቀጥል' : 'Continue',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_rounded, size: 14),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// High-fidelity offline fallback cover art: Ethiopian curriculum gradient branding
  Widget _buildOfflineCoverArt(bool isAm) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF0D2353),
            Color(0xFF0284C7),
            Color(0xFF0369A1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          // Geometric artistic pattern
          Positioned(
            right: -20,
            bottom: -20,
            child: Icon(
              Icons.auto_stories_rounded,
              color: Colors.white.withValues(alpha: 0.1),
              size: 150,
            ),
          ),
          Positioned(
            top: 24,
            left: 20,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Text(
                  isAm ? 'ስማርት ለርን ኢትዮጵያን' : 'Smart Learn Ethiopian',
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
