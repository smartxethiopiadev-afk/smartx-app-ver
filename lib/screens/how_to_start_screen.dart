// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import '../models/video_model.dart';
import '../services/download_service.dart';
import '../services/offline_manager.dart';
import '../services/video_service.dart';
import '../widgets/youtube_embed_player.dart';
import 'feedback_report_screen.dart';

/// Standalone, dedicated video player and guide screen for "How to Start" (የመተግበሪያ አጠቃቀም)
/// and Motivation videos. Supports portrait and landscape orientations, playback speed,
/// 10s skip/rewind, offline download, and related tutorial guides.
class HowToStartScreen extends StatefulWidget {
  final VideoModel? initialVideo;
  final bool isDarkMode;
  final String languageCode;
  final String initialCategory; // 'how_to_start' or 'motivation'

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

  // Video Controller State
  VideoPlayerController? _videoController;
  String? _activeYoutubeId;
  bool _isPlayerInitialized = false;
  bool _isPlayerLoading = false;
  bool _showControls = true;
  Timer? _hideControlsTimer;
  double _playbackSpeed = 1.0;
  bool _isMuted = false;
  bool _isLandscape = false;
  bool _isAutoReplay = false;

  // Download State
  bool _isDownloaded = false;
  double _downloadProgress = 0.0;
  bool _isDownloading = false;

  final List<double> _speeds = [0.75, 1.0, 1.25, 1.5, 2.0];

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
          durationText: '8 ደቂቃ',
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
    _hideControlsTimer?.cancel();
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
      if (mounted) {
        setState(() {
          _relatedVideos = list.where((v) => v.id != _currentVideo.id).toList();
          _isLoadingRelated = false;
        });
      }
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

  Future<void> _initPlayerForVideo(VideoModel video) async {
    setState(() {
      _activeYoutubeId = null;
      _isPlayerLoading = true;
      _isPlayerInitialized = false;
    });

    // 1. Check local offline download
    if (!kIsWeb &&
        video.localFilePath != null &&
        video.localFilePath!.isNotEmpty) {
      final file = File(video.localFilePath!);
      if (await file.exists()) {
        VideoPlayerController? offlineController;
        try {
          offlineController = VideoPlayerController.file(file);
          _videoController = offlineController;
          await offlineController
              .initialize()
              .timeout(const Duration(seconds: 12));
          if (!mounted) {
            await offlineController.dispose();
            return;
          }
          offlineController.setLooping(_isAutoReplay);
          offlineController.setPlaybackSpeed(_playbackSpeed);
          await offlineController.play();
          offlineController.addListener(_videoListener);
          setState(() {
            _isPlayerInitialized = true;
            _isPlayerLoading = false;
          });
          _startHideControlsTimer();
          return;
        } catch (e) {
          debugPrint('[HowToStartScreen] Offline file init error: $e');
          try {
            await offlineController?.dispose();
          } catch (_) {}
          if (_videoController == offlineController) {
            _videoController = null;
          }
        }
      }
    }

    // 2. Check YouTube play_link / video_url / youtube_video_id -> In-app YoutubeEmbedPlayer
    final String targetStream = video.streamUrl.trim();
    final String ytId = video.youtubeId.isNotEmpty
        ? video.youtubeId
        : VideoModel.extractYoutubeIdFromUrl(targetStream);
    if (ytId.isNotEmpty) {
      if (mounted) {
        setState(() {
          _activeYoutubeId = ytId;
          _isPlayerLoading = false;
          _isPlayerInitialized = false;
        });
      }
      return;
    }

    // 3. Direct streaming video file URL
    if (targetStream.isNotEmpty &&
        (targetStream.startsWith('http://') ||
            targetStream.startsWith('https://'))) {
      VideoPlayerController? pendingController;
      try {
        pendingController =
            VideoPlayerController.networkUrl(Uri.parse(targetStream));
        _videoController = pendingController;

        await pendingController
            .initialize()
            .timeout(const Duration(seconds: 12));
        if (!mounted) {
          await pendingController.dispose();
          return;
        }
        pendingController.setLooping(_isAutoReplay);
        pendingController.setPlaybackSpeed(_playbackSpeed);
        await pendingController.play();

        pendingController.addListener(_videoListener);

        setState(() {
          _isPlayerInitialized = true;
          _isPlayerLoading = false;
        });
        _startHideControlsTimer();
        return;
      } catch (e) {
        debugPrint('[HowToStartScreen] Video controller init error: $e');
        try {
          await pendingController?.dispose();
        } catch (_) {}
        if (_videoController == pendingController) {
          _videoController = null;
        }
        if (mounted) {
          setState(() {
            _isPlayerLoading = false;
          });
        }
      }
    } else {
      // No direct streaming URL
      if (mounted) {
        setState(() {
          _isPlayerLoading = false;
          _isPlayerInitialized = false;
        });
      }
    }
  }

