import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Lightweight replacement for the old in-app YouTube player.
///
/// Lessons now stream from Hugging Face (video_player + chewie). If a record
/// still carries a YouTube id, this card opens it in the YouTube app/browser,
/// so the heavy `youtube_player_flutter` (+ its WebView plugin) is not needed.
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

  static final RegExp _idPattern = RegExp(
    r'(?:youtube(?:-nocookie)?\.com/(?:watch\?(?:.*&)?v=|embed/|v/|shorts/|live/)|youtu\.be/)([a-zA-Z0-9_-]{11})',
  );

  String get _cleanId {
    final raw = videoId.trim();
    if (raw.length == 11 && !raw.contains('/')) return raw;
    return _idPattern.firstMatch(raw)?.group(1) ?? raw;
  }

  Future<void> _open(BuildContext context) async {
    final uri = Uri.parse('https://www.youtube.com/watch?v=$_cleanId');
    bool ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[YoutubeEmbedPlayer] launch notice: $e');
    }
    if (!ok && context.mounted) {
      final isAm = languageCode == 'am';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isAm
              ? 'ቪዲዮውን መክፈት አልተቻለም'
              : 'Could not open this video'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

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
                  const Icon(Icons.smart_display_rounded,
                      color: Color(0xFFEF4444), size: 52),
                  if (title.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () => _open(context),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(
                      isAm ? 'በ YouTube ክፈት' : 'Open on YouTube',
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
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
