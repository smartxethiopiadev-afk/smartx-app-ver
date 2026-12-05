import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

class YoutubeEmbedPlayer extends StatefulWidget {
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
  State<YoutubeEmbedPlayer> createState() => _YoutubeEmbedPlayerState();
}

class _YoutubeEmbedPlayerState extends State<YoutubeEmbedPlayer> {
  YoutubePlayerController? _controller;
  bool _isReady = false;
  bool _hasError = false;
  bool _isMuted = false;
  int _errorCode = 0;

  String get _safeVideoId {
    final raw = widget.videoId.trim();
    if (raw.isEmpty) return '';
    final converted = YoutubePlayer.convertUrlToId(raw);
    if (converted != null && converted.isNotEmpty) {
      return converted;
    }
    if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(raw)) {
      return raw;
    }
    return '';
  }

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  @override
  void didUpdateWidget(covariant YoutubeEmbedPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      _reinitPlayer();
    }
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  void _disposeController() {
    _controller?.removeListener(_onControllerUpdate);
    _controller?.dispose();
    _controller = null;
  }

  void _initPlayer() {
    final id = _safeVideoId;
    if (kIsWeb || id.isEmpty) {
      _hasError = true;
      _isReady = false;
      return;
    }

    _controller = YoutubePlayerController(
      initialVideoId: id,
      flags: YoutubePlayerFlags(
        autoPlay: widget.autoPlay,
        mute: false,
        enableCaption: true,
        useHybridComposition: true,
        controlsVisibleAtStart: true,
        hideControls: false,
        disableDragSeek: false,
        loop: false,
        forceHD: false,
        showLiveFullscreenButton: false,
      ),
    )..addListener(_onControllerUpdate);
  }

  void _reinitPlayer() {
    final newId = _safeVideoId;
    if (newId.isEmpty || kIsWeb) {
      setState(() {
        _hasError = true;
        _isReady = false;
      });
      return;
    }

    if (_controller != null && !_hasError) {
      setState(() {
        _hasError = false;
        _errorCode = 0;
        _isMuted = false;
      });
      _controller!.load(newId);
    } else {
      _disposeController();
      setState(() {
        _hasError = false;
        _isReady = false;
        _isMuted = false;
        _errorCode = 0;
      });
      _initPlayer();
    }
  }

  void _onControllerUpdate() {
    final ctrl = _controller;
    if (!mounted || ctrl == null) return;
    final val = ctrl.value;

    final bool nextReady = val.isReady;
    final bool nextError = val.hasError;
    final int nextCode = val.errorCode;

    if (nextReady != _isReady ||
        nextError != _hasError ||
        nextCode != _errorCode) {
      setState(() {
        _isReady = nextReady;
        _hasError = nextError;
        _errorCode = nextCode;
      });
    }
  }

  void _seekRelative(int seconds) {
    final ctrl = _controller;
    if (ctrl == null || !_isReady) return;
    final current = ctrl.value.position;
    final duration = ctrl.value.metaData.duration;
    var target = current + Duration(seconds: seconds);
    if (target < Duration.zero) {
      target = Duration.zero;
    } else if (duration > Duration.zero && target > duration) {
      target = duration;
    }
    ctrl.seekTo(target);
  }

  void _toggleMute() {
    final ctrl = _controller;
    if (ctrl == null) return;
    setState(() {
      _isMuted = !_isMuted;
      if (_isMuted) {
        ctrl.mute();
      } else {
        ctrl.unMute();
      }
    });
  }

  Future<void> _openExternally() async {
    final id = _safeVideoId;
    if (id.isEmpty) return;
    final uri = Uri.parse('https://www.youtube.com/watch?v=$id');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      try {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';

    if (_safeVideoId.isEmpty || kIsWeb || _hasError || _controller == null) {
      return _buildFallbackSurface(isAm);
    }

    return Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: YoutubePlayer(
              key: ValueKey('yt_player_${_safeVideoId}_$_errorCode'),
              controller: _controller!,
              aspectRatio: 16 / 9,
              showVideoProgressIndicator: true,
              progressIndicatorColor: const Color(0xFF38BDF8),
              progressColors: const ProgressBarColors(
                playedColor: Color(0xFF0284C7),
                handleColor: Color(0xFF38BDF8),
                bufferedColor: Colors.white38,
                backgroundColor: Colors.white24,
              ),
              bufferIndicator: const SizedBox(
                width: 34,
                height: 34,
                child: CircularProgressIndicator(
                  strokeWidth: 2.8,
                  color: Color(0xFF38BDF8),
                ),
              ),
              topActions: [
                if (widget.isFullscreen) const SizedBox(width: 48),
                if (widget.title.isNotEmpty)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                else
                  const Spacer(),
                const SizedBox(width: 6),
                _buildTopChip(
                  icon: Icons.replay_10_rounded,
                  label: '-10s',
                  onTap: () => _seekRelative(-10),
                ),
                const SizedBox(width: 6),
                _buildTopChip(
                  icon: Icons.forward_10_rounded,
                  label: '+10s',
                  onTap: () => _seekRelative(10),
                ),
                const SizedBox(width: 6),
                _buildTopIconButton(
                  icon: _isMuted
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  onTap: _toggleMute,
                ),
                if (widget.onClose != null) ...[
                  const SizedBox(width: 6),
                  _buildTopIconButton(
                    icon: Icons.close_rounded,
                    onTap: widget.onClose!,
                  ),
                ],
              ],
              bottomActions: [
                const SizedBox(width: 10),
                CurrentPosition(controller: _controller),
                const SizedBox(width: 8),
                ProgressBar(
                  controller: _controller,
                  isExpanded: true,
                  colors: const ProgressBarColors(
                    playedColor: Color(0xFF0284C7),
                    handleColor: Color(0xFF38BDF8),
                    bufferedColor: Colors.white38,
                    backgroundColor: Colors.white24,
                  ),
                ),
                const SizedBox(width: 8),
                RemainingDuration(controller: _controller),
                const SizedBox(width: 4),
                PlaybackSpeedButton(controller: _controller),
                if (widget.onToggleFullscreen != null)
                  IconButton(
                    icon: Icon(
                      widget.isFullscreen
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: widget.onToggleFullscreen,
                  ),
                const SizedBox(width: 6),
              ],
            ),
          ),
          if (!_isReady)
            IgnorePointer(
              child: Container(
                color: const Color(0xFF090D16),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.6,
                            color: Color(0xFF38BDF8),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isAm ? 'ቪዲዮውን በመክፈት ላይ...' : 'Loading video player...',
                        style: GoogleFonts.notoSansEthiopic(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTopChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.62),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: const Color(0xFF38BDF8), size: 14),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.62),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
              width: 0.8,
            ),
          ),
          child: Icon(icon, color: Colors.white, size: 16),
        ),
      ),
    );
  }

  Widget _buildFallbackSurface(bool isAm) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0B1120), Color(0xFF1E293B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_circle_fill_rounded,
                  color: Color(0xFF38BDF8),
                  size: 36,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                widget.title.isNotEmpty
                    ? widget.title
                    : (isAm ? 'ቪዲዮውን ለማየት ይጫኑ' : 'Tap to play video lesson'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (_errorCode != 0) ...[
                const SizedBox(height: 4),
                Text(
                  isAm
                      ? 'ይህ ቪዲዮ በቀጥታ እንዳይጫወት ተገድቧል (Code: $_errorCode)'
                      : 'Video embedding restricted (Code: $_errorCode)',
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (!kIsWeb && _safeVideoId.isNotEmpty)
                    ElevatedButton.icon(
                      onPressed: _reinitPlayer,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: Text(isAm ? 'እንደገና ሞክር' : 'Retry'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  if (_safeVideoId.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: _openExternally,
                      icon: const Icon(
                        Icons.ondemand_video_rounded,
                        size: 16,
                        color: Color(0xFF38BDF8),
                      ),
                      label: Text(
                        isAm ? 'በ YouTube ክፈት' : 'Watch on YouTube',
                        style: const TextStyle(
                          color: Color(0xFF38BDF8),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF38BDF8)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
