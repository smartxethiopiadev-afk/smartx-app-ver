import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Placeholder shown only when a lesson has NO direct (Hugging Face / file)
/// link and only a legacy YouTube id. Lessons play inside the app from their
/// direct link, so this widget never opens YouTube or any external app.
class YoutubeEmbedPlayer extends StatelessWidget {
  final String videoId;
  final String title;
  final bool autoPlay;
  final String languageCode;
  final VoidCallback? onClose;
  final bool isFullscreen;
  final VoidCallback? onToggleFullscreen;

  const YoutubeEmbedPlayer({
    super.key,
    required this.videoId,
    this.title = '',
    this.autoPlay = true,
    this.languageCode = 'am',
    this.onClose,
    this.isFullscreen = false,
    this.onToggleFullscreen,
  });

  @override
  Widget build(BuildContext context) {
    final bool isAm = languageCode == 'am';
    return Container(
      color: const Color(0xFF0B1120),
      width: double.infinity,
      child: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.hourglass_top_rounded,
                      color: Color(0xFF38BDF8), size: 44),
                  const SizedBox(height: 10),
                  Text(
                    isAm
                        ? 'ይህ ቪዲዮ በቅርቡ ይለቀቃል'
                        : 'This video will be available soon',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (onToggleFullscreen != null)
            Positioned(
              top: 6,
              right: 6,
              child: IconButton(
                onPressed: onToggleFullscreen,
                icon: Icon(
                  isFullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  color: Colors.white,
                ),
              ),
            ),
          if (onClose != null)
            Positioned(
              top: 6,
              left: 6,
              child: IconButton(
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}
