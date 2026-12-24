import '../services/screen_security_service.dart';
import 'dart:io';
import 'package:chewie/chewie.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../models/video_model.dart';
import '../services/download_service.dart';
import '../services/hugging_face_service.dart';
import '../services/offline_manager.dart';
import '../services/video_service.dart';
import '../widgets/youtube_embed_player.dart';
import 'feedback_report_screen.dart';
import '../widgets/video_download_sheet.dart';
import '../services/video_compression_service.dart';

class HowToStartScreen extends StatefulWidget {
  final VideoModel? initialVideo;
  final bool isDarkMode;
  final String languageCode;
  final String initialCategory;

  const HowToStartScreen({
    super.key,
    this.initialVideo,
    required this.isDarkMode,
    required this.languageCode,
    this.initialCategory = 'how_to_start',
  });

  static Future<void> open(
    BuildContext context, {
    VideoModel? video,
    required bool isDarkMode,
    required String languageCode,
    String initialCategory = 'how_to_start',
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HowToStartScreen(
          initialVideo: video,
          isDarkMode: isDarkMode,
          languageCode: languageCode,
          initialCategory: initialCategory,
        ),
      ),
    );
  }

  @override
  State<HowToStartScreen> createState() => _HowToStartScreenState();
}

class _HowToStartScreenState extends State<HowToStartScreen> {
  late VideoModel _currentVideo;
  List<VideoModel> _relatedVideos = [];
  bool _isLoadingRelated = true;
  bool _isDescriptionExpanded = false;

  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  String? _activeYoutubeId;
  bool _isPlayerLoading = false;
  bool _isLandscape = false;
  bool _isAutoReplay = false;
  String? _friendlyPlayerMessage;

  bool _isDownloaded = false;
  double _downloadProgress = 0.0;
  bool _isDownloading = false;
  bool _isCompressing = false;
  double _compressProgress = 0.0;
  int _dlReceived = 0;
  int _dlTotal = 0;
  double _dlBps = 0;
  String _dlSpeed = '';
  int _dlLastMs = 0;
  int _dlLastBytes = 0;

  bool _secured = false;
  void _syncSecurity(bool lock) {
    if (lock == _secured) return;
    _secured = lock;
    lock ? ScreenSecurityService.enable() : ScreenSecurityService.disable();
  }

  @override
  void initState() {
    super.initState();
    _currentVideo = widget.initialVideo ??
        VideoModel(
          id: 'default_how_to_start',
          grade: 0,
          subject: 'መተግበሪያ አጠቃቀም',
          unitNumber: 1,
          partNumber: 1,
          title: widget.languageCode == 'am'
              ? 'መተግበሪያውን እንዴት መጠቀም እንዳለብን የተሟላ መመሪያ'
              : 'How to Use the Learning Platform Complete Guide',
          description: widget.languageCode == 'am'
              ? 'በዚህ መመሪያ ውስጥ የክፍል መምረጫ፣ የፈተና እና ጥያቄዎች አሰራር፣ አጫጭር ማስታወሻዎችን (PDF) ማውረድ እና ያለ ኢንተርኔት ከመስመር ውጭ የመጠቀም ሙሉ መመሪያ ተካቷል።'
              : 'Complete walkthrough on navigating classes, taking timed practice tests, downloading curriculum notes and using the platform completely offline.',
          videoType: widget.initialCategory,
          durationText: '8 mins',
          orderIndex: 1,
        );

    _initPlayerForVideo(_currentVideo);
    _loadRelatedVideos();
    _checkDownloadedStatus();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    _syncSecurity(false);
    _disposePlayer();
    _restorePortraitOrientation();
    super.dispose();
  }

  Future<void> _checkDownloadedStatus() async {
    final downloaded = _currentVideo.isOfflineDownloaded ||
        OfflineManager.isDownloadedSync(_currentVideo.id);
    if (mounted) {
      setState(() => _isDownloaded = downloaded);
    }
  }

