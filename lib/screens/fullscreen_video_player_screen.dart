import '../services/screen_security_service.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';

/// Full-screen video player supporting both an existing VideoPlayerController
/// and direct video URLs (remote streaming or local offline files).
class FullscreenVideoPlayerScreen extends StatefulWidget {
  final VideoPlayerController? controller;
  final String? videoUrl;
  final String title;
  final String? subtitle;
  final bool isDarkMode;
  final String languageCode;

  const FullscreenVideoPlayerScreen({
    super.key,
    this.controller,
    this.videoUrl,
    required this.title,
    this.subtitle,
    required this.isDarkMode,
    required this.languageCode,
  });

  static Future<void> open(
    BuildContext context, {
    VideoPlayerController? controller,
    String? videoUrl,
    required String title,
    String? subtitle,
    required bool isDarkMode,
    required String languageCode,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FullscreenVideoPlayerScreen(
          controller: controller,
          videoUrl: videoUrl,
          title: title,
          subtitle: subtitle,
          isDarkMode: isDarkMode,
          languageCode: languageCode,
        ),
      ),
    );
  }

  @override
  State<FullscreenVideoPlayerScreen> createState() =>
      _FullscreenVideoPlayerScreenState();
}

class _FullscreenVideoPlayerScreenState
    extends State<FullscreenVideoPlayerScreen> {
  VideoPlayerController? _controller;
  bool _ownsController = false;
  bool _isInitialized = false;
  bool _hasError = false;
  String _errorMessage = '';
  bool _showControls = true;
  Timer? _hideControlsTimer;
  double _playbackSpeed = 1.0;
  final List<double> _speeds = [0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    ScreenSecurityService.enable(); // no screenshots while video plays
    // Allow landscape orientation during fullscreen playback
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
    ]);
    _initPlayer();
  }

  @override
  void dispose() {
    ScreenSecurityService.disable();
    _hideControlsTimer?.cancel();
    if (_ownsController) {
      _controller?.dispose();
    }
    // Restore orientation
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    super.dispose();
  }

  Future<void> _initPlayer() async {
    if (widget.controller != null && widget.controller!.value.isInitialized) {
      _controller = widget.controller;
      _ownsController = false;
      setState(() {
        _isInitialized = true;
      });
      _startHideTimer();
      return;
    }

    final url = widget.videoUrl?.trim() ?? '';
    if (url.isEmpty) {
      setState(() {
        _hasError = true;
        _errorMessage = widget.languageCode == 'am'
            ? 'ቪዲዮው አልተገኘም'
            : 'Video URL not found';
      });
      return;
    }

    VideoPlayerController? pendingController;
    try {
      if (!kIsWeb && (url.startsWith('/') || !url.startsWith('http'))) {
        pendingController = VideoPlayerController.file(File(url));
      } else {
        pendingController = VideoPlayerController.networkUrl(Uri.parse(url));
      }
      _controller = pendingController;
      _ownsController = true;

      await pendingController.initialize().timeout(const Duration(seconds: 12));
      if (!mounted) {
        await pendingController.dispose();
        return;
      }
      await pendingController.play();
      setState(() {
        _isInitialized = true;
      });
      _startHideTimer();
    } catch (e) {
      try {
        await pendingController?.dispose();
      } catch (_) {}
      if (_controller == pendingController) {
        _controller = null;
      }
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = e.toString();
        });
      }
    }
  }

  void _startHideTimer() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && (_controller?.value.isPlaying ?? false)) {
        setState(() {
          _showControls = false;
        });
      }
    });
  }

  void _togglePlayPause() {
    if (_controller == null || !_isInitialized) return;
    setState(() {
      if (_controller!.value.isPlaying) {
        _controller!.pause();
        _showControls = true;
        _hideControlsTimer?.cancel();
      } else {
        _controller!.play();
        _startHideTimer();
      }
    });
  }

  void _cycleSpeed() {
    if (_controller == null) return;
    final currentIndex = _speeds.indexOf(_playbackSpeed);
    final nextIndex = (currentIndex + 1) % _speeds.length;
    final newSpeed = _speeds[nextIndex];
    _controller!.setPlaybackSpeed(newSpeed);
    setState(() {
      _playbackSpeed = newSpeed;
    });
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Video Surface
            if (_isInitialized && _controller != null)
              Center(
                child: AspectRatio(
                  aspectRatio: _controller!.value.aspectRatio > 0
                      ? _controller!.value.aspectRatio
                      : 16 / 9,
                  child: VideoPlayer(_controller!),
                ),
              )
            else if (_hasError)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          color: Colors.redAccent, size: 48),
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage,
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back),
                        label: Text(widget.languageCode == 'am' ? 'ተመለስ' : 'Back'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF006837),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF10B981),
                ),
              ),

            // Tap Overlay
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() {
                  _showControls = !_showControls;
                  if (_showControls) _startHideTimer();
                });
              },
              child: const SizedBox.expand(),
            ),

            // Controls Overlay
            if (_showControls && _isInitialized && _controller != null)
              Container(
                color: Colors.black45,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Top App Bar
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back, color: Colors.white),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.title,
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (widget.subtitle != null &&
                                    widget.subtitle!.isNotEmpty)
                                  Text(
                                    widget.subtitle!,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _cycleSpeed,
                            child: Text(
                              '${_playbackSpeed}x',
                              style: GoogleFonts.plusJakartaSans(
                                color: const Color(0xFF34D399),
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Middle Play/Pause button
                    IconButton(
                      iconSize: 56,
                      icon: Icon(
                        _controller!.value.isPlaying
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_filled_rounded,
                        color: Colors.white,
                      ),
                      onPressed: _togglePlayPause,
                    ),

                    // Bottom Seekbar & Timing
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      child: ValueListenableBuilder<VideoPlayerValue>(
                        valueListenable: _controller!,
                        builder: (context, value, _) {
                          final position = value.position;
                          final duration = value.duration;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              VideoProgressIndicator(
                                _controller!,
                                allowScrubbing: true,
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                colors: const VideoProgressColors(
                                  playedColor: Color(0xFF10B981),
                                  bufferedColor: Colors.white24,
                                  backgroundColor: Colors.white12,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _formatDuration(position),
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 11),
                                  ),
                                  Text(
                                    _formatDuration(duration),
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 11),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
