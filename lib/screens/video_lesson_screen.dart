import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/video_model.dart';
import '../services/download_service.dart';
import '../services/offline_manager.dart';
import '../services/subscription_service.dart';
import '../services/video_service.dart';
import '../services/video_cache_service.dart';
import '../services/session_guard.dart';
import '../widgets/locked_unit_paywall_dialog.dart';
import 'fullscreen_video_player_screen.dart';
import 'pdf_viewer_screen.dart';

/// Redesigned Modern In-App Video Lesson Screen
/// 100% replaced old YouTube clone with custom in-app playback controls,
/// clean unit lesson breakdown with lock/enrollment logic, lesson notes,
/// offline caching, and real database integration.
class VideoLessonScreen extends StatefulWidget {
  final int grade;
  final String subject;
  final int unitNumber;
  final String unitTitle;
  final bool isDarkMode;
  final String languageCode;
  final VideoModel? initialVideo;
  final List<VideoModel>? initialVideos;

  const VideoLessonScreen({
    super.key,
    required this.grade,
    required this.subject,
    required this.unitNumber,
    required this.unitTitle,
    required this.isDarkMode,
    required this.languageCode,
    this.initialVideo,
    this.initialVideos,
  });

  /// Static helper to open video directly
  static Future<void> openVideo(
    BuildContext context, {
    required VideoModel video,
    List<VideoModel>? playlist,
    required bool isDarkMode,
    required String languageCode,
  }) async {
    final sessionValid = await SessionGuard.validateBeforeAction(context);
    if (!sessionValid || !context.mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoLessonScreen(
          grade: video.grade,
          subject: video.subject,
          unitNumber: video.unitNumber,
          unitTitle: 'Unit ${video.unitNumber}: ${video.subject}',
          isDarkMode: isDarkMode,
          languageCode: languageCode,
          initialVideo: video,
          initialVideos: playlist,
        ),
      ),
    );
  }

  @override
  State<VideoLessonScreen> createState() => _VideoLessonScreenState();
}

class _VideoLessonScreenState extends State<VideoLessonScreen> {
  bool _isLoading = true;
  bool _isGradeUnlocked = false;

  List<VideoModel> _videos = [];
  VideoModel? _currentVideo;

  // Tabs: 0 = Content / Video Parts, 1 = Notes & Formulas, 2 = Ask Tutor
  int _activeTab = 0;

  // Video Player Controller & UI State
  VideoPlayerController? _videoController;
  bool _isPlayerInitializing = false;
  bool _showControls = true;
  Timer? _controlsHideTimer;
  double _playbackSpeed = 1.0;
  String _selectedQuality = '1080p HD';

  // Real Bookmarks
  final Set<String> _bookmarkedIds = {};

  // Download Tracking
  final Map<String, double> _downloadProgress = {};
  final Set<String> _downloadingIds = {};
  final Set<String> _downloadedIds = {};

  static const List<double> _availableSpeeds = [0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    SubscriptionService.addListener(_onSubscriptionChanged);
    DownloadService.tasksNotifier.addListener(_onDownloadTaskUpdate);
    OfflineManager.addListener(_onOfflineChanged);

    _checkSubscription();
    _loadBookmarks();
    _loadVideos();
  }

  @override
  void dispose() {
    SubscriptionService.removeListener(_onSubscriptionChanged);
    DownloadService.tasksNotifier.removeListener(_onDownloadTaskUpdate);
    OfflineManager.removeListener(_onOfflineChanged);
    _controlsHideTimer?.cancel();
    _disposeActivePlayer();
    super.dispose();
  }

  void _disposeActivePlayer() {
    _videoController?.removeListener(_onVideoTick);
    _videoController?.dispose();
    _videoController = null;
  }

  void _onSubscriptionChanged() {
    if (mounted) _checkSubscription();
  }

  void _onOfflineChanged() {
    if (mounted) _syncDownloadedIds();
  }

  void _onDownloadTaskUpdate() {
    if (!mounted) return;
    final tasks = DownloadService.activeTasks;
    setState(() {
      _downloadingIds.clear();
      for (final task in tasks.values) {
        if (task.type == DownloadType.videoLesson) {
          final vidId = task.taskId.replaceFirst('vid_', '');
          _downloadingIds.add(vidId);
          _downloadProgress[vidId] = task.progress;
        }
      }
    });
  }

  Future<void> _checkSubscription() async {
    final unlocked = await SubscriptionService.isGradeUnlocked(
      widget.grade,
      subject: widget.subject,
    );
    if (mounted) {
      setState(() => _isGradeUnlocked = unlocked);
    }
  }

  Future<void> _loadBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList('bookmarked_lesson_ids') ?? [];
      if (mounted) {
        setState(() {
          _bookmarkedIds
            ..clear()
            ..addAll(saved);
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleBookmark(VideoModel video) async {
    final prefs = await SharedPreferences.getInstance();
    final bool isAm = widget.languageCode == 'am';
    final bool isSaved = _bookmarkedIds.contains(video.id);

    setState(() {
      if (isSaved) {
        _bookmarkedIds.remove(video.id);
      } else {
        _bookmarkedIds.add(video.id);
      }
    });
    await prefs.setStringList('bookmarked_lesson_ids', _bookmarkedIds.toList());

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isSaved
                ? (isAm ? 'ከትምህርት ማስታወሻዎች ተወግዷል' : 'Removed from bookmarks')
                : (isAm ? 'ወደ ትምህርት ማስታወሻዎች ተቀምጧል' : 'Saved to bookmarks'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _syncDownloadedIds() async {
    final offlineList = await OfflineManager.getOfflineVideos();
    final offlineMap = {for (final v in offlineList) v.id: v};
    if (mounted) {
      setState(() {
        _downloadedIds
          ..clear()
          ..addAll(offlineMap.keys);
        _videos = _videos.map((v) {
          final saved = offlineMap[v.id];
          if (saved != null) {
            return v.copyWith(
              localFilePath: saved.localFilePath,
              localThumbnailPath: saved.localThumbnailPath,
              fileSize: saved.fileSize,
            );
          }
          return v;
        }).toList();

        if (_currentVideo != null && offlineMap.containsKey(_currentVideo!.id)) {
          final saved = offlineMap[_currentVideo!.id]!;
          _currentVideo = _currentVideo!.copyWith(
            localFilePath: saved.localFilePath,
            localThumbnailPath: saved.localThumbnailPath,
            fileSize: saved.fileSize,
          );
        }
      });
    }
  }

  Future<void> _loadVideos() async {
    setState(() => _isLoading = true);

    // 1. Instant load from local cache
    try {
      final cached = await VideoCacheService().getCachedSubjectVideos(
        widget.grade,
        widget.subject,
      );
      if (cached.isNotEmpty && mounted) {
        setState(() {
          _videos = cached;
          _isLoading = false;
        });
        _initInitialVideo(cached);
      }
    } catch (_) {}

    // 2. Fetch fresh videos from database / network
    try {
      List<VideoModel> fetched = [];
      if (widget.initialVideos != null && widget.initialVideos!.isNotEmpty) {
        fetched = List<VideoModel>.from(widget.initialVideos!);
      } else {
        fetched = await VideoService.fetchVideos(
          grade: widget.grade,
          subject: widget.subject,
        );
      }

      if (mounted) {
        if (fetched.isNotEmpty) {
          setState(() {
            _videos = fetched;
            _isLoading = false;
          });
          // Cache to local storage
          VideoCacheService().cacheSubjectVideos(widget.grade, widget.subject, fetched);
          _syncDownloadedIds();
          _initInitialVideo(fetched);
        } else {
          // If network failed and cache was empty, check offline downloads
          final offlineList = await OfflineManager.getOfflineVideos();
          final matching = offlineList
              .where((v) => v.grade == widget.grade && v.subject.toLowerCase() == widget.subject.toLowerCase())
              .toList();
          setState(() {
            _videos = matching;
            _isLoading = false;
          });
          if (matching.isNotEmpty) {
            _initInitialVideo(matching);
          }
        }
      }
    } catch (e) {
      debugPrint('[VideoLessonScreen] Error fetching videos: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _initInitialVideo(List<VideoModel> list) {
    if (_currentVideo != null) return;
    VideoModel? target = widget.initialVideo;
    if (target == null && list.isNotEmpty) {
      if (widget.unitNumber > 0) {
        target = list.where((v) => v.unitNumber == widget.unitNumber).firstOrNull;
      }
      target ??= list.first;
    }
    if (target != null) {
      _selectAndPlayVideo(target, autoPlay: false);
    }
  }

  bool _isVideoUnlocked(VideoModel video) {
    return video.isUnlocked ||
        video.unitNumber <= 1 ||
        _isGradeUnlocked ||
        SubscriptionService.isVideoUnitAccessibleSync(
          widget.grade,
          video.unitNumber,
          subject: widget.subject,
        );
  }

  void _openLockedUnitPaywall(VideoModel video) {
    LockedUnitPaywallDialog.show(
      context,
      grade: widget.grade,
      subject: widget.subject,
      unitNumber: video.unitNumber,
      video: video,
      customTitle: 'Grade ${widget.grade} ${widget.subject} • Unit ${video.unitNumber}',
      customSubtitle: widget.languageCode == 'am'
          ? 'ይህ የቪዲዮ ትምህርት የተቆለፈ ነው። ለመክፈት ከታች ካሉት አማራጮች አንዱን ይምረጡ፡'
          : 'This video lesson is locked. Enroll to unlock the full course and access telegram tutor support:',
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      onUnlocked: () {
        _checkSubscription();
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _selectAndPlayVideo(VideoModel video, {bool autoPlay = true}) async {
    if (!_isVideoUnlocked(video)) {
      _openLockedUnitPaywall(video);
      return;
    }

    _disposeActivePlayer();
    setState(() {
      _currentVideo = video;
      _isPlayerInitializing = true;
      _showControls = true;
    });

    try {
      // 1. Offline file on disk
      if (!kIsWeb && video.localFilePath != null && video.localFilePath!.isNotEmpty) {
        final file = File(video.localFilePath!);
        if (await file.exists()) {
          final ctrl = VideoPlayerController.file(file);
          await ctrl.initialize();
          await ctrl.setPlaybackSpeed(_playbackSpeed);
          ctrl.addListener(_onVideoTick);
          if (autoPlay) await ctrl.play();
          if (mounted) {
            setState(() {
              _videoController = ctrl;
              _isPlayerInitializing = false;
              _selectedQuality = 'Offline HD';
            });
            _startHideControlsTimer();
          }
          return;
        }
      }

      // 2. Streamable direct MP4 / Cloud storage / Stream URL
      final String streamUrl = video.streamUrl.trim();
      if (streamUrl.isNotEmpty && streamUrl.startsWith('http')) {
        final ctrl = VideoPlayerController.networkUrl(Uri.parse(streamUrl));
        await ctrl.initialize();
        await ctrl.setPlaybackSpeed(_playbackSpeed);
        ctrl.addListener(_onVideoTick);
        if (autoPlay) await ctrl.play();

        if (mounted) {
          setState(() {
            _videoController = ctrl;
            _isPlayerInitializing = false;
          });
          _startHideControlsTimer();
        }
        return;
      }

      // Fallback: coming soon or placeholder
      if (mounted) {
        setState(() {
          _isPlayerInitializing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isPlayerInitializing = false;
        });
      }
    }
  }

  void _onVideoTick() {
    if (!mounted) return;
    setState(() {});
  }

  void _startHideControlsTimer() {
    _controlsHideTimer?.cancel();
    _controlsHideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _videoController != null && _videoController!.value.isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _togglePlayPause() {
    final ctrl = _videoController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (ctrl.value.isPlaying) {
      ctrl.pause();
      setState(() => _showControls = true);
      _controlsHideTimer?.cancel();
    } else {
      ctrl.play();
      _startHideControlsTimer();
    }
  }

  void _seekRelative(int seconds) {
    final ctrl = _videoController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final current = ctrl.value.position;
    final target = current + Duration(seconds: seconds);
    final clamped = Duration(
      milliseconds: target.inMilliseconds.clamp(0, ctrl.value.duration.inMilliseconds),
    );
    ctrl.seekTo(clamped);
    _startHideControlsTimer();
  }

  void _setPlaybackSpeed(double speed) {
    final ctrl = _videoController;
    if (ctrl != null && ctrl.value.isInitialized) {
      ctrl.setPlaybackSpeed(speed);
    }
    setState(() => _playbackSpeed = speed);
  }

  Future<void> _startDownload(VideoModel video) async {
    if (!_isVideoUnlocked(video)) {
      _openLockedUnitPaywall(video);
      return;
    }

    try {
      setState(() => _downloadingIds.add(video.id));

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.languageCode == 'am'
                      ? 'የትምህርት ቪዲዮው ወደ ስልክዎ ማከማቻ እየወረደ ነው...'
                      : 'Downloading lesson into secure app storage...',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF1E293B),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );

      await DownloadService.downloadVideo(video: video);
      if (mounted) {
        setState(() {
          _downloadingIds.remove(video.id);
          _downloadedIds.add(video.id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.languageCode == 'am'
                  ? 'ቪዲዮው በተሳካ ሁኔታ መውረድ ጀምሯል!'
                  : 'Video download started successfully!',
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _downloadingIds.remove(video.id));
      }
    }
  }

  void _shareLesson(VideoModel video) {
    Share.share(
      '${video.title}\nGrade ${widget.grade} ${widget.subject} on Ethio Concept Center App!\nhttps://t.me/Ethio_concept_center',
    );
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
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

    final Color bgColor = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    const Color brandPrimary = Color(0xFF1E60D5);

    final active = _currentVideo;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        scrolledUnderElevation: 0,
        backgroundColor: cardBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: isAm ? 'ተመለስ' : 'Back',
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Grade ${widget.grade} • ${widget.subject}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
            Text(
              widget.unitTitle,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: subColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          if (active != null && _isVideoUnlocked(active))
            IconButton(
              icon: Icon(
                _bookmarkedIds.contains(active.id) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                color: _bookmarkedIds.contains(active.id) ? brandPrimary : textColor,
              ),
              tooltip: isAm ? 'አስታውስ' : 'Bookmark',
              onPressed: () => _toggleBookmark(active),
            ),
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textColor),
            tooltip: isAm ? 'እንደገና ጫን' : 'Refresh',
            onPressed: _loadVideos,
          ),
        ],
      ),
      body: _isLoading && _videos.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isAm ? 'የትምህርት ቪዲዮዎችን በመጫን ላይ...' : 'Loading video lessons...',
                    style: TextStyle(color: subColor, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            )
          : (_videos.isEmpty
              ? _buildOfflineNoVideosBox(isAm, textColor, subColor)
              : Column(
                  children: [
                    // 1. IN-APP CUSTOM VIDEO PLAYER CONTAINER
                    _buildInAppVideoPlayer(isAm, isLight),

                    // 2. SCROLLABLE DETAILS & LESSON UNITS
                    Expanded(
                      child: ListView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.zero,
                        children: [
                          if (active != null) _buildVideoInfoCard(active, isAm, isLight, textColor, subColor, cardBg, borderColor),

                          // 3. SEGMENTED TABS
                          _buildSegmentedTabBar(isAm, isLight, textColor, subColor, cardBg, borderColor),

                          // TAB CONTENT
                          if (_activeTab == 0)
                            _buildCourseContentTab(isAm, isLight, textColor, subColor, cardBg, borderColor)
                          else if (_activeTab == 1)
                            _buildOverviewNotesTab(isAm, isLight, textColor, subColor, cardBg, borderColor)
                          else
                            _buildAskTutorTab(isAm, isLight, textColor, subColor, cardBg, borderColor),

                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ],
                )),
    );
  }

  /// 1. IN-APP CUSTOM VIDEO PLAYER
  Widget _buildInAppVideoPlayer(bool isAm, bool isLight) {
    final ctrl = _videoController;
    final bool isInitialized = ctrl != null && ctrl.value.isInitialized;
    final position = isInitialized ? ctrl.value.position : Duration.zero;
    final duration = isInitialized ? ctrl.value.duration : Duration.zero;

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Video Output or Thumbnail
            if (isInitialized)
              Center(
                child: AspectRatio(
                  aspectRatio: ctrl.value.aspectRatio,
                  child: VideoPlayer(ctrl),
                ),
              )
            else if (_isPlayerInitializing)
              const Center(
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.8),
                ),
              )
            else
              _buildCoverOrPlaceholder(isAm),

            // Tap detector to toggle custom controls
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () {
                setState(() => _showControls = !_showControls);
                if (_showControls) _startHideControlsTimer();
              },
            ),

            // Custom Controls Overlay
            if (_showControls && !_isPlayerInitializing)
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0x80000000),
                      Colors.transparent,
                      Colors.transparent,
                      Color(0x99000000),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Top Bar (Speed + Quality Badges)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          // Quality Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _selectedQuality,
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Speed Selector
                          PopupMenuButton<double>(
                            initialValue: _playbackSpeed,
                            onSelected: _setPlaybackSpeed,
                            color: const Color(0xFF1E293B),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${_playbackSpeed}x',
                                style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                              ),
                            ),
                            itemBuilder: (context) => _availableSpeeds
                                .map((s) => PopupMenuItem(
                                      value: s,
                                      child: Text(
                                        '${s}x Speed',
                                        style: TextStyle(
                                          color: s == _playbackSpeed ? const Color(0xFF38BDF8) : Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ))
                                .toList(),
                          ),
                        ],
                      ),
                    ),

                    // Center Playback Buttons: -10s, Play/Pause, +10s
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.replay_10_rounded, color: Colors.white, size: 32),
                          onPressed: () => _seekRelative(-10),
                        ),
                        const SizedBox(width: 20),
                        InkWell(
                          onTap: _togglePlayPause,
                          borderRadius: BorderRadius.circular(32),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E60D5).withValues(alpha: 0.9),
                              shape: BoxShape.circle,
                              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10)],
                            ),
                            child: Icon(
                              (ctrl != null && ctrl.value.isPlaying) ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 34,
                            ),
                          ),
                        ),
                        const SizedBox(width: 20),
                        IconButton(
                          icon: const Icon(Icons.forward_10_rounded, color: Colors.white, size: 32),
                          onPressed: () => _seekRelative(10),
                        ),
                      ],
                    ),

                    // Bottom Bar (Progress Scrubber & Fullscreen)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Text(
                                _formatDuration(position),
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 3,
                                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                                    activeTrackColor: const Color(0xFF1E60D5),
                                    inactiveTrackColor: Colors.white24,
                                    thumbColor: Colors.white,
                                  ),
                                  child: Slider(
                                    value: duration.inMilliseconds > 0
                                        ? position.inMilliseconds.clamp(0, duration.inMilliseconds).toDouble()
                                        : 0.0,
                                    max: duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1.0,
                                    onChanged: (val) {
                                      if (ctrl != null && ctrl.value.isInitialized) {
                                        ctrl.seekTo(Duration(milliseconds: val.toInt()));
                                      }
                                    },
                                  ),
                                ),
                              ),
                              Text(
                                _formatDuration(duration),
                                style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                icon: const Icon(Icons.fullscreen_rounded, color: Colors.white, size: 22),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () {
                                  if (_currentVideo != null) {
                                    FullscreenVideoPlayerScreen.open(
                                      context,
                                      controller: _videoController,
                                      title: _currentVideo!.title,
                                      subtitle: 'Grade ${widget.grade} ${widget.subject}',
                                      isDarkMode: widget.isDarkMode,
                                      languageCode: widget.languageCode,
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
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

  Widget _buildCoverOrPlaceholder(bool isAm) {
    final v = _currentVideo;
    if (v != null && (v.isGoogleDrive || v.hasDirectStream)) {
      return _buildSecureVideoCard(v, isAm);
    }
    if (v != null && v.effectiveCoverUrl.isNotEmpty && v.effectiveCoverUrl.startsWith('http')) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            v.effectiveCoverUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildPlaceholderFallback(isAm),
          ),
          Center(
            child: InkWell(
              onTap: () => _selectAndPlayVideo(v),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 40),
              ),
            ),
          ),
        ],
      );
    }
    return _buildPlaceholderFallback(isAm);
  }

  Widget _buildSecureVideoCard(VideoModel v, bool isAm) {
    final bool isDownloaded = _downloadedIds.contains(v.id);
    final bool isDownloading = _downloadingIds.contains(v.id);

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0D2353), Color(0xFF1E293B), Color(0xFF0F172A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E60D5).withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF38BDF8), width: 1.2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline_rounded, color: Color(0xFF38BDF8), size: 16),
                    const SizedBox(width: 6),
                    Text(
                      isAm ? 'የተጠበቀ የቪዲዮ ትምህርት' : 'Protected Video Lesson',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                v.title.isNotEmpty ? v.title : 'Unit ${v.unitNumber} Video Lesson',
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 14.5,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _selectAndPlayVideo(v),
                    icon: const Icon(Icons.play_circle_fill_rounded, size: 18, color: Colors.white),
                    label: Text(
                      isAm ? 'ትምህርቱን ጀምር' : 'Play Lesson In-App',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E60D5),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: isDownloading ? null : () => _startDownload(v),
                    icon: isDownloading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF38BDF8)),
                          )
                        : Icon(
                            isDownloaded ? Icons.check_circle_rounded : Icons.download_rounded,
                            size: 18,
                            color: isDownloaded ? const Color(0xFF10B981) : const Color(0xFF38BDF8),
                          ),
                    label: Text(
                      isDownloaded
                          ? (isAm ? 'በስልክዎ ወርዷል' : 'Downloaded')
                          : (isDownloading
                              ? (isAm ? 'እየወረደ ነው...' : 'Downloading...')
                              : (isAm ? 'በስልክ ሜሞሪ አውርድ' : 'Save Offline')),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: isDownloaded ? const Color(0xFF10B981) : const Color(0xFF38BDF8),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: isDownloaded ? const Color(0xFF10B981) : const Color(0xFF38BDF8),
                        width: 1.2,
                      ),
                      backgroundColor: Colors.white.withValues(alpha: 0.10),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                isAm
                    ? '🔒 ይዘቱ በመተግበሪያው ውስጥ በምስጢር የተጠበቀ ነው'
                    : '🔒 Confidential in-app protected educational content',
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholderFallback(bool isAm) {
    return Container(
      color: const Color(0xFF0F172A),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF1E60D5).withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.play_arrow_rounded, color: Color(0xFF38BDF8), size: 36),
          ),
          const SizedBox(height: 8),
          Text(
            _currentVideo?.title ?? (isAm ? 'ትምህርቱን ለመክፈት ይጫኑ' : 'Tap to start lesson'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// 2. Video Information Card (Strictly NO fake likes/comments)
  Widget _buildVideoInfoCard(
    VideoModel video,
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    final bool isDownloaded = _downloadedIds.contains(video.id) || video.isOfflineDownloaded;
    final bool isDownloading = _downloadingIds.contains(video.id);
    final double prog = _downloadProgress[video.id] ?? 0.0;
    final bool isSaved = _bookmarkedIds.contains(video.id);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(bottom: BorderSide(color: borderColor, width: 1.0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tags Row: Grade, Subject, Unit, Duration
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E60D5).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Grade ${widget.grade}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E60D5),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  widget.subject,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF10B981),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF334155),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  video.partNumber > 0 ? 'Part ${video.partNumber}' : 'Unit ${video.unitNumber}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: subColor,
                  ),
                ),
              ),
              if (video.durationText != null && video.durationText!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF334155),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    video.durationText!,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: subColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Title
          Text(
            video.title.isNotEmpty ? video.title : 'Unit ${video.unitNumber} Video Lesson',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
              color: textColor,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),

          // Action Buttons: Download for Offline, Bookmark, Share
          Row(
            children: [
              // Download Button
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isDownloading ? null : () => _startDownload(video),
                  icon: isDownloading
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(value: prog > 0 ? prog : null, strokeWidth: 2),
                        )
                      : Icon(
                          isDownloaded ? Icons.check_circle_rounded : Icons.download_rounded,
                          size: 16,
                          color: isDownloaded ? const Color(0xFF10B981) : const Color(0xFF1E60D5),
                        ),
                  label: Text(
                    isDownloaded
                        ? (isAm ? 'Offline ወርዷል' : 'Downloaded')
                        : (isDownloading ? '${(prog * 100).toInt()}%' : (isAm ? 'አውርድ (Download)' : 'Download')),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: isDownloaded ? const Color(0xFF10B981) : const Color(0xFF1E60D5),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: isDownloaded
                          ? const Color(0xFF10B981).withValues(alpha: 0.5)
                          : const Color(0xFF1E60D5).withValues(alpha: 0.5),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Bookmark Button
              IconButton(
                onPressed: () => _toggleBookmark(video),
                icon: Icon(
                  isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  color: isSaved ? const Color(0xFF1E60D5) : subColor,
                  size: 20,
                ),
                tooltip: isAm ? 'ማስታወሻ' : 'Save Note',
                style: IconButton.styleFrom(
                  backgroundColor: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: borderColor),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Share Button
              IconButton(
                onPressed: () => _shareLesson(video),
                icon: Icon(Icons.share_rounded, color: subColor, size: 20),
                tooltip: isAm ? 'አጋራ' : 'Share',
                style: IconButton.styleFrom(
                  backgroundColor: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: borderColor),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 3. Segmented Tab Bar
  Widget _buildSegmentedTabBar(
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _buildSegmentTabItem(
            index: 0,
            title: isAm ? 'የትምህርት ክፍሎች' : 'Course Content',
            icon: Icons.video_collection_rounded,
          ),
          _buildSegmentTabItem(
            index: 1,
            title: isAm ? 'ማስታወሻ' : 'Notes & Formulas',
            icon: Icons.menu_book_rounded,
          ),
          _buildSegmentTabItem(
            index: 2,
            title: isAm ? 'የአስተማሪ ድጋፍ' : 'Ask Tutor',
            icon: Icons.send_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentTabItem({required int index, required String title, required IconData icon}) {
    final bool isSelected = _activeTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = index),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isSelected ? const [BoxShadow(color: Colors.black12, blurRadius: 4)] : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: isSelected ? const Color(0xFF1E60D5) : const Color(0xFF64748B),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                    color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// TAB 0: Course Content & Video Parts (with Lock/Unlock Logic)
  Widget _buildCourseContentTab(
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    // Group videos by unit
    final Map<int, List<VideoModel>> grouped = {};
    for (final v in _videos) {
      grouped.putIfAbsent(v.unitNumber, () => []).add(v);
    }
    grouped.forEach((u, list) => list.sort((a, b) => a.partNumber.compareTo(b.partNumber)));

    final sortedUnits = grouped.keys.toList()..sort();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: sortedUnits.map((uNum) {
          final unitVideos = grouped[uNum] ?? [];
          final bool isUnitFree = uNum <= 1;
          final bool isUnlocked = isUnitFree ||
              _isGradeUnlocked ||
              SubscriptionService.isVideoUnitAccessibleSync(
                widget.grade,
                uNum,
                subject: widget.subject,
              );

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isUnlocked ? borderColor : const Color(0xFFF59E0B).withValues(alpha: 0.35),
                width: 1.0,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Unit Section Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  color: isUnlocked
                      ? (isLight ? const Color(0xFFF8FAFC) : const Color(0xFF1E293B))
                      : const Color(0xFFF59E0B).withValues(alpha: 0.1),
                  child: Row(
                    children: [
                      Icon(
                        isUnlocked ? Icons.folder_open_rounded : Icons.lock_rounded,
                        size: 16,
                        color: isUnlocked ? const Color(0xFF1E60D5) : const Color(0xFFF59E0B),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isAm ? 'ምዕራፍ $uNum ትምህርቶች' : 'Unit $uNum Lessons',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: isUnlocked
                              ? const Color(0xFF10B981).withValues(alpha: 0.15)
                              : const Color(0xFFF59E0B).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isUnlocked
                              ? (isUnitFree ? (isAm ? 'ነጻ (Free Preview)' : 'Free Preview') : (isAm ? 'ተከፍቷል' : 'Unlocked'))
                              : (isAm ? 'ለመክፈት ይመዝገቡ' : 'Enroll to Unlock'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: isUnlocked ? const Color(0xFF10B981) : const Color(0xFFD97706),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Video Parts in this Unit
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: unitVideos.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                  itemBuilder: (context, idx) {
                    final video = unitVideos[idx];
                    final bool isPlaying = _currentVideo?.id == video.id;

                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      leading: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: isPlaying
                              ? const Color(0xFF1E60D5)
                              : (isUnlocked
                                  ? const Color(0xFF1E60D5).withValues(alpha: 0.12)
                                  : Colors.grey.withValues(alpha: 0.15)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          isPlaying
                              ? Icons.volume_up_rounded
                              : (isUnlocked ? Icons.play_arrow_rounded : Icons.lock_outline_rounded),
                          color: isPlaying ? Colors.white : (isUnlocked ? const Color(0xFF1E60D5) : Colors.grey),
                          size: 18,
                        ),
                      ),
                      title: Text(
                        video.title.isNotEmpty ? video.title : 'Part ${video.partNumber}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: isPlaying ? FontWeight.w900 : FontWeight.w700,
                          color: isPlaying ? const Color(0xFF1E60D5) : textColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        video.durationText ?? (isAm ? 'የቪዲዮ ክፍል' : 'Video Lesson'),
                        style: TextStyle(fontSize: 11, color: subColor),
                      ),
                      trailing: isUnlocked
                          ? (isPlaying
                              ? Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E60D5).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'Playing',
                                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF1E60D5)),
                                  ),
                                )
                              : const Icon(Icons.play_circle_outline_rounded, size: 18, color: Color(0xFF1E60D5)))
                          : const Icon(Icons.lock_rounded, size: 16, color: Color(0xFFF59E0B)),
                      onTap: () {
                        if (isUnlocked) {
                          _selectAndPlayVideo(video, autoPlay: true);
                        } else {
                          _openLockedUnitPaywall(video);
                        }
                      },
                    );
                  },
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  /// TAB 1: Notes & Formulas Tab
  Widget _buildOverviewNotesTab(
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.menu_book_rounded, color: Color(0xFF1E60D5), size: 20),
                    const SizedBox(width: 8),
                    Text(
                      isAm ? 'የምዕራፉ ዋና ዋና ማስታወሻዎች' : 'Unit Key Concepts & Formulas',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  isAm
                      ? 'የዚህ ክፍል የቪዲዮ ትምህርት ዋና ዋና ፎርሙላዎች፣ አጫጭር ማስታወሻዎች እና የማጠቃለያ ነጥቦች በተሟላ መልኩ ተዘጋጅተዋል።'
                      : 'Comprehensive syllabus breakdown, core definitions, formulas, and step-by-step problem-solving tips.',
                  style: TextStyle(fontSize: 12.5, color: subColor, height: 1.4),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PdfViewerScreen(
                          pdfUrl: '',
                          title: '${widget.subject} - Unit ${widget.unitNumber} Short Note',
                          subject: widget.subject,
                          grade: widget.grade,
                          unitNumber: widget.unitNumber,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                  label: Text(isAm ? 'ማስታወሻውን በPDF ክፈት' : 'Open Short Note PDF'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E60D5),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// TAB 2: Ask Tutor / Telegram Support
  Widget _buildAskTutorTab(
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.send_rounded, color: Color(0xFF0088CC), size: 20),
                const SizedBox(width: 8),
                Text(
                  isAm ? 'የአስተማሪ ድጋፍ እና ጥያቄዎች' : 'Priority Tutor Support',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              isAm
                  ? 'በቪዲዮው ላይ ያልገባዎትን ማንኛውንም ጥያቄ በቀጥታ ለቴሌግራም አስተማሪዎ በመላክ ፈጣን ማብራሪያ ማግኘት ይችላሉ።'
                  : 'Ask any questions directly to our subject specialists on Telegram and get priority concept walkthroughs.',
              style: TextStyle(fontSize: 12.5, color: subColor, height: 1.4),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () async {
                final uri = Uri.parse('https://t.me/Ethio_concept_center');
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              icon: const Icon(Icons.send_rounded, size: 16),
              label: Text(isAm ? 'በቴሌግራም አስተማሪን ጠይቅ' : 'Ask Tutor on Telegram'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0088CC),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Clean Offline Box: "Check your internet connection" / "የኢንተርኔት ግንኙነትዎን ያረጋግጡ"
  Widget _buildOfflineNoVideosBox(bool isAm, Color textColor, Color subColor) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        margin: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: widget.isDarkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: widget.isDarkMode ? 0.2 : 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_off_rounded,
                color: Color(0xFFEF4444),
                size: 36,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isAm ? 'የኢንተርኔት ግንኙነትዎን ያረጋግጡ' : 'Check your internet connection',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isAm
                  ? 'የቪዲዮ ትምህርቶችን ከዳታቤዝ ለመጫን እባክዎ ኢንተርኔት ያብሩ ወይም የወረዱትን ትምህርቶች በOffline Hub ይመልከቱ።'
                  : 'Connect to the internet to load video courses from the database, or view downloaded lessons offline.',
              style: TextStyle(
                fontSize: 12.5,
                color: subColor,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loadVideos,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: Text(isAm ? 'እንደገና ሞክር (Retry)' : 'Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E60D5),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