  Future<void> _loadRelatedVideos() async {
    try {
      List<VideoModel> list = [];
      if (!_currentVideo.isMotivation &&
          !_currentVideo.isHowToStart &&
          _currentVideo.grade > 0 &&
          _currentVideo.subject.isNotEmpty &&
          _currentVideo.subject != 'መተግበሪያ አጠቃቀም' &&
          _currentVideo.subject != 'የትምህርት ተነሳሽነት') {
        list = await VideoService.fetchVideos(
          grade: _currentVideo.grade,
          subject: _currentVideo.subject,
        );
      } else {
        final String targetCategory =
            _currentVideo.isMotivation ? 'motivation' : widget.initialCategory;
        list = await VideoService.fetchTutorialVideosList(
          videoType: targetCategory,
        );
      }

      if (!mounted) return;

      if (widget.initialVideo == null &&
          !_currentVideo.hasDirectStream &&
          list.isNotEmpty) {
        final firstValid = list.first;
        setState(() {
          _currentVideo = firstValid;
          _relatedVideos = list.where((v) => v.id != firstValid.id).toList();
          _isLoadingRelated = false;
        });
        _initPlayerForVideo(firstValid);
        _checkDownloadedStatus();
        return;
      }

      setState(() {
        _relatedVideos = list.where((v) => v.id != _currentVideo.id).toList();
        _isLoadingRelated = false;
      });
    } catch (_) {
      final cached = await OfflineManager.getCachedTutorialsList(
        videoType: widget.initialCategory,
      );
      if (mounted) {
        setState(() {
          _relatedVideos =
              cached.where((v) => v.id != _currentVideo.id).toList();
          _isLoadingRelated = false;
        });
      }
    }
  }

  void _switchVideo(VideoModel video) {
    if (video.id == _currentVideo.id) return;
    setState(() {
      _currentVideo = video;
      _isDescriptionExpanded = false;
    });
    _disposePlayer();
    _initPlayerForVideo(video);
    _checkDownloadedStatus();
    _loadRelatedVideos();
  }

  ChewieController _createChewieController(
    VideoPlayerController controller,
    Color accentColor,
  ) {
    return ChewieController(
      videoPlayerController: controller,
      autoPlay: true,
      looping: _isAutoReplay,
      allowFullScreen: true,
      allowMuting: true,
      allowPlaybackSpeedChanging: true,
      playbackSpeeds: const [0.75, 1.0, 1.25, 1.5, 2.0],
      showControlsOnInitialize: true,
      materialProgressColors: ChewieProgressColors(
        playedColor: accentColor,
        handleColor: const Color(0xFF38BDF8),
        backgroundColor: Colors.white24,
        bufferedColor: Colors.white38,
      ),
      placeholder: Container(color: Colors.black),
    );
  }

  Color _resolveAccentColor(VideoModel video) {
    final bool isGradeLesson = video.grade > 0 &&
        video.subject.isNotEmpty &&
        video.subject != 'መተግበሪያ አጠቃቀም' &&
        video.subject != 'የትምህርት ተነሳሽነት';
    if (isGradeLesson) return const Color(0xFFEA580C);
    if (video.isMotivation) return const Color(0xFF7C3AED);
    return const Color(0xFF0284C7);
  }
  Future<void> _initPlayerForVideo(VideoModel video) async {
    setState(() {
      _activeYoutubeId = null;
      _isPlayerLoading = true;
      _friendlyPlayerMessage = null;
    });

    final accentColor = _resolveAccentColor(video);

    if (!kIsWeb &&
        video.localFilePath != null &&
        video.localFilePath!.isNotEmpty) {
      final file = File(video.localFilePath!);
      if (await file.exists()) {
        VideoPlayerController? offlineController;
        try {
          offlineController = VideoPlayerController.file(file);
          await offlineController
              .initialize()
              .timeout(const Duration(seconds: 12));
          if (!mounted) {
            await offlineController.dispose();
            return;
          }
          final chewie =
              _createChewieController(offlineController, accentColor);
          setState(() {
            _videoController = offlineController;
            _chewieController = chewie;
            _isPlayerLoading = false;
          });
          return;
        } catch (e) {
          debugPrint('[HowToStartScreen] Offline file init error: $e');
          try {
            await offlineController?.dispose();
          } catch (_) {}
        }
      }
    }

    // Prefer the direct (Hugging Face / file) link; never hand off to YouTube.
    final String targetStream = video.hasDirectFile
        ? video.directStreamUrl.trim()
        : video.streamUrl.trim();
    if (!video.hasDirectFile && video.isYoutubeVideo) {
      if (mounted) {
        setState(() {
          _isPlayerLoading = false;
          _friendlyPlayerMessage = widget.languageCode == 'am'
              ? 'ይህ ቪዲዮ በቅርቡ ይለቀቃል።'
              : 'This video will be available soon.';
        });
      }
      return;
    }

    if (targetStream.isNotEmpty &&
        (targetStream.startsWith('http://') ||
            targetStream.startsWith('https://'))) {
      final hasNet = await OfflineManager.isNetworkAvailable();
      if (!hasNet) {
        if (mounted) {
          setState(() {
            _isPlayerLoading = false;
            _friendlyPlayerMessage = widget.languageCode == 'am'
                ? 'የኢንተርኔት ግንኙነት የለም። እባክዎ ዳታ ወይም Wi-Fi ያብሩ።'
                : 'No internet connection. Turn on Mobile Data or Wi-Fi.';
          });
        }
        return;
      }

      VideoPlayerController? pendingController;
      try {
        pendingController = VideoPlayerController.networkUrl(
          Uri.parse(targetStream),
          httpHeaders: HuggingFaceService.headersForUrl(targetStream),
        );
        await pendingController
            .initialize()
            .timeout(const Duration(seconds: 15));
        if (!mounted) {
          await pendingController.dispose();
          return;
        }
        final chewie = _createChewieController(pendingController, accentColor);
        setState(() {
          _videoController = pendingController;
          _chewieController = chewie;
          _isPlayerLoading = false;
        });
        return;
      } catch (e) {
        debugPrint('[HowToStartScreen] Video controller init error: $e');
        try {
          await pendingController?.dispose();
        } catch (_) {}
        if (mounted) {
          setState(() {
            _isPlayerLoading = false;
            _friendlyPlayerMessage = widget.languageCode == 'am'
                ? 'ቪዲዮውን መክፈት አልተቻለም። እባክዎ እንደገና ይሞክሩ።'
                : 'Unable to load this video guide. Tap Retry.';
          });
        }
      }
    } else {
      if (mounted) {
        setState(() => _isPlayerLoading = false);
      }
    }
  }

