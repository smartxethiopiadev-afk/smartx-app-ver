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
      _downloadProgress = 0.05;
    });

    try {
      final downloaded = await DownloadService.downloadVideo(
        video: _currentVideo,
        quality: pickedQuality,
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
  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';

    final Color bgColor =
        isDark ? const Color(0xFF090D16) : const Color(0xFFF8FAFC);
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
              ? '${isAm ? "${_currentVideo.grade}ኛ ክፍል • " : "Grade ${_currentVideo.grade} • "}${_currentVideo.subject}'
              : (isMotivation
                  ? (isAm ? 'የትምህርት ተነሳሽነት' : 'Study Motivation')
                  : (isAm ? 'የመተግበሪያ አጠቃቀም' : 'How to Start')),
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: Icon(Icons.screen_rotation_rounded,
                color: accentColor, size: 21),
            tooltip: isAm ? 'በጎን አሳይ' : 'Landscape',
            onPressed: _toggleLandscape,
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Divider(color: borderColor, height: 1.0),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.black,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: _buildVideoPlayerArea(accentColor, isAm, false),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: accentColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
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
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF1F2937)
                                      : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.schedule_rounded,
                                        size: 12, color: textSecondary),
                                    const SizedBox(width: 4),
                                    Text(
                                      _currentVideo.durationText ??
                                          (isAm ? '8 ደቂቃ' : '8 mins'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: textSecondary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (_isDownloaded)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981)
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.offline_pin_rounded,
                                          color: Color(0xFF10B981), size: 12),
                                      SizedBox(width: 4),
                                      Text(
                                        'Offline',
                                        style: TextStyle(
                                          color: Color(0xFF10B981),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _currentVideo.title,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w900,
                              color: textPrimary,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed:
                                      _isDownloading ? null : _handleDownload,
                                  icon: _isDownloading
                                      ? const SizedBox(
                                          width: 15,
                                          height: 15,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Icon(
                                          _isDownloaded
                                              ? Icons.download_done_rounded
                                              : Icons.download_rounded,
                                          size: 17,
                                        ),
                                  label: Text(
                                    _isDownloading
                                        ? '${(_downloadProgress * 100).toInt()}%'
                                        : (_isDownloaded
                                            ? (isAm
                                                ? 'Offline ወርዷል'
                                                : 'Downloaded')
                                            : (isAm
                                                ? 'አውርድ (Offline)'
                                                : 'Save Offline')),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _isDownloaded
                                        ? const Color(0xFF10B981)
                                        : accentColor,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 11, horizontal: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _buildActionIconBtn(
                                icon: Icons.repeat_rounded,
                                active: _isAutoReplay,
                                accentColor: accentColor,
                                surfaceColor: isDark
                                    ? const Color(0xFF1F2937)
                                    : const Color(0xFFF8FAFC),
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
                              const SizedBox(width: 8),
                              _buildActionIconBtn(
                                icon: Icons.share_rounded,
                                active: false,
                                accentColor: accentColor,
                                surfaceColor: isDark
                                    ? const Color(0xFF1F2937)
                                    : const Color(0xFFF8FAFC),
                                borderColor: borderColor,
                                textSecondary: textSecondary,
                                tooltip: isAm ? 'አጋራ' : 'Share',
                                onTap: _shareCurrentVideo,
                              ),
                            ],
                          ),
                        ],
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
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.notes_rounded,
                                  size: 18, color: accentColor),
                              const SizedBox(width: 8),
                              Text(
                                isAm ? 'የመመሪያው ማብራሪያ' : 'Guide Description',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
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
                              fontSize: 12.8,
                              color: textSecondary,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () => setState(() =>
                                _isDescriptionExpanded =
                                    !_isDescriptionExpanded),
                            child: Text(
                              _isDescriptionExpanded
                                  ? (isAm ? 'አሳጥር' : 'Show Less')
                                  : (isAm ? 'ተጨማሪ አንብብ...' : 'Read More...'),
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isAm ? 'ቀጣይ መመሪያዎች እና ቪዲዮዎች' : 'Up Next & Related',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            color: textPrimary,
                          ),
                        ),
                        if (_relatedVideos.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${_relatedVideos.length}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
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
                                    const SizedBox(height: 12),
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
          ),
        ],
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
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    (!kIsWeb &&
                            rel.localThumbnailPath != null &&
                            rel.localThumbnailPath!.isNotEmpty &&
                            File(rel.localThumbnailPath!).existsSync())
                        ? Image.file(
                            File(rel.localThumbnailPath!),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _buildFallbackThumbnail(
                                    relBadgeColor, rel.title),
                          )
                        : (thumbUrl.isNotEmpty && thumbUrl.startsWith('http')
                            ? Image.network(
                                thumbUrl,
                                headers:
                                    HuggingFaceService.headersForUrl(thumbUrl),
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    _buildFallbackThumbnail(
                                        relBadgeColor, rel.title),
                              )
                            : _buildFallbackThumbnail(
                                relBadgeColor, rel.title)),
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.play_arrow_rounded,
                                color: Colors.white, size: 14),
                            const SizedBox(width: 3),
                            Text(
                              rel.durationText ?? '6 mins',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Row(
                  children: [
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
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: relBadgeColor.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: relBadgeColor,
                        size: 20,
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