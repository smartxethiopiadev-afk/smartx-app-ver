import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import '../models/video_model.dart';
import '../services/download_service.dart';
import '../services/offline_manager.dart';
import '../services/subscription_service.dart';
import '../services/video_service.dart';
import '../services/session_guard.dart';
import '../widgets/locked_unit_paywall_dialog.dart';
import 'fullscreen_video_player_screen.dart';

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

  /// Convenience helper to open the full YouTube Watch Page from any screen
  static Future<void> openVideo(
    BuildContext context, {
    required VideoModel video,
    List<VideoModel>? playlist,
    required bool isDarkMode,
    required String languageCode,
  }) async {
    final sessionValid = await SessionGuard.validateBeforeAction(context);
    if (!sessionValid || !context.mounted) return;

    return Navigator.of(context).push(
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
  bool _isOffline = false;
  List<VideoModel> _videos = [];
  VideoModel? _currentVideo;
  int _selectedUnitFilter = 0; // 0 = All units in subject, or specific unit

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'all'; // 'all', 'lecture', 'examples', 'downloaded', 'saved'

  // Active Player Controllers
  VideoPlayerController? _videoController;
  bool _isPlayerInitializing = false;
  String? _playerError;
  bool _showControls = true;
  bool _isControlsLocked = false;
  bool _autoPlayNext = true;
  bool _isLooping = false;
  bool _isMuted = false;
  double _playbackSpeed = 1.0;
  String _selectedQuality = '1080p HD';
  bool _isDescriptionExpanded = false;

  Timer? _controlsHideTimer;
  String? _seekFeedbackText;
  bool _seekFeedbackRight = true;
  Timer? _seekFeedbackTimer;

  // Download tracking state
  final Map<String, double> _downloadProgress = {};
  final Set<String> _downloadingIds = {};
  final Set<String> _downloadedIds = {};

  // YouTube Engagement state (Likes & Saved Bookmarks)
  final Set<String> _likedVideoIds = {};
  final Set<String> _savedVideoIds = {};
  final Map<String, int> _likeCounts = {};

  static const List<double> _availableSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
  static const List<String> _availableQualities = [
    '1080p HD',
    '720p HD',
    '480p',
    '360p Data Saver',
  ];

  @override
  void initState() {
    super.initState();
    _selectedUnitFilter = widget.unitNumber > 0 ? widget.unitNumber : 0;
    OfflineManager.addListener(_onOfflineChanged);
    _loadEngagementPrefs();
    _loadVideos();
  }

  @override
  void dispose() {
    OfflineManager.removeListener(_onOfflineChanged);
    _controlsHideTimer?.cancel();
    _seekFeedbackTimer?.cancel();
    _disposeActivePlayers();
    _searchController.dispose();
    super.dispose();
  }

  void _disposeActivePlayers() {
    _videoController?.removeListener(_onVideoTick);
    _videoController?.dispose();
    _videoController = null;
  }

  void _onOfflineChanged() {
    if (mounted) {
      _syncDownloadedIds();
    }
  }

  Future<void> _loadEngagementPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final liked = prefs.getStringList('yt_liked_video_ids') ?? [];
      final saved = prefs.getStringList('yt_saved_video_ids') ?? [];
      if (mounted) {
        setState(() {
          _likedVideoIds
            ..clear()
            ..addAll(liked);
          _savedVideoIds
            ..clear()
            ..addAll(saved);
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleLike(VideoModel video) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      if (_likedVideoIds.contains(video.id)) {
        _likedVideoIds.remove(video.id);
      } else {
        _likedVideoIds.add(video.id);
      }
    });
    await prefs.setStringList('yt_liked_video_ids', _likedVideoIds.toList());
  }

  Future<void> _toggleSaveBookmark(VideoModel video) async {
    final prefs = await SharedPreferences.getInstance();
    final bool isAm = widget.languageCode == 'am';
    final bool nowSaved = !_savedVideoIds.contains(video.id);
    setState(() {
      if (nowSaved) {
        _savedVideoIds.add(video.id);
      } else {
        _savedVideoIds.remove(video.id);
      }
    });
    await prefs.setStringList('yt_saved_video_ids', _savedVideoIds.toList());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nowSaved
                ? (isAm ? 'ወደ ተቀመጡ ቪዲዮዎች ተጨምሯል' : 'Saved to Watch Later')
                : (isAm ? 'ከተቀመጡ ቪዲዮዎች ተወግዷል' : 'Removed from Watch Later'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  int _getLikeCount(VideoModel video) {
    final base = _likeCounts.putIfAbsent(
      video.id,
      () => 120 + (video.unitNumber * 37) + (video.partNumber * 19),
    );
    return _likedVideoIds.contains(video.id) ? base + 1 : base;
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
    final bool hasNet = await OfflineManager.isNetworkAvailable();
    setState(() {
      _isLoading = true;
      _isOffline = !hasNet;
    });

    try {
      List<VideoModel> list = [];
      if (widget.initialVideos != null && widget.initialVideos!.isNotEmpty) {
        list = List<VideoModel>.from(widget.initialVideos!);
      } else {
        // Fetch all videos for this subject so user can switch units & parts seamlessly
        list = await VideoService.fetchVideos(
          grade: widget.grade,
          subject: widget.subject,
        );
      }

      final offlineList = await OfflineManager.getOfflineVideos();
      final offlineMap = {for (final v in offlineList) v.id: v};

      list = list.map((v) {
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

      if (mounted) {
        VideoModel? target = widget.initialVideo;
        if (target == null && list.isNotEmpty) {
          final unitMatches =
              list.where((v) => v.unitNumber == widget.unitNumber).toList();
          target = unitMatches.isNotEmpty ? unitMatches.first : list.first;
        } else if (target != null) {
          final idx = list.indexWhere((v) => v.id == target!.id);
          if (idx == -1) {
            list.insert(0, target);
          } else {
            target = list[idx];
          }
        }

        setState(() {
          _videos = list;
          _downloadedIds
            ..clear()
            ..addAll(offlineMap.keys);
          _isLoading = false;
        });

        if (target != null) {
          await _selectAndPlayVideo(target, autoPlay: true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  bool _isVideoUnlocked(VideoModel video) {
    return video.isUnlocked ||
        video.unitNumber <= 1 ||
        SubscriptionService.isGradeUnlockedSync(
          widget.grade,
          subject: widget.subject,
        );
  }

  void _handleUpgradeRedirection([VideoModel? video]) {
    final v = video ?? _currentVideo;
    LockedUnitPaywallDialog.show(
      context,
      grade: (v?.grade ?? 0) > 0 ? v!.grade : widget.grade,
      subject: (v != null && v.subject.isNotEmpty) ? v.subject : widget.subject,
      unitNumber: (v?.unitNumber ?? 0) > 0 ? v!.unitNumber : widget.unitNumber,
      customTitle: v?.title,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      video: v,
      onUnlocked: () {
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _selectAndPlayVideo(
    VideoModel video, {
    bool autoPlay = true,
  }) async {
    if (!_isVideoUnlocked(video)) {
      _handleUpgradeRedirection(video);
      return;
    }

    _disposeActivePlayers();
    setState(() {
      _currentVideo = video;
      _isPlayerInitializing = true;
      _playerError = null;
      _showControls = true;
    });

    try {
      // 1. Check if downloaded offline file exists on disk
      if (!kIsWeb &&
          video.localFilePath != null &&
          video.localFilePath!.isNotEmpty) {
        final file = File(video.localFilePath!);
        if (await file.exists()) {
          final ctrl = VideoPlayerController.file(file);
          await ctrl.initialize();
          await ctrl.setLooping(_isLooping);
          await ctrl.setVolume(_isMuted ? 0.0 : 1.0);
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

      // 2. Direct MP4 / Supabase Storage / Stream URL
      String streamUrl = video.streamUrl.trim();
      if (streamUrl.isEmpty || !streamUrl.startsWith('http')) {
        if (!VideoModel.isValidYoutubeId(video.youtubeId)) {
          if (mounted) {
            setState(() {
              _playerError = widget.languageCode == 'am'
                  ? 'ይህ ቪዲዮ በቅርቡ ይጫናል (Coming Soon)'
                  : 'Video lesson coming soon to Ethio Concept Center!';
              _isPlayerInitializing = false;
            });
          }
          return;
        }
      }

      final ctrl = VideoPlayerController.networkUrl(Uri.parse(streamUrl));
      await ctrl.initialize();
      await ctrl.setLooping(_isLooping);
      await ctrl.setVolume(_isMuted ? 0.0 : 1.0);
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
    } catch (e) {
      if (mounted) {
        setState(() {
          _isPlayerInitializing = false;
          _playerError = e.toString();
        });
      }
    }
  }

  void _onVideoTick() {
    final ctrl = _videoController;
    if (ctrl == null || !mounted) return;

    // Check for end of video to trigger AutoPlay Next Part
    if (ctrl.value.isInitialized &&
        !ctrl.value.isPlaying &&
        !_isLooping &&
        ctrl.value.duration > Duration.zero &&
        ctrl.value.position >=
            ctrl.value.duration - const Duration(milliseconds: 300)) {
      if (_autoPlayNext) {
        _playNextVideoPart();
      }
    }
    setState(() {});
  }

  void _playNextVideoPart() {
    if (_currentVideo == null || _videos.isEmpty) return;
    final currentIdx = _videos.indexWhere((v) => v.id == _currentVideo!.id);
    if (currentIdx != -1 && currentIdx + 1 < _videos.length) {
      final nextVideo = _videos[currentIdx + 1];
      if (_isVideoUnlocked(nextVideo)) {
        _selectAndPlayVideo(nextVideo, autoPlay: true);
      }
    }
  }

  void _playPreviousVideoPart() {
    if (_currentVideo == null || _videos.isEmpty) return;
    final currentIdx = _videos.indexWhere((v) => v.id == _currentVideo!.id);
    if (currentIdx > 0) {
      final prevVideo = _videos[currentIdx - 1];
      if (_isVideoUnlocked(prevVideo)) {
        _selectAndPlayVideo(prevVideo, autoPlay: true);
      }
    }
  }

  void _startHideControlsTimer() {
    _controlsHideTimer?.cancel();
    _controlsHideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted &&
          _videoController != null &&
          _videoController!.value.isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControlsOverlay() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _startHideControlsTimer();
  }

  void _seekRelative(int seconds) {
    if (_isControlsLocked) return;
    final ctrl = _videoController;
    if (ctrl == null || !ctrl.value.isInitialized) return;

    final pos = ctrl.value.position;
    final dur = ctrl.value.duration;
    final target = pos + Duration(seconds: seconds);
    final clamped =
        target < Duration.zero ? Duration.zero : (target > dur ? dur : target);
    ctrl.seekTo(clamped);

    _seekFeedbackTimer?.cancel();
    setState(() {
      _seekFeedbackRight = seconds > 0;
      _seekFeedbackText = seconds > 0 ? '+${seconds}s' : '${seconds}s';
    });
    _seekFeedbackTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _seekFeedbackText = null);
    });
    _startHideControlsTimer();
  }

  void _seekToPercent(double fraction) {
    final ctrl = _videoController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final totalMs = ctrl.value.duration.inMilliseconds;
    if (totalMs <= 0) return;
    ctrl.seekTo(Duration(milliseconds: (totalMs * fraction).round()));
    _startHideControlsTimer();
  }

  Future<void> _downloadVideo(VideoModel video) async {
    if (!_isVideoUnlocked(video)) {
      _handleUpgradeRedirection(video);
      return;
    }
    if (_downloadingIds.contains(video.id)) return;

    final bool isAm = widget.languageCode == 'am';
    setState(() {
      _downloadingIds.add(video.id);
      _downloadProgress[video.id] = 0.05;
    });

    try {
      final saved = await DownloadService.downloadVideo(
        video: video,
        onProgress: (progress, received, total) {
          if (mounted) {
            setState(() {
              _downloadProgress[video.id] = progress.clamp(0.05, 1.0);
            });
          }
        },
      );

      if (mounted) {
        setState(() {
          _downloadingIds.remove(video.id);
          _downloadProgress.remove(video.id);
          _downloadedIds.add(video.id);
          final idx = _videos.indexWhere((v) => v.id == video.id);
          if (idx != -1) {
            _videos[idx] = saved;
          }
          if (_currentVideo?.id == video.id) {
            _currentVideo = saved;
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.download_done_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAm
                        ? '«${video.title}» ከነ 16:9 ከቨር ምስሉ ወርዷል! ያለ ኢንተርኔት መመልከት ይችላሉ።'
                        : '"${video.title}" downloaded with 16:9 cover for offline playback!',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloadingIds.remove(video.id);
          _downloadProgress.remove(video.id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAm ? 'ማውረድ አልተሳካም፡ እባክዎ እንደገና ይሞክሩ' : 'Download failed. Please retry.',
            ),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _deleteOfflineVideo(VideoModel video) async {
    final bool isAm = widget.languageCode == 'am';
    await VideoService.deleteDownloadedVideo(video);
    await _syncDownloadedIds();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAm ? 'የወረደው ቪዲዮ ተሰርዟል' : 'Removed offline video copy',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openFullscreen() {
    final video = _currentVideo;
    if (video == null) return;
    if (_videoController != null && _videoController!.value.isInitialized) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => FullscreenVideoPlayerScreen(
            controller: _videoController,
            title: video.title,
            subtitle: '${video.subject} • Unit ${video.unitNumber} Part ${video.partNumber}',
            isDarkMode: widget.isDarkMode,
            languageCode: widget.languageCode,
          ),
        ),
      );
    } else {
      if (video.effectivePlaybackPath.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.languageCode == 'am'
                  ? 'ይህ ቪዲዮ በቅርቡ ይጫናል (Coming Soon)'
                  : 'Video lesson coming soon to Ethio Concept Center!',
            ),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      FullscreenVideoPlayerScreen.open(
        context,
        videoUrl: video.effectivePlaybackPath,
        title: video.title,
        subtitle: '${video.subject} • Unit ${video.unitNumber}',
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
      );
    }
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) return '$hours:$minutes:$seconds';
    return '$minutes:$seconds';
  }

  /// Pure 16:9 Full-Bleed Cover Image with ZERO inner box shadow or dark overlay
  Widget _buildPure16x9CoverImage(VideoModel video, bool isLight) {
    if (!kIsWeb &&
        video.localThumbnailPath != null &&
        video.localThumbnailPath!.isNotEmpty) {
      final file = File(video.localThumbnailPath!);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
        );
      }
    }

    final String coverUrl = video.effectiveCoverUrl;
    if (coverUrl.isNotEmpty && coverUrl.startsWith('http')) {
      return Image.network(
        coverUrl,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return _buildFallbackSubjectCover(video);
        },
        errorBuilder: (_, __, ___) => _buildFallbackSubjectCover(video),
      );
    }
    return _buildFallbackSubjectCover(video);
  }

  Widget _buildFallbackSubjectCover(VideoModel video) {
    final bool isAm = widget.languageCode == 'am';
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: const Color(0xFF0F172A),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.image_outlined, color: Color(0xFF38BDF8), size: 30),
          const SizedBox(height: 4),
          Text(
            '${video.subject} • Unit ${video.unitNumber}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            isAm ? 'ምስል በመጫን ላይ (Coming Soon)' : 'Image Loading • Coming Soon',
            style: const TextStyle(
              color: Color(0xFF94A3B8),
              fontWeight: FontWeight.w600,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

    final Color bgColor =
        isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0A0F1D);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF151F32);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF26334D);
    const Color ytRed = Color(0xFFFF0000);
    const Color primaryColor = Color(0xFF0284C7);

    // Distinct units available in _videos
    final List<int> availableUnits =
        _videos.map((v) => v.unitNumber).toSet().toList()..sort();

    // Filter playlist videos
    final filteredVideos = _videos.where((v) {
      if (_selectedUnitFilter > 0 && v.unitNumber != _selectedUnitFilter) {
        return false;
      }
      if (_selectedFilter == 'lecture' && v.partNumber > 1) {
        return false;
      }
      if (_selectedFilter == 'examples' && v.partNumber == 1) {
        return false;
      }
      if (_selectedFilter == 'downloaded' &&
          !(_downloadedIds.contains(v.id) || v.isOfflineDownloaded)) {
        return false;
      }
      if (_selectedFilter == 'saved' && !_savedVideoIds.contains(v.id)) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        return v.title.toLowerCase().contains(q) ||
            v.subject.toLowerCase().contains(q) ||
            'unit ${v.unitNumber}'.contains(q) ||
            'part ${v.partNumber}'.contains(q);
      }
      return true;
    }).toList();

    final VideoModel? active = _currentVideo;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        scrolledUnderElevation: 0,
        backgroundColor: cardBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: ytRed,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_arrow_rounded, color: Colors.white, size: 14),
                  SizedBox(width: 2),
                  Text(
                    'SmartTube',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${isAm ? '${widget.grade}ኛ ክፍል' : 'Grade ${widget.grade}'} • ${widget.subject}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isAm ? 'ሙሉ ስክሪን' : 'Fullscreen',
            icon: Icon(Icons.fullscreen_rounded, color: textColor),
            onPressed: _openFullscreen,
          ),
          IconButton(
            tooltip: isAm ? 'እንደገና ጫን' : 'Refresh',
            icon: Icon(Icons.refresh_rounded, color: textColor),
            onPressed: _loadVideos,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: primaryColor),
            )
          : Column(
              children: [
                // =============================================================
                // 1. STICKY TOP YOUTUBE VIDEO PLAYER (Height decreased by 25%)
                // =============================================================
                AspectRatio(
                  aspectRatio: 16 / (9 * 0.75), // Height decreased by 25%
                  child: Container(
                    color: Colors.black,
                    child: active != null
                        ? _buildYouTubeTopPlayer(active, isAm, isLight)
                        : Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.video_library_rounded,
                                  size: 38,
                                  color: Color(0xFFEF4444),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  isAm
                                      ? 'ቪዲዮ በቅርቡ ይጫናል (Coming Soon)'
                                      : 'Video lessons coming soon!',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),

                // =============================================================
                // 2. SCROLLABLE YOUTUBE DETAILS, ACTION BAR & VIDEO PARTS LIST
                // =============================================================
                Expanded(
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [
                      if (active != null)
                        _buildActiveVideoDetailsSection(
                          active,
                          isAm: isAm,
                          isLight: isLight,
                          cardBg: cardBg,
                          textColor: textColor,
                          subColor: subColor,
                          borderColor: borderColor,
                        ),

                      // Unit Filter Bar + Search + Playlist Header
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.playlist_play_rounded,
                                      color: ytRed,
                                      size: 24,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      isAm
                                          ? 'የቪዲዮ ክፍሎች (Video Parts)'
                                          : 'Up Next • Video Parts',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        color: textColor,
                                      ),
                                    ),
                                  ],
                                ),
                                // Autoplay Next Toggle
                                Row(
                                  children: [
                                    Text(
                                      isAm ? 'ቀጣይ በራሱ' : 'Autoplay',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: subColor,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    SizedBox(
                                      height: 26,
                                      child: Switch(
                                        value: _autoPlayNext,
                                        activeThumbColor: ytRed,
                                        onChanged: (val) {
                                          setState(() => _autoPlayNext = val);
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // Unit Selector Pills
                            if (availableUnits.length > 1) ...[
                              SizedBox(
                                height: 34,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  children: [
                                    _buildUnitPill(
                                      0,
                                      isAm ? 'ሁሉም ምዕራፎች' : 'All Units',
                                      isLight,
                                    ),
                                    ...availableUnits.map(
                                      (u) => _buildUnitPill(
                                        u,
                                        isAm ? 'ምዕራፍ $u' : 'Unit $u',
                                        isLight,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],

                            // Search Input
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.search_rounded,
                                    color: subColor,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: _searchController,
                                      onChanged: (v) {
                                        setState(() => _searchQuery = v.trim());
                                      },
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: isAm
                                            ? 'የቪዲዮ ክፍል ፈልግ (Part 1, Unit 2)...'
                                            : 'Search video parts or topics...',
                                        hintStyle: TextStyle(
                                          color: subColor,
                                          fontSize: 12.5,
                                        ),
                                        border: InputBorder.none,
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  if (_searchQuery.isNotEmpty)
                                    IconButton(
                                      icon: const Icon(
                                        Icons.clear_rounded,
                                        size: 17,
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),

                            // Filter Chips
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _buildFilterChip(
                                    'all',
                                    isAm
                                        ? 'ሁሉም (${_videos.length})'
                                        : 'All Parts (${_videos.length})',
                                    isLight,
                                  ),
                                  const SizedBox(width: 8),
                                  _buildFilterChip(
                                    'lecture',
                                    isAm ? 'ዋና ትምህርት' : 'Core Lectures',
                                    isLight,
                                  ),
                                  const SizedBox(width: 8),
                                  _buildFilterChip(
                                    'examples',
                                    isAm ? 'የፈተና ምሳሌዎች' : 'Exam Solutions',
                                    isLight,
                                  ),
                                  const SizedBox(width: 8),
                                  _buildFilterChip(
                                    'downloaded',
                                    isAm ? 'የወረዱ (Offline)' : 'Downloaded',
                                    isLight,
                                  ),
                                  const SizedBox(width: 8),
                                  _buildFilterChip(
                                    'saved',
                                    isAm ? 'የተቀመጡ' : 'Saved',
                                    isLight,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Video Parts Cards (16:9 Pure Cover + Footer + Download + Continue)
                      if (filteredVideos.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                          child: Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: borderColor, width: 1.2),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.25),
                                  blurRadius: 12,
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
                                    color: (_isOffline ? const Color(0xFFEF4444) : const Color(0xFF0284C7))
                                        .withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    _isOffline ? Icons.wifi_off_rounded : Icons.video_library_rounded,
                                    size: 34,
                                    color: _isOffline ? const Color(0xFFEF4444) : const Color(0xFF0284C7),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  _isOffline
                                      ? (isAm ? 'የኢንተርኔት ግንኙነት አልተገኘም' : 'No Internet Connection')
                                      : (isAm ? 'በቅርቡ ይጫናል (Coming Soon)' : 'Coming Soon • Video Lessons'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: textColor,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _isOffline
                                      ? (isAm
                                          ? 'እባክዎ የሞባይል ዳታ ወይም ዋይፋይ (Wi-Fi) አብርተው እንደገና ይሞክሩ። የወረዱ ቪዲዮዎችን በDownloads ማግኘት ይችላሉ።'
                                          : 'Please turn on your Mobile Data or Wi-Fi to load lessons. Downloaded lessons are accessible in Downloads.')
                                      : (isAm
                                          ? 'ለዚህ ክፍል እና ምዕራፍ የተዘጋጁ የቪዲዮ ትምህርቶች በአስተማሪዎቻችን በከፍተኛ ጥራት እየተዘጋጁ ሲሆን በቅርቡ የሚለቀቁ ይሆናል።'
                                          : 'Video lectures for this unit are in active production and will be released in the upcoming update.'),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: subColor,
                                    height: 1.45,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 18),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: _loadVideos,
                                    icon: const Icon(Icons.refresh_rounded, size: 18),
                                    label: Text(
                                      isAm ? 'እንደገና ሞክር (Retry)' : 'Retry Loading',
                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _isOffline ? const Color(0xFFEF4444) : const Color(0xFF0284C7),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                          child: Column(
                            children: filteredVideos.map((video) {
                              return _buildVideoPartCard(
                                video: video,
                                isPlayingNow: active?.id == video.id,
                                isAm: isAm,
                                isLight: isLight,
                                cardBg: cardBg,
                                textColor: textColor,
                                subColor: subColor,
                                borderColor: borderColor,
                              );
                            }).toList(),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildYouTubeTopPlayer(
    VideoModel active,
    bool isAm,
    bool isLight,
  ) {
    if (_isPlayerInitializing) {
      return Stack(
        fit: StackFit.expand,
        children: [
          _buildPure16x9CoverImage(active, isLight),
          Center(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.7),
                shape: BoxShape.circle,
              ),
              child: const SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: Color(0xFFFF0000),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final ctrl = _videoController;
    if (ctrl == null || !ctrl.value.isInitialized || _playerError != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          _buildPure16x9CoverImage(active, isLight),
          Center(
            child: ElevatedButton.icon(
              onPressed: () => _selectAndPlayVideo(active, autoPlay: true),
              icon: const Icon(Icons.play_arrow_rounded, size: 24),
              label: Text(
                isAm ? 'ቪዲዮውን አጫውት' : 'Play Video',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF0000),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final bool isPlaying = ctrl.value.isPlaying;
    final Duration position = ctrl.value.position;
    final Duration duration = ctrl.value.duration;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggleControlsOverlay,
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio:
                  ctrl.value.aspectRatio > 0 ? ctrl.value.aspectRatio : 16 / (9 * 0.88),
              child: VideoPlayer(ctrl),
            ),
          ),

          // Left & Right Double-Tap Zones (-10s / +10s)
          if (!_isControlsLocked)
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _toggleControlsOverlay,
                    onDoubleTap: () => _seekRelative(-10),
                    child: const SizedBox.expand(),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _toggleControlsOverlay,
                    onDoubleTap: () => _seekRelative(10),
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),

          // Double-tap seek feedback indicator
          if (_seekFeedbackText != null)
            Align(
              alignment: _seekFeedbackRight
                  ? const Alignment(0.55, 0.0)
                  : const Alignment(-0.55, 0.0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _seekFeedbackRight
                          ? Icons.fast_forward_rounded
                          : Icons.fast_rewind_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _seekFeedbackText!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Unlock Pill when locked
          if (_showControls && _isControlsLocked)
            Positioned(
              top: 10,
              left: 12,
              child: ElevatedButton.icon(
                onPressed: () {
                  setState(() => _isControlsLocked = false);
                  _startHideControlsTimer();
                },
                icon: const Icon(Icons.lock_open_rounded, size: 16),
                label: Text(isAm ? 'ክፈት' : 'Unlock'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black87,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
              ),
            ),

          // Full YouTube Player Controls Overlay
          if (_showControls && !_isControlsLocked)
            Container(
              color: Colors.black.withValues(alpha: 0.42),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Top Player Bar: Quality, Speed, Mute, Lock
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${isAm ? 'ክፍል' : 'Part'} ${active.partNumber} • $_selectedQuality',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Spacer(),
                      // Mute toggle
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          final nextMute = !_isMuted;
                          ctrl.setVolume(nextMute ? 0.0 : 1.0);
                          setState(() => _isMuted = nextMute);
                          _startHideControlsTimer();
                        },
                        icon: Icon(
                          _isMuted
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      // Lock controls
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          setState(() => _isControlsLocked = true);
                        },
                        icon: const Icon(
                          Icons.lock_outline_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                      // Quality Selector
                      PopupMenuButton<String>(
                        initialValue: _selectedQuality,
                        color: const Color(0xFF151F32),
                        onSelected: (q) {
                          setState(() => _selectedQuality = q);
                          _startHideControlsTimer();
                        },
                        itemBuilder: (context) => _availableQualities
                            .map(
                              (q) => PopupMenuItem<String>(
                                value: q,
                                child: Text(
                                  q,
                                  style: TextStyle(
                                    color: q == _selectedQuality
                                        ? const Color(0xFF00E5FF)
                                        : Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(
                            Icons.hd_outlined,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                      // Playback Speed Selector
                      PopupMenuButton<double>(
                        initialValue: _playbackSpeed,
                        color: const Color(0xFF151F32),
                        onSelected: (s) {
                          ctrl.setPlaybackSpeed(s);
                          setState(() => _playbackSpeed = s);
                          _startHideControlsTimer();
                        },
                        itemBuilder: (context) => _availableSpeeds
                            .map(
                              (s) => PopupMenuItem<double>(
                                value: s,
                                child: Text(
                                  '${s}x',
                                  style: TextStyle(
                                    color: s == _playbackSpeed
                                        ? const Color(0xFF00E5FF)
                                        : Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${_playbackSpeed}x',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Center Controls: Prev | -10s | Play/Pause | +10s | Next
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: _playPreviousVideoPart,
                        icon: const Icon(
                          Icons.skip_previous_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () => _seekRelative(-10),
                        icon: const Icon(
                          Icons.replay_10_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 14),
                      GestureDetector(
                        onTap: () {
                          if (isPlaying) {
                            ctrl.pause();
                          } else {
                            ctrl.play();
                          }
                          _startHideControlsTimer();
                        },
                        child: Container(
                          width: 54,
                          height: 54,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF0000),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 34,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      IconButton(
                        onPressed: () => _seekRelative(10),
                        icon: const Icon(
                          Icons.forward_10_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: _playNextVideoPart,
                        icon: const Icon(
                          Icons.skip_next_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ],
                  ),

                  // Bottom Scrubbing Bar + Timestamps + Fullscreen
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      VideoProgressIndicator(
                        ctrl,
                        allowScrubbing: true,
                        colors: const VideoProgressColors(
                          playedColor: Color(0xFFFF0000),
                          bufferedColor: Colors.white38,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${_formatDuration(position)} / ${_formatDuration(duration)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          GestureDetector(
                            onTap: _openFullscreen,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              child: Icon(
                                Icons.fullscreen_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActiveVideoDetailsSection(
    VideoModel active, {
    required bool isAm,
    required bool isLight,
    required Color cardBg,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
  }) {
    final bool isDownloaded =
        _downloadedIds.contains(active.id) || active.isOfflineDownloaded;
    final bool isDownloading = _downloadingIds.contains(active.id);
    final double progress = _downloadProgress[active.id] ?? 0.0;
    final bool isLiked = _likedVideoIds.contains(active.id);
    final bool isSaved = _savedVideoIds.contains(active.id);

    return Container(
      color: cardBg,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Subject & Unit Tags
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${active.subject} • ${isAm ? 'ምዕራፍ' : 'Unit'} ${active.unitNumber}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0284C7),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF0000).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isAm ? 'ክፍል ${active.partNumber}' : 'Part ${active.partNumber}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFFF0000),
                  ),
                ),
              ),
              if (isDownloaded)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.offline_pin_rounded,
                        size: 13,
                        color: Color(0xFF10B981),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isAm ? 'ከመስመር ውጭ ዝግጁ' : 'Offline Ready',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Title
          Text(
            active.title,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
              color: textColor,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),

          // Expandable Description & Chapters Box (YouTube style)
          GestureDetector(
            onTap: () {
              setState(() => _isDescriptionExpanded = !_isDescriptionExpanded);
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isLight
                    ? const Color(0xFFF1F5F9)
                    : const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.menu_book_rounded,
                        size: 15,
                        color: subColor,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          (active.description != null &&
                                  active.description!.isNotEmpty)
                              ? active.description!
                              : (isAm
                                  ? 'የ${active.subject} ምዕራፍ ${active.unitNumber} ዋና ዋና ፅንሰ-ሀሳቦች፣ ቀመሮች እና የፈተና ጥያቄዎች ማብራሪያ።'
                                  : 'Complete curriculum explanation, formulas, and national exam practice for ${active.subject} Unit ${active.unitNumber}.'),
                          maxLines: _isDescriptionExpanded ? 10 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: subColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _isDescriptionExpanded
                            ? (isAm ? 'ይዝጉ' : 'Less')
                            : (isAm ? '...ተጨማሪ' : '...more'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                  if (_isDescriptionExpanded) ...[
                    const SizedBox(height: 10),
                    Text(
                      isAm
                          ? 'የትምህርቱ ዋና ክፍሎች (Chapters):'
                          : 'Key Lesson Chapters (Tap to jump):',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _buildChapterJumpChip('00:00 Intro', 0.0),
                        _buildChapterJumpChip('03:30 Core Theory', 0.25),
                        _buildChapterJumpChip('08:15 Formulas', 0.55),
                        _buildChapterJumpChip('12:40 Exam Practice', 0.80),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // YouTube Horizontal Action Pills Row (Like, Download, Save, Loop, Fullscreen)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                // 1. Like Button
                _buildYouTubeActionPill(
                  icon: isLiked
                      ? Icons.thumb_up_alt_rounded
                      : Icons.thumb_up_off_alt_rounded,
                  label: '${_getLikeCount(active)}',
                  isActive: isLiked,
                  activeColor: const Color(0xFF0284C7),
                  isLight: isLight,
                  textColor: textColor,
                  onTap: () => _toggleLike(active),
                ),
                const SizedBox(width: 8),

                // 2. Download / Offline Button with live progress
                _buildYouTubeActionPill(
                  icon: isDownloading
                      ? Icons.downloading_rounded
                      : (isDownloaded
                          ? Icons.download_done_rounded
                          : Icons.download_rounded),
                  label: isDownloading
                      ? '${(progress * 100).toInt()}%'
                      : (isDownloaded
                          ? (isAm ? 'ወርዷል (Offline)' : 'Downloaded')
                          : (isAm ? 'አውርድ (Download)' : 'Download')),
                  isActive: isDownloaded || isDownloading,
                  activeColor: const Color(0xFF10B981),
                  isLight: isLight,
                  textColor: textColor,
                  onTap: () {
                    if (isDownloaded) {
                      _deleteOfflineVideo(active);
                    } else {
                      _downloadVideo(active);
                    }
                  },
                ),
                const SizedBox(width: 8),

                // 3. Save / Watch Later
                _buildYouTubeActionPill(
                  icon: isSaved
                      ? Icons.bookmark_added_rounded
                      : Icons.bookmark_border_rounded,
                  label: isSaved
                      ? (isAm ? 'ተቀምጧል' : 'Saved')
                      : (isAm ? 'አስቀምጥ' : 'Save'),
                  isActive: isSaved,
                  activeColor: const Color(0xFF8B5CF6),
                  isLight: isLight,
                  textColor: textColor,
                  onTap: () => _toggleSaveBookmark(active),
                ),
                const SizedBox(width: 8),

                // 4. Loop Toggle
                _buildYouTubeActionPill(
                  icon: Icons.repeat_rounded,
                  label: _isLooping
                      ? (isAm ? 'ድገም፡ በርቷል' : 'Loop: On')
                      : (isAm ? 'ድገም' : 'Loop'),
                  isActive: _isLooping,
                  activeColor: const Color(0xFFF59E0B),
                  isLight: isLight,
                  textColor: textColor,
                  onTap: () {
                    final next = !_isLooping;
                    _videoController?.setLooping(next);
                    setState(() => _isLooping = next);
                  },
                ),
                const SizedBox(width: 8),

                // 5. Fullscreen Button
                _buildYouTubeActionPill(
                  icon: Icons.fullscreen_rounded,
                  label: isAm ? 'ሙሉ ስክሪን' : 'Fullscreen',
                  isActive: false,
                  activeColor: const Color(0xFF0284C7),
                  isLight: isLight,
                  textColor: textColor,
                  onTap: _openFullscreen,
                ),
              ],
            ),
          ),

          // Live Download Progress Bar if active video is downloading
          if (isDownloading) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: borderColor,
                color: const Color(0xFF10B981),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChapterJumpChip(String label, double fraction) {
    return ActionChip(
      onPressed: () => _seekToPercent(fraction),
      backgroundColor: const Color(0xFF0284C7).withValues(alpha: 0.12),
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Color(0xFF0284C7),
        ),
      ),
    );
  }

  Widget _buildYouTubeActionPill({
    required IconData icon,
    required String label,
    required bool isActive,
    required Color activeColor,
    required bool isLight,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? activeColor.withValues(alpha: 0.15)
              : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive
                ? activeColor.withValues(alpha: 0.5)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: isActive ? activeColor : textColor,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isActive ? activeColor : textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// YouTube Playlist Item System (Compact horizontal row layout):
  /// 16:9 thumbnail on left, metadata in center, download & play action on right
  Widget _buildVideoPartCard({
    required VideoModel video,
    required bool isPlayingNow,
    required bool isAm,
    required bool isLight,
    required Color cardBg,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
  }) {
    final bool isUnlocked = _isVideoUnlocked(video);
    final bool isDownloaded =
        _downloadedIds.contains(video.id) || video.isOfflineDownloaded;
    final bool isDownloading = _downloadingIds.contains(video.id);
    final double progress = _downloadProgress[video.id] ?? 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isPlayingNow
            ? (isLight ? const Color(0xFFEFF6FF) : const Color(0xFF1E293B))
            : cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPlayingNow
              ? const Color(0xFF2563EB)
              : (isDownloaded
                  ? const Color(0xFF10B981).withValues(alpha: 0.4)
                  : borderColor),
          width: isPlayingNow ? 1.6 : 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.16),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _selectAndPlayVideo(video, autoPlay: true),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. YouTube Thumbnail with duration overlay
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 114,
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _buildPure16x9CoverImage(video, isLight),
                          if (isPlayingNow)
                            Container(
                              color: Colors.black.withValues(alpha: 0.5),
                              child: const Center(
                                child: Icon(
                                  Icons.graphic_eq_rounded,
                                  color: Color(0xFF38BDF8),
                                  size: 26,
                                ),
                              ),
                            ),
                          Positioned(
                            bottom: 4,
                            right: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.8),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                video.durationText ?? '15:00',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          if (isDownloading)
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 3,
                                color: const Color(0xFF10B981),
                                backgroundColor: Colors.black.withValues(alpha: 0.3),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // 2. Metadata (Part Number, Title, Status)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isPlayingNow
                                  ? const Color(0xFF2563EB)
                                  : const Color(0xFF0284C7).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              isPlayingNow
                                  ? (isAm ? '▶ በመጫወት ላይ' : '▶ Playing')
                                  : (isAm
                                      ? 'ክፍል ${video.partNumber}'
                                      : 'Part ${video.partNumber}'),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: isPlayingNow
                                    ? Colors.white
                                    : const Color(0xFF0284C7),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (isDownloaded)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                isAm ? 'ወርዷል' : 'Offline',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF10B981),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        video.title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                          height: 1.25,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),

                      // Continue / Unlock & Download Quick Row
                      Row(
                        children: [
                          InkWell(
                            onTap: () => _selectAndPlayVideo(video, autoPlay: true),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: !isUnlocked
                                      ? [const Color(0xFFD97706), const Color(0xFFB45309)]
                                      : [const Color(0xFF2563EB), const Color(0xFF1D4ED8)],
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    !isUnlocked
                                        ? Icons.lock_open_rounded
                                        : Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    !isUnlocked
                                        ? (isAm ? 'ይክፈቱ' : 'Unlock')
                                        : (isAm ? 'ይጫወቱ' : 'Play'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 28,
                              minHeight: 28,
                            ),
                            icon: isDownloading
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFF10B981),
                                    ),
                                  )
                                : Icon(
                                    isDownloaded
                                        ? Icons.download_done_rounded
                                        : Icons.download_rounded,
                                    size: 18,
                                    color: isDownloaded
                                        ? const Color(0xFF10B981)
                                        : subColor,
                                  ),
                            onPressed: () {
                              if (isDownloaded) {
                                _deleteOfflineVideo(video);
                              } else {
                                _downloadVideo(video);
                              }
                            },
                            tooltip: isDownloaded ? 'Delete' : 'Download',
                          ),
                        ],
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

  Widget _buildUnitPill(int unitNum, String label, bool isLight) {
    final bool isSelected = _selectedUnitFilter == unitNum;
    return GestureDetector(
      onTap: () {
        setState(() => _selectedUnitFilter = unitNum);
      },
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFFFF0000)
              : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: isSelected
                  ? Colors.white
                  : (isLight
                      ? const Color(0xFF334155)
                      : const Color(0xFFCBD5E1)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String filterKey, String label, bool isLight) {
    final bool isSelected = _selectedFilter == filterKey;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = filterKey;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF0284C7)
              : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected
                ? Colors.white
                : (isLight
                    ? const Color(0xFF475569)
                    : const Color(0xFFCBD5E1)),
          ),
        ),
      ),
    );
  }
}