  void _videoListener() {
    if (!mounted) return;
    if (_videoController != null &&
        _videoController!.value.isCompleted &&
        _isAutoReplay) {
      _videoController!.seekTo(Duration.zero);
      _videoController!.play();
    }
    setState(() {});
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
    _videoController?.removeListener(_videoListener);
    _videoController?.dispose();
    _videoController = null;
    _activeYoutubeId = null;
  }

  void _startHideControlsTimer() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted &&
          _videoController != null &&
          _videoController!.value.isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _togglePlayPause() {
    if (_videoController == null || !_isPlayerInitialized) return;
    setState(() {
      if (_videoController!.value.isPlaying) {
        _videoController!.pause();
        _showControls = true;
        _hideControlsTimer?.cancel();
      } else {
        _videoController!.play();
        _startHideControlsTimer();
      }
    });
  }

  void _skipSeconds(int seconds) {
    if (_videoController == null || !_isPlayerInitialized) return;
    final current = _videoController!.value.position;
    final target = current + Duration(seconds: seconds);
    final duration = _videoController!.value.duration;

    if (target < Duration.zero) {
      _videoController!.seekTo(Duration.zero);
    } else if (target > duration) {
      _videoController!.seekTo(duration);
    } else {
      _videoController!.seekTo(target);
    }
    _startHideControlsTimer();
  }

  void _toggleMute() {
    if (_videoController == null) return;
    setState(() {
      _isMuted = !_isMuted;
      _videoController!.setVolume(_isMuted ? 0.0 : 1.0);
    });
  }