  void _openSupportFeedback() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FeedbackReportScreen(
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          initialTabIndex: 1,
        ),
      ),
    );
  }

  void _disposePlayer() {
    _chewieController?.dispose();
    _chewieController = null;
    _videoController?.dispose();
    _videoController = null;
    _activeYoutubeId = null;
  }

  void _toggleLandscape() {
    final bool currentlyLandscape = _isLandscape ||
        MediaQuery.of(context).orientation == Orientation.landscape;
    final bool targetLandscape = !currentlyLandscape;
    setState(() => _isLandscape = targetLandscape);
    if (targetLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted && !_isLandscape) {
          SystemChrome.setPreferredOrientations([
            DeviceOrientation.portraitUp,
            DeviceOrientation.portraitDown,
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ]);
        }
      });
    }
  }

  void _restorePortraitOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  void _shareCurrentVideo() {
    SharePlus.instance.share(
      ShareParams(
        text: '${_currentVideo.title} - Ethio Concept Center',
      ),
    );
  }

  Future<void> _handleDownload() async {
    final bool isAm = widget.languageCode == 'am';
    if (_isDownloaded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAm
                ? 'ይህ ቪዲዮ ቀደም ሲል ከመስመር ውጭ ወርዷል!'
                : 'Video already downloaded offline!',
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_currentVideo.isDownloadBlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAm
                ? 'ይህ video download እንዳይሆን ተደርጓል'
                : 'This video is disabled from downloading',
          ),
          backgroundColor: const Color(0xFFF59E0B),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final hasNet = await OfflineManager.isNetworkAvailable();
    if (!hasNet) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAm
                ? 'ለማውረድ እባክዎ ዳታ ወይም Wi-Fi ያብሩ።'
                : 'Please turn on Mobile Data or Wi-Fi to download.',
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (!mounted) return;
    final DownloadQuality? pickedQuality = await VideoDownloadSheet.pick(
      context,
      video: _currentVideo,
      isDarkMode: widget.isDarkMode,
      isAmharic: widget.languageCode == 'am',
    );
    if (pickedQuality == null || !mounted) return;

    setState(() {
      _isDownloading = true;
      _isCompressing = false;
      _compressProgress = 0.0;
      _downloadProgress = 0.05;
      _dlReceived = 0;
      _dlTotal = 0;
      _dlBps = 0;
      _dlSpeed = '';
      _dlLastMs = DateTime.now().millisecondsSinceEpoch;
      _dlLastBytes = 0;
    });

    try {
      final downloaded = await DownloadService.downloadVideo(
        video: _currentVideo,
        quality: pickedQuality,
        onProgress: (p, received, total) {
          if (!mounted) return;
          final now = DateTime.now().millisecondsSinceEpoch;
          final dt = (now - _dlLastMs) / 1000.0;
          if (dt >= 0.5 && received > _dlLastBytes) {
            final bps = (received - _dlLastBytes) / dt;
            _dlBps = _dlBps == 0 ? bps : (_dlBps * 0.6 + bps * 0.4);
            _dlSpeed = _dlBps >= 1024 * 1024
                ? '${(_dlBps / (1024 * 1024)).toStringAsFixed(1)} MB/s'
                : '${(_dlBps / 1024).toStringAsFixed(0)} KB/s';
            _dlLastMs = now;
            _dlLastBytes = received;
          }
          setState(() {
            _downloadProgress = p;
            _dlReceived = received;
            _dlTotal = total;
          });
        },
        onCompressProgress: (cp) {
          if (!mounted) return;
          setState(() {
            _isCompressing = true;
            _compressProgress = cp;
          });
        },
      );
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _isCompressing = false;
          _isDownloaded = true;
          _currentVideo = downloaded;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded,
                    color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAm
                        ? 'ቪዲዮው ከመስመር ውጭ በተሳካ ሁኔታ ወርዷል!'
                        : 'Tutorial saved successfully for offline viewing!',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _isCompressing = false;
        });
        final bool ytBlocked = e.toString().contains('download እንዳይሆን');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ytBlocked
                  ? (isAm
                      ? 'ይህ video download እንዳይሆን ተደርጓል'
                      : 'This video is disabled from downloading')
                  : (isAm
                      ? 'ቪዲዮውን ማውረድ አልተቻለም። እባክዎ ኢንተርኔትዎን አረጋግጡ።'
                      : 'Download failed. Please check your connection.'),
            ),
            backgroundColor:
                ytBlocked ? const Color(0xFFF59E0B) : const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
  Color _shade(Color c, double amount) =>
      Color.lerp(c, Colors.black, amount) ?? c;

  String _fmtMb(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';

    final Color bgColor =
        isDark ? const Color(0xFF090D16) : const Color(0xFFF4F7FB);
    final Color surfaceColor =
        isDark ? const Color(0xFF111827) : Colors.white;
    final Color borderColor =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);
    final Color textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color textSecondary =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final bool isMotivation = _currentVideo.isMotivation;
    final bool isGradeLesson = _currentVideo.grade > 0 &&
        _currentVideo.subject.isNotEmpty &&
        _currentVideo.subject != 'መተግበሪያ አጠቃቀም' &&
        _currentVideo.subject != 'የትምህርት ተነሳሽነት';
    final bool isHowToStartVideo = !isMotivation && !isGradeLesson;
    _syncSecurity(isGradeLesson); // only grade lessons are protected
    final Color accentColor = _resolveAccentColor(_currentVideo);
    final String categoryLabel = isGradeLesson
        ? (isAm
            ? '${_currentVideo.grade}ኛ ክፍል • ${_currentVideo.subject}'
            : 'Grade ${_currentVideo.grade} • ${_currentVideo.subject}')
        : (isMotivation
            ? (isAm ? 'የትምህርት ተነሳሽነት' : 'Study Motivation')
            : (isAm ? 'የመተግበሪያ አጠቃቀም መመሪያ' : 'App Tutorial Guide'));

    final bool isEffectiveLandscape = _isLandscape ||
        MediaQuery.of(context).orientation == Orientation.landscape;

    if (isEffectiveLandscape) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildVideoPlayerArea(accentColor, isAm, true),
              Positioned(
                top: 12,
                left: 12,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.65),
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white, size: 20),
                    onPressed: _toggleLandscape,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final Color chipBg =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFF1F5F9);
    final Color actionBtnBg =
        isDark ? const Color(0xFF1F2937) : const Color(0xFFF8FAFC);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Column(
          children: [
            // ───────────── HERO: top bar + rounded floating player ─────────────
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    accentColor.withValues(alpha: isDark ? 0.38 : 0.16),
                    bgColor,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                      child: Row(
                        children: [
                          _buildRoundBtn(
                            icon: Icons.arrow_back_ios_new_rounded,
                            surface: surfaceColor,
                            border: borderColor,
                            color: textPrimary,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              categoryLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                            ),
                          ),
                          _buildRoundBtn(
                            icon: Icons.screen_rotation_rounded,
                            surface: surfaceColor,
                            border: borderColor,
                            color: accentColor,
                            onTap: _toggleLandscape,
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: accentColor.withValues(alpha: 0.30),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Container(
                            color: Colors.black,
                            child: AspectRatio(
                              aspectRatio: 16 / 9,
                              child:
                                  _buildVideoPlayerArea(accentColor, isAm, false),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ───────────── CONTENT ─────────────
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Chips
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildChip(
                          icon: Icons.schedule_rounded,
                          text: _currentVideo.durationText ??
                              (isAm ? '8 ደቂቃ' : '8 mins'),
                          bg: chipBg,
                          fg: textSecondary,
                        ),
                        if (_currentVideo.fileSize != null &&
                            _currentVideo.fileSize! > 0)
                          _buildChip(
                            icon: Icons.sd_storage_rounded,
                            text: _fmtMb(_currentVideo.fileSize!),
                            bg: chipBg,
                            fg: textSecondary,
                          ),
                        if (_isDownloaded)
                          _buildChip(
                            icon: Icons.offline_pin_rounded,
                            text: 'Offline',
                            bg: const Color(0xFF10B981).withValues(alpha: 0.12),
                            fg: const Color(0xFF10B981),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _currentVideo.title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        color: textPrimary,
                        height: 1.25,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Actions
                    Row(
                      children: [
                        Expanded(
                          child: _buildDownloadButton(
                            isAm: isAm,
                            accentColor: accentColor,
                          ),
                        ),
                        const SizedBox(width: 10),
                        _buildActionIconBtn(
                          icon: Icons.repeat_rounded,
                          active: _isAutoReplay,
                          accentColor: accentColor,
                          surfaceColor: actionBtnBg,
                          borderColor: borderColor,
                          textSecondary: textSecondary,
                          tooltip: isAm ? 'ድጋሚ አጫውት' : 'Auto Replay',
                          onTap: () {
                            setState(() {
                              _isAutoReplay = !_isAutoReplay;
                              _videoController?.setLooping(_isAutoReplay);
                            });
                          },
                        ),
                        const SizedBox(width: 10),
                        _buildActionIconBtn(
                          icon: Icons.share_rounded,
                          active: false,
                          accentColor: accentColor,
                          surfaceColor: actionBtnBg,
                          borderColor: borderColor,
                          textSecondary: textSecondary,
                          tooltip: isAm ? 'አጋራ' : 'Share',
                          onTap: _shareCurrentVideo,
                        ),
                      ],
                    ),

                    // Live download panel (MB, speed, progress)
                    AnimatedSize(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                      alignment: Alignment.topCenter,
                      child: _isDownloading
                          ? _buildDownloadPanel(
                              isAm: isAm,
                              accentColor: accentColor,
                              surfaceColor: surfaceColor,
                              borderColor: borderColor,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                            )
                          : const SizedBox(width: double.infinity),
                    ),

                    const SizedBox(height: 16),

                    // Description
                    Container(
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(width: 4, color: accentColor),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.notes_rounded,
                                            size: 18, color: accentColor),
                                        const SizedBox(width: 8),
                                        Text(
                                          isAm
                                              ? 'የመመሪያው ማብራሪያ'
                                              : 'Guide Description',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    AnimatedSize(
                                      duration:
                                          const Duration(milliseconds: 220),
                                      alignment: Alignment.topCenter,
                                      child: Text(
                                        (_currentVideo.description != null &&
                                                _currentVideo
                                                    .description!.isNotEmpty)
                                            ? _currentVideo.description!
                                            : (isAm
                                                ? 'በዚህ የቪዲዮ መመሪያ ውስጥ የመተግበሪያውን ዋና ዋና ገጽታዎች፣ ፈተናዎች እንዴት እንደሚሰሩ እና ከመስመር ውጭ እንዴት እንደሚጠና ዝርዝር ገለጻ ተደርጓል።'
                                                : 'Comprehensive overview of features, test practices, and offline study methods.'),
                                        maxLines:
                                            _isDescriptionExpanded ? 100 : 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.8,
                                          color: textSecondary,
                                          height: 1.55,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    GestureDetector(
                                      onTap: () => setState(() =>
                                          _isDescriptionExpanded =
                                              !_isDescriptionExpanded),
                                      child: Text(
                                        _isDescriptionExpanded
                                            ? (isAm ? 'አሳጥር' : 'Show Less')
                                            : (isAm
                                                ? 'ተጨማሪ አንብብ...'
                                                : 'Read More...'),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: accentColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    if (isHowToStartVideo) ...[
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF0284C7), Color(0xFF2563EB)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _openSupportFeedback,
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 13),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.support_agent_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isAm
                                              ? 'እርዳታ ወይም ጥያቄ አለዎት?'
                                              : 'Need Help Getting Started?',
                                          style: GoogleFonts.plusJakartaSans(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Text(
                                          isAm
                                              ? 'የድጋፍ ቡድናችንን በቀጥታ ያግኙ'
                                              : 'Contact our support team directly',
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.arrow_forward_ios_rounded,
                                      color: Colors.white, size: 15),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isAm ? 'ቀጣይ መመሪያዎች እና ቪዲዮዎች' : 'Up Next & Related',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: textPrimary,
                          ),
                        ),
                        if (_relatedVideos.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${_relatedVideos.length}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: accentColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _isLoadingRelated
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(20),
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : (_relatedVideos.isEmpty
                            ? Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: surfaceColor,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Center(
                                  child: Text(
                                    isAm
                                        ? 'ተጨማሪ መመሪያዎች በቅርቡ ይጨመራሉ'
                                        : 'More tutorials coming soon',
                                    style: TextStyle(
                                        color: textSecondary, fontSize: 12.5),
                                  ),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _relatedVideos.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, idx) {
                                  return _buildRelatedVideoCard(
                                    rel: _relatedVideos[idx],
                                    surfaceColor: surfaceColor,
                                    borderColor: borderColor,
                                    textPrimary: textPrimary,
                                    textSecondary: textSecondary,
                                    isAm: isAm,
                                  );
                                },
                              )),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoundBtn({
    required IconData icon,
    required Color surface,
    required Color border,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: surface,
      shape: CircleBorder(side: BorderSide(color: border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );
  }

  Widget _buildChip({
    required IconData icon,
    required String text,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadButton({
    required bool isAm,
    required Color accentColor,
  }) {
    final bool done = _isDownloaded;
    final Color c1 = done ? const Color(0xFF10B981) : accentColor;
    final Color c2 = _shade(c1, 0.28);
    final String label = _isDownloading
        ? (_isCompressing
            ? (isAm ? 'በመጭመቅ ላይ...' : 'Compressing...')
            : (isAm ? 'በማውረድ ላይ...' : 'Downloading...'))
        : (done
            ? (isAm ? 'Offline ወርዷል' : 'Downloaded')
            : (isAm ? 'አውርድ (Offline)' : 'Save Offline'));

    return Opacity(
      opacity: _isDownloading ? 0.75 : 1,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [c1, c2]),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: c1.withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _isDownloading ? null : _handleDownload,
            child: Container(
              height: 50,
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _isDownloading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          done
                              ? Icons.download_done_rounded
                              : Icons.download_rounded,
                          size: 19,
                          color: Colors.white,
                        ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDownloadPanel({
    required bool isAm,
    required Color accentColor,
    required Color surfaceColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final double value =
        (_isCompressing ? _compressProgress : _downloadProgress)
            .clamp(0.0, 1.0);
    final int percent = (value * 100).toInt();
    final String sizeText = _dlTotal > 0
        ? '${_fmtMb(_dlReceived)} / ${_fmtMb(_dlTotal)}'
        : _fmtMb(_dlReceived);
    String? eta;
    if (!_isCompressing && _dlBps > 0 && _dlTotal > _dlReceived) {
      final int secs = ((_dlTotal - _dlReceived) / _dlBps).ceil();
      eta = secs >= 60
          ? '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}'
          : '${secs}s';
    }

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accentColor.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isCompressing
                        ? (isAm
                            ? 'ቪዲዮው እየተጨመቀ ነው'
                            : 'Shrinking video size')
                        : (isAm ? 'በማውረድ ላይ' : 'Downloading'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                ),
                Text(
                  '$percent%',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: accentColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: value <= 0.05 && !_isCompressing ? null : value,
                minHeight: 8,
                backgroundColor: accentColor.withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _isCompressing ? '' : sizeText,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
                  ),
                ),
                Text(
                  _isCompressing
                      ? ''
                      : [
                          if (_dlSpeed.isNotEmpty) _dlSpeed,
                          if (eta != null) eta,
                        ].join(' • '),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionIconBtn({
    required IconData icon,
    required bool active,
    required Color accentColor,
    required Color surfaceColor,
    required Color borderColor,
    required Color textSecondary,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: active ? accentColor.withValues(alpha: 0.14) : surfaceColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? accentColor : borderColor,
            ),
          ),
          child: Icon(
            icon,
            size: 19,
            color: active ? accentColor : textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildVideoPlayerArea(
    Color accentColor,
    bool isAm,
    bool isFullscreen,
  ) {
    if (_activeYoutubeId != null && _activeYoutubeId!.isNotEmpty) {
      return YoutubeEmbedPlayer(
        key: ValueKey('yt_guide_$_activeYoutubeId'),
        videoId: _activeYoutubeId!,
        title: _currentVideo.title,
        autoPlay: true,
        languageCode: widget.languageCode,
        isFullscreen: isFullscreen,
        onToggleFullscreen: _toggleLandscape,
      );
    }

    if (_isPlayerLoading) {
      return Container(
        color: const Color(0xFF0B1120),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(strokeWidth: 2.6, color: accentColor),
              const SizedBox(height: 12),
              Text(
                isAm ? 'ቪዲዮው በመጫን ላይ ነው...' : 'Loading video player...',
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    if (_chewieController != null &&
        _videoController != null &&
        _videoController!.value.isInitialized) {
      return Container(
        color: Colors.black,
        child: Center(child: Chewie(controller: _chewieController!)),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0B1120), Color(0xFF1E293B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (_currentVideo.thumbnailUrl.isNotEmpty &&
              _currentVideo.thumbnailUrl.startsWith('http'))
            Image.network(
              _currentVideo.thumbnailUrl,
              headers:
                  HuggingFaceService.headersForUrl(_currentVideo.thumbnailUrl),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, __, ___) => const SizedBox(),
            ),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.78),
                  Colors.black.withValues(alpha: 0.45),
                ],
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.22),
                    shape: BoxShape.circle,
                  ),
                  child:
                      Icon(Icons.school_rounded, color: accentColor, size: 34),
                ),
                const SizedBox(height: 10),
                Text(
                  _currentVideo.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _friendlyPlayerMessage ??
                      (isAm
                          ? 'ይህ ቪዲዮ በቅርቡ ይለቀቃል'
                          : 'This video guide will be available shortly'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => _initPlayerForVideo(_currentVideo),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(isAm ? 'እንደገና ሞክር' : 'Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRelatedVideoCard({
    required VideoModel rel,
    required Color surfaceColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required bool isAm,
  }) {
    final bool isRelMotivation = rel.isMotivation;
    final Color relBadgeColor =
        isRelMotivation ? const Color(0xFF7C3AED) : const Color(0xFF0284C7);
    final String thumbUrl = rel.effectiveCoverUrl;

    final Widget thumb = (!kIsWeb &&
            rel.localThumbnailPath != null &&
            rel.localThumbnailPath!.isNotEmpty &&
            File(rel.localThumbnailPath!).existsSync())
        ? Image.file(
            File(rel.localThumbnailPath!),
            fit: BoxFit.cover,
            cacheWidth: 400,
            errorBuilder: (_, __, ___) =>
                _buildFallbackThumbnail(relBadgeColor, rel.title),
          )
        : (thumbUrl.isNotEmpty && thumbUrl.startsWith('http')
            ? Image.network(
                thumbUrl,
                headers: HuggingFaceService.headersForUrl(thumbUrl),
                fit: BoxFit.cover,
                cacheWidth: 400,
                errorBuilder: (_, __, ___) =>
                    _buildFallbackThumbnail(relBadgeColor, rel.title),
              )
            : _buildFallbackThumbnail(relBadgeColor, rel.title));

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _switchVideo(rel),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                SizedBox(
                  width: 132,
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          thumb,
                          Center(
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.play_arrow_rounded,
                                  color: Colors.white, size: 20),
                            ),
                          ),
                          Positioned(
                            bottom: 5,
                            right: 5,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.78),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                rel.durationText ?? '6 mins',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: relBadgeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isRelMotivation
                              ? (isAm ? 'ተነሳሽነት' : 'Motivation')
                              : (isAm ? 'መመሪያ' : 'Guide'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: relBadgeColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        rel.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                          height: 1.3,
                        ),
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

  Widget _buildFallbackThumbnail(Color badgeColor, String title) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            badgeColor.withValues(alpha: 0.85),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.smart_display_rounded,
            size: 36,
            color: Colors.white,
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}