import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// In-app YouTube iframe video player backed by [WebViewWidget].
/// Plays YouTube `play_link` / `video_url` / `youtube_video_id` directly inside
/// the app without forcing students out to an external app.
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
  WebViewController? _controller;
  bool _isLoading = true;
  bool _hasError = false;
  Timer? _loadingTimeoutTimer;

  String get _safeVideoId =>
      widget.videoId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant YoutubeEmbedPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      _loadVideo();
    }
  }

  @override
  void dispose() {
    _loadingTimeoutTimer?.cancel();
    super.dispose();
  }

  void _initController() {
    if (kIsWeb || _safeVideoId.isEmpty) {
      _isLoading = false;
      return;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
      )
      ..addJavaScriptChannel(
        'FullscreenChannel',
        onMessageReceived: (_) {
          widget.onToggleFullscreen?.call();
        },
      )
      ..addJavaScriptChannel(
        'PlayerStatusChannel',
        onMessageReceived: (JavaScriptMessage msg) {
          if (!mounted) return;
          if (msg.message == 'ready') {
            _loadingTimeoutTimer?.cancel();
            setState(() {
              _isLoading = false;
              _hasError = false;
            });
          } else if (msg.message.startsWith('error:')) {
            _loadingTimeoutTimer?.cancel();
            setState(() {
              _isLoading = false;
              _hasError = true;
            });
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _loadingTimeoutTimer?.cancel();
            if (mounted) {
              setState(() {
                _isLoading = false;
                _hasError = false;
              });
            }
          },
          onWebResourceError: (WebResourceError error) {
            if (error.errorType == WebResourceErrorType.hostLookup ||
                error.errorType == WebResourceErrorType.connect ||
                error.errorType == WebResourceErrorType.timeout) {
              _loadingTimeoutTimer?.cancel();
              if (mounted) {
                setState(() {
                  _isLoading = false;
                  _hasError = true;
                });
              }
            }
          },
        ),
      );

    _loadVideo();
  }

  void _loadVideo() {
    _loadingTimeoutTimer?.cancel();
    if (_safeVideoId.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
      return;
    }

    if (kIsWeb || _controller == null) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    _loadingTimeoutTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    });

    _controller!.loadHtmlString(
      _buildEmbedHtml(),
      baseUrl: 'https://www.youtube.com',
    );
  }

  String _buildEmbedHtml() {
    final int autoplayFlag = widget.autoPlay ? 1 : 0;
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body { width: 100%; height: 100%; background-color: #000000; overflow: hidden; }
    iframe { width: 100%; height: 100%; border: 0; display: block; }
  </style>
</head>
<body>
  <iframe
    id="ytplayer"
    src="https://www.youtube.com/embed/$_safeVideoId?playsinline=1&rel=0&modestbranding=1&fs=1&enablejsapi=1&autoplay=$autoplayFlag&origin=https://www.youtube.com"
    allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; fullscreen"
    allowfullscreen>
  </iframe>
  <script>
    (function() {
      function notifyFullscreen() {
        try {
          if (window.FullscreenChannel) {
            window.FullscreenChannel.postMessage('toggle');
          }
        } catch (e) {}
      }
      document.addEventListener('fullscreenchange', notifyFullscreen);
      document.addEventListener('webkitfullscreenchange', notifyFullscreen);
      try {
        var origReq = Element.prototype.requestFullscreen;
        Element.prototype.requestFullscreen = function() {
          notifyFullscreen();
          if (origReq) { return origReq.apply(this, arguments); }
        };
      } catch (e) {}
      try {
        var origWebkitReq = Element.prototype.webkitRequestFullscreen;
        Element.prototype.webkitRequestFullscreen = function() {
          notifyFullscreen();
          if (origWebkitReq) { return origWebkitReq.apply(this, arguments); }
        };
      } catch (e) {}
    })();

    function onYouTubeIframeAPIReady() {
      try {
        new YT.Player('ytplayer', {
          events: {
            'onReady': function() {
              try {
                if (window.PlayerStatusChannel) {
                  window.PlayerStatusChannel.postMessage('ready');
                }
              } catch (e) {}
            },
            'onError': function(ev) {
              try {
                if (window.PlayerStatusChannel) {
                  window.PlayerStatusChannel.postMessage('error:' + (ev ? ev.data : 'unknown'));
                }
              } catch (e) {}
            }
          }
        });
      } catch (e) {}
    }
  </script>
  <script src="https://www.youtube.com/iframe_api" async></script>
</body>
</html>
''';
  }

  Future<void> _openExternally() async {
    if (_safeVideoId.isEmpty) return;
    final uri = Uri.parse('https://www.youtube.com/watch?v=$_safeVideoId');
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

    if (_safeVideoId.isEmpty || kIsWeb) {
      return _buildFallbackSurface(isAm);
    }

    return Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_controller != null && !_hasError)
            WebViewWidget(controller: _controller!),
          if (_hasError) _buildFallbackSurface(isAm),
          if (_isLoading)
            Container(
              color: const Color(0xFF0F172A),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        color: Color(0xFF38BDF8),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isAm ? 'ቪዲዮውን በመክፈት ላይ...' : 'Loading video player...',
                      style: GoogleFonts.notoSansEthiopic(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (widget.onToggleFullscreen != null && !_hasError)
            Positioned(
              top: 8,
              right: widget.onClose != null ? 46 : 8,
              child: Material(
                color: Colors.black.withValues(alpha: 0.68),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  onTap: widget.onToggleFullscreen,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.isFullscreen
                              ? Icons.fullscreen_exit_rounded
                              : Icons.screen_rotation_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          widget.isFullscreen
                              ? (isAm ? 'መደበኛ' : 'Exit')
                              : (isAm ? 'ወደ ጎን' : 'Landscape'),
                          style: GoogleFonts.notoSansEthiopic(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (widget.onClose != null)
            Positioned(
              top: 6,
              right: 6,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(),
                  onPressed: widget.onClose,
                  tooltip: isAm ? 'ዝጋ' : 'Close',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFallbackSurface(bool isAm) {
    return Container(
      color: const Color(0xFF0F172A),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.play_circle_fill_rounded,
              color: Color(0xFF38BDF8),
              size: 36,
            ),
            const SizedBox(height: 8),
            Text(
              widget.title.isNotEmpty
                  ? widget.title
                  : (isAm ? 'ቪዲዮውን ለማየት ይጫኑ' : 'Tap to play video lesson'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (!kIsWeb && _safeVideoId.isNotEmpty)
                  ElevatedButton.icon(
                    onPressed: _loadVideo,
                    icon: const Icon(Icons.refresh_rounded, size: 15),
                    label: Text(isAm ? 'እንደገና ሞክር' : 'Retry'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                if (_safeVideoId.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: _openExternally,
                    icon: const Icon(
                      Icons.open_in_new_rounded,
                      size: 15,
                      color: Color(0xFF38BDF8),
                    ),
                    label: Text(
                      isAm ? 'በውጭ ክፈት' : 'Open Externally',
                      style: const TextStyle(color: Color(0xFF38BDF8)),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF38BDF8)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