  void _setPlaybackSpeed(double speed) {
    if (_videoController == null) return;
    setState(() {
      _playbackSpeed = speed;
      _videoController!.setPlaybackSpeed(speed);
    });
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

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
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

    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.05;
    });

    try {
      final downloaded = await DownloadService.downloadVideo(
        video: _currentVideo,
        onProgress: (p, _, __) {
          if (mounted) setState(() => _downloadProgress = p);
        },
      );
      if (mounted) {
        setState(() {
          _isDownloading = false;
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
        setState(() => _isDownloading = false);
        final bool ytBlocked = e.toString().contains('download እንዳይሆን');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ytBlocked
                  ? (isAm
                      ? 'ይህ video download እንዳይሆን ተደርጓል'
                      : 'This video is disabled from downloading')
                  : (isAm ? 'ማውረድ አልተሳካም: $e' : 'Download failed: $e'),
            ),
            backgroundColor:
                ytBlocked ? const Color(0xFFF59E0B) : const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';

    final Color bgColor =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color surfaceColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color textSecondary =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final bool isMotivation = _currentVideo.isMotivation;
    final bool isGradeLesson = _currentVideo.grade > 0 &&
        _currentVideo.subject.isNotEmpty &&
        _currentVideo.subject != 'መተግበሪያ አጠቃቀም' &&
        _currentVideo.subject != 'የትምህርት ተነሳሽነት';
    final bool isHowToStartVideo = !isMotivation && !isGradeLesson;
    final Color accentColor = isGradeLesson
        ? const Color(0xFFEA580C)
        : (isMotivation ? const Color(0xFF8B5CF6) : const Color(0xFF0284C7));
    final String categoryLabel = isGradeLesson
        ? (isAm
            ? '${_currentVideo.grade}ኛ ክፍል • ${_currentVideo.subject}'
            : 'Grade ${_currentVideo.grade} • ${_currentVideo.subject}')
        : (isMotivation
            ? (isAm ? 'የትምህርት ተነሳሽነት' : 'Study Motivation')
            : (isAm ? 'የመተግበሪያ አጠቃቀም መመሪያ' : 'App Tutorial Guide'));

    final bool isEffectiveLandscape = _isLandscape ||
        MediaQuery.of(context).orientation == Orientation.landscape;

    // Landscape Fullscreen View
    if (isEffectiveLandscape) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildVideoPlayerArea(accentColor, isDark, isAm, true),
              // Landscape Floating Back & Exit
              Positioned(
                top: 14,
                left: 14,
                child: CircleAvatar(
                  backgroundColor: Colors.black54,
                  radius: 20,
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

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: surfaceColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: textPrimary, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isGradeLesson
              ? '${widget.languageCode == "am" ? "${_currentVideo.grade}ኛ ክፍል • " : "Grade ${_currentVideo.grade} • "}${_currentVideo.subject}'
              : (isMotivation
                  ? (isAm ? 'የትምህርት ተነሳሽነት (Motivation)' : 'Study Motivation')
                  : (isAm ? 'የመተግበሪያ አጠቃቀም እና መመሪያ' : 'How to Start Guide')),
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: Icon(
              isEffectiveLandscape
                  ? Icons.crop_portrait_rounded
                  : Icons.crop_landscape_rounded,
              color: accentColor,
            ),
            tooltip: isAm ? 'በጎን አሳይ (Landscape)' : 'Rotate Landscape',
            onPressed: _toggleLandscape,
          ),
          const SizedBox(width: 6),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Divider(color: borderColor, height: 1.0),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Video Player Area (16:9 widescreen ratio)
            Container(
              color: Colors.black,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _buildVideoPlayerArea(accentColor, isDark, isAm, false),
              ),
            ),

            // Support & Feedback Button under How to Start video
            if (isHowToStartVideo)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0284C7), Color(0xFF2563EB)],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _openSupportFeedback,
                      borderRadius: BorderRadius.circular(14),
                      child: Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.support_agent_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isAm
                                  ? 'ጥያቄ / እርዳታ ጠይቅ (Support)'
                                  : 'Contact Support Team',
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white70,
                              size: 16,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // 2. Video Title, Category & Action Bar
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category Badge & Duration
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: accentColor.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          categoryLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: accentColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '· ${_currentVideo.durationText ?? (isAm ? "8 ደቂቃ" : "8 mins")}',
                        style: TextStyle(
                          fontSize: 12,
                          color: textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_isDownloaded) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF10B981).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle_rounded,
                                  color: Color(0xFF10B981), size: 12),
                              const SizedBox(width: 4),
                              Text(
                                isAm ? 'ከመስመር ውጭ (Offline)' : 'Offline',
                                style: const TextStyle(
                                  color: Color(0xFF10B981),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Video Title
                  Text(
                    _currentVideo.title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: textPrimary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Action Buttons (Download, Auto-Replay, Open External)
                  Row(
                    children: [
                      // Download offline button
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isDownloading ? null : _handleDownload,
                          icon: _isDownloading
                              ? SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    value: _downloadProgress > 0.05
                                        ? _downloadProgress
                                        : null,
                                    color: accentColor,
                                  ),
                                )
                              : Icon(
                                  _isDownloaded
                                      ? Icons.download_done_rounded
                                      : Icons.download_rounded,
                                  size: 16,
                                  color: _isDownloaded
                                      ? const Color(0xFF10B981)
                                      : accentColor,
                                ),
                          label: Text(
                            _isDownloading
                                ? '${(_downloadProgress * 100).toInt()}%'
                                : (_isDownloaded
                                    ? (isAm ? 'ወርዷል' : 'Downloaded')
                                    : (isAm ? 'ከመስመር ውጭ አውርድ' : 'Download')),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _isDownloaded
                                  ? const Color(0xFF10B981)
                                  : textPrimary,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: surfaceColor,
                            side: BorderSide(color: borderColor),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(
                                vertical: 9, horizontal: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Auto-replay toggle
                      IconButton.filledTonal(
                        onPressed: () {
                          setState(() {
                            _isAutoReplay = !_isAutoReplay;
                            _videoController?.setLooping(_isAutoReplay);
                          });
                        },
                        icon: Icon(
                          Icons.repeat_rounded,
                          size: 18,
                          color: _isAutoReplay ? accentColor : textSecondary,
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: _isAutoReplay
                              ? accentColor.withValues(alpha: 0.15)
                              : surfaceColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: borderColor),
                          ),
                        ),
                        tooltip: isAm ? 'ድጋሚ አጫውት' : 'Auto Replay',
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Description Card (Expandable)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAm ? 'የመመሪያው ማብራሪያ' : 'Guide Description',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          (_currentVideo.description != null &&
                                  _currentVideo.description!.isNotEmpty)
                              ? _currentVideo.description!
                              : (isAm
                                  ? 'በዚህ የቪዲዮ መመሪያ ውስጥ የመተግበሪያውን ዋና ዋና ገጽታዎች፣ ፈተናዎች እንዴት እንደሚሰሩ እና ከመስመር ውጭ እንዴት እንደሚጠና ዝርዝር ገለጻ ተደርጓል።'
                                  : 'Comprehensive overview of features, test practices, and offline study methods.'),
                          maxLines: _isDescriptionExpanded ? 100 : 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: textSecondary,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 4),
                        GestureDetector(
                          onTap: () => setState(() =>
                              _isDescriptionExpanded = !_isDescriptionExpanded),
                          child: Text(
                            _isDescriptionExpanded
                                ? (isAm ? 'አሳጥር (Show Less)' : 'Show Less')
                                : (isAm
                                    ? 'ተጨማሪ አንብብ (Read More)...'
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

                  const SizedBox(height: 20),

                  // Section Title: Related Guides (3-5 Items)
                  Text(
                    isAm ? 'ተዛማጅ መመሪያዎች እና ቪዲዮዎች' : 'Related Guides & Videos',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Related Video Items (16:9 Cover Cards)
                  _isLoadingRelated
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20.0),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : (_relatedVideos.isEmpty
                          ? Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: Center(
                                child: Text(
                                  isAm
                                      ? 'ተጨማሪ መመሪያዎች በቅርቡ ይጨመራሉ'
                                      : 'More tutorials coming soon',
                                  style: TextStyle(
                                      color: textSecondary, fontSize: 12),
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
                                final rel = _relatedVideos[idx];
                                return _buildRelatedVideoCard(
                                  rel: rel,
                                  surfaceColor: surfaceColor,
                                  borderColor: borderColor,
                                  textPrimary: textPrimary,
                                  textSecondary: textSecondary,
                                  accentColor: accentColor,
                                  isDark: isDark,
                                  isAm: isAm,
                                );
                              },
                            )),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the Video Player Area with Full YouTube/Chewie style controls
  Widget _buildVideoPlayerArea(
      Color accentColor, bool isDark, bool isAm, bool isFullscreen) {
    if (_activeYoutubeId != null && _activeYoutubeId!.isNotEmpty) {
      return YoutubeEmbedPlayer(
        videoId: _activeYoutubeId!,
        title: _currentVideo.title,
        autoPlay: true,
        languageCode: widget.languageCode,
        isFullscreen: isFullscreen,
        onToggleFullscreen: _toggleLandscape,
      );
    }

    if (_isPlayerLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(strokeWidth: 2.5, color: accentColor),
            const SizedBox(height: 10),
            Text(
              isAm ? 'ቪዲዮው በመጫን ላይ ነው...' : 'Loading video player...',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
      );
    }

    if (_isPlayerInitialized && _videoController != null) {
      return GestureDetector(
        onTap: () {
          setState(() => _showControls = !_showControls);
          if (_showControls) _startHideControlsTimer();
        },
        child: Stack(
          alignment: Alignment.center,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: _videoController!.value.aspectRatio,
                child: VideoPlayer(_videoController!),
              ),
            ),

            // Controls Overlay
            if (_showControls) ...[
              // Dark gradient scrim
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black54,
                      Colors.transparent,
                      Colors.black87
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),

              // Center Action: Rewind 10s, Play/Pause, Forward 10s
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    iconSize: 36,
                    color: Colors.white,
                    icon: const Icon(Icons.replay_10_rounded),
                    onPressed: () => _skipSeconds(-10),
                  ),
                  const SizedBox(width: 24),
                  Container(
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      iconSize: 44,
                      color: Colors.white,
                      icon: Icon(
                        _videoController!.value.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      onPressed: _togglePlayPause,
                    ),
                  ),
                  const SizedBox(width: 24),
                  IconButton(
                    iconSize: 36,
                    color: Colors.white,
                    icon: const Icon(Icons.forward_10_rounded),
                    onPressed: () => _skipSeconds(10),
                  ),
                ],
              ),

              // Top Controls (Mute, Speed, Landscape)
              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  children: [
                    // Speed Menu
                    PopupMenuButton<double>(
                      initialValue: _playbackSpeed,
                      icon: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black45,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${_playbackSpeed}x',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                      onSelected: _setPlaybackSpeed,
                      itemBuilder: (context) => _speeds.map((s) {
                        return PopupMenuItem(
                          value: s,
                          child: Text('${s}x',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                        );
                      }).toList(),
                    ),
                    IconButton(
                      icon: Icon(
                          _isMuted
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          color: Colors.white,
                          size: 20),
                      onPressed: _toggleMute,
                    ),
                    IconButton(
                      icon: Icon(
                          isFullscreen
                              ? Icons.fullscreen_exit_rounded
                              : Icons.fullscreen_rounded,
                          color: Colors.white,
                          size: 22),
                      onPressed: _toggleLandscape,
                    ),
                  ],
                ),
              ),

              // Bottom Scrubber Bar & Timestamps
              Positioned(
                left: 12,
                right: 12,
                bottom: 8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        thumbShape:
                            const RoundSliderThumbShape(enabledThumbRadius: 6),
                        trackHeight: 3,
                        activeTrackColor: accentColor,
                        inactiveTrackColor: Colors.white30,
                        thumbColor: accentColor,
                      ),
                      child: Slider(
                        value: _videoController!.value.position.inMilliseconds
                            .toDouble()
                            .clamp(
                                0.0,
                                _videoController!.value.duration.inMilliseconds
                                    .toDouble()),
                        min: 0.0,
                        max: _videoController!.value.duration.inMilliseconds
                            .toDouble(),
                        onChanged: (val) {
                          _videoController!
                              .seekTo(Duration(milliseconds: val.toInt()));
                          _startHideControlsTimer();
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatDuration(_videoController!.value.position),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600),
                          ),
                          Text(
                            _formatDuration(_videoController!.value.duration),
                            style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }

    // Fallback: Cover Art / Thumbnail Card when waiting or in Coming Soon mode
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Cover Thumbnail if available
          if (_currentVideo.thumbnailUrl.isNotEmpty &&
              _currentVideo.thumbnailUrl.startsWith('http'))
            Image.network(
              _currentVideo.thumbnailUrl,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, __, ___) => const SizedBox(),
            ),

          // Informational overlay
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.7),
                  Colors.black.withValues(alpha: 0.3)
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
                    color: accentColor.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child:
                      Icon(Icons.school_rounded, color: accentColor, size: 36),
                ),
                const SizedBox(height: 12),
                Text(
                  _currentVideo.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  isAm
                      ? 'ይህ ቪዲዮ በቅርቡ በቀጥታ ስርጭት ይለቀቃል'
                      : 'This educational guide is being uploaded to the cloud',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () => _initPlayerForVideo(_currentVideo),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(isAm ? 'እንደገና ሞክር' : 'Retry Player'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentColor,
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 16:9 Aspect Ratio Zero-Shadow Cover Card for Related Guides with Continue button
  Widget _buildRelatedVideoCard({
    required VideoModel rel,
    required Color surfaceColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color accentColor,
    required bool isDark,
    required bool isAm,
  }) {
    final bool isRelMotivation = rel.isMotivation;
    final Color relBadgeColor =
        isRelMotivation ? const Color(0xFF8B5CF6) : const Color(0xFF0284C7);
    final String thumbUrl = rel.effectiveCoverUrl;

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _switchVideo(rel),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // PURE 16:9 FULL COVER THUMBNAIL (ZERO INNER SHADOW / ZERO OVERLAY)
              AspectRatio(
                aspectRatio: 16 / 8.0,
                child: (!kIsWeb &&
                        rel.localThumbnailPath != null &&
                        rel.localThumbnailPath!.isNotEmpty &&
                        File(rel.localThumbnailPath!).existsSync())
                    ? Image.file(
                        File(rel.localThumbnailPath!),
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            _buildFallbackThumbnail(relBadgeColor, rel.title),
                      )
                    : (thumbUrl.isNotEmpty && thumbUrl.startsWith('http')
                        ? Image.network(
                            thumbUrl,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _buildFallbackThumbnail(
                                    relBadgeColor, rel.title),
                          )
                        : _buildFallbackThumbnail(relBadgeColor, rel.title)),
              ),

              // Clean Footer with Category Badge, Title & Continue Button
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: relBadgeColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(5),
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
                              const SizedBox(width: 8),
                              Text(
                                rel.durationText ?? '6 mins',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            rel.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    TextButton(
                      onPressed: () => _switchVideo(rel),
                      style: TextButton.styleFrom(
                        foregroundColor: relBadgeColor,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isAm ? 'ቀጥል' : 'Continue',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: relBadgeColor,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded,
                              size: 14, color: relBadgeColor),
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

  Widget _buildFallbackThumbnail(Color badgeColor, String title) {
    final bool isAm = widget.languageCode == 'am';
    final Color bgAshColor =
        widget.isDarkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color iconAshColor =
        widget.isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color textAshColor =
        widget.isDarkMode ? const Color(0xFFCBD5E1) : const Color(0xFF475569);

    return Container(
      width: double.infinity,
      height: double.infinity,
      color: bgAshColor,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.image_outlined,
                size: 26,
                color: iconAshColor.withValues(alpha: 0.8),
              ),
              Transform.rotate(
                angle: -0.785398, // -45 degrees
                child: Container(
                  width: 28,
                  height: 2.2,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            isAm ? 'ምስሉ አልተገኘም' : 'Image load failed',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: textAshColor,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}
