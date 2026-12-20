import 'dart:async';
import 'dart:io';
import 'package:chewie/chewie.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/video_model.dart';
import '../services/cache_services.dart';
import '../services/credential_auth_service.dart';
import '../services/download_service.dart';
import '../services/hugging_face_service.dart';

import 'package:http/http.dart' as http;
import '../services/offline_manager.dart';

import '../services/session_guard.dart';
import '../services/subscription_service.dart';
import '../services/video_service.dart';



import '../widgets/locked_unit_paywall_dialog.dart';
import '../widgets/youtube_embed_player.dart';
import 'feedback_report_screen.dart';
import '../widgets/video_download_sheet.dart';
import '../services/video_compression_service.dart';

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

  static Future<void> openVideo(
    BuildContext context, {
    required VideoModel video,
    List<VideoModel>? playlist,
    required bool isDarkMode,
    required String languageCode,
  }) async {
    if (!context.mounted) return;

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
  int _activeTab = 0;

  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  String? _activeYoutubeId;
  bool _isPlayerInitializing = false;
  String? _playerErrorMessage;
  bool _isLandscape = false;

  final Set<String> _bookmarkedIds = {};
  final Map<String, double> _downloadProgress = {};
  final Set<String> _downloadingIds = {};
  final Set<String> _downloadedIds = {};

  static const Color _brandPrimary = Color(0xFF0284C7);
  static const Color _brandAccent = Color(0xFF38BDF8);

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SubscriptionService.addListener(_onSubscriptionChanged);
    DownloadService.tasksNotifier.addListener(_onDownloadTaskUpdate);
    OfflineManager.addListener(_onOfflineChanged);

    if (widget.initialVideos != null && widget.initialVideos!.isNotEmpty) {
      _videos = List<VideoModel>.from(widget.initialVideos!);
    } else if (widget.initialVideo != null) {
      _videos = [widget.initialVideo!];
    }

    _isGradeUnlocked = SubscriptionService.isGradeUnlockedSync(
      widget.grade,
      subject: widget.subject,
    );

    if (_videos.isNotEmpty) {
      _isLoading = false;
      final unitMatches =
          _videos.where((v) => v.unitNumber == widget.unitNumber);
      final VideoModel initialTarget = widget.initialVideo ??
          (widget.unitNumber > 0 && unitMatches.isNotEmpty
              ? unitMatches.first
              : _videos.first);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _currentVideo == null) {
          _selectAndPlayVideo(initialTarget,
              autoPlay: widget.initialVideo != null);
        }
      });
    }

    unawaited(_verifySessionIfAuthenticated());
    _checkSubscription();
    _loadBookmarks();
    _loadVideos();
  }

  Future<bool> _verifySessionIfAuthenticated() async {
    if (await CredentialAuthService.isAuthenticated()) {
      if (!mounted) return false;
      return await SessionGuard.verifySessionBeforeAccess(context: context);
    }
    return true;
  }

  @override
  void dispose() {
    SubscriptionService.removeListener(_onSubscriptionChanged);
    DownloadService.tasksNotifier.removeListener(_onDownloadTaskUpdate);
    OfflineManager.removeListener(_onOfflineChanged);
    _disposeActivePlayer();
    _restoreDefaultOrientations();
    super.dispose();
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

  void _restoreDefaultOrientations() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  void _disposeActivePlayer() {
    _chewieController?.dispose();
    _chewieController = null;
    _videoController?.dispose();
    _videoController = null;
    _activeYoutubeId = null;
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

        if (_currentVideo != null &&
            offlineMap.containsKey(_currentVideo!.id)) {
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
    if (_videos.isEmpty && mounted) {
      setState(() => _isLoading = true);
    }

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

    try {
      List<VideoModel> fetched = [];
      if (widget.initialVideos != null && widget.initialVideos!.isNotEmpty) {
        fetched = List<VideoModel>.from(widget.initialVideos!);
      } else {
        fetched = await VideoService.fetchVideos(
          grade: widget.grade,
          subject: widget.subject,
        ).timeout(const Duration(seconds: 7));
      }

      if (mounted) {
        if (fetched.isNotEmpty) {
          setState(() {
            _videos = fetched;
            _isLoading = false;
          });
          VideoCacheService()
              .cacheSubjectVideos(widget.grade, widget.subject, fetched);
          _syncDownloadedIds();
          _initInitialVideo(fetched);
        } else if (_videos.isEmpty) {
          final offlineList = await OfflineManager.getOfflineVideos();
          final matching = offlineList
              .where((v) =>
                  v.grade == widget.grade &&
                  v.subject.toLowerCase() == widget.subject.toLowerCase())
              .toList();
          setState(() {
            _videos = matching;
            _isLoading = false;
          });
          if (matching.isNotEmpty) {
            _initInitialVideo(matching);
          }
        } else {
          setState(() => _isLoading = false);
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
        target =
            list.where((v) => v.unitNumber == widget.unitNumber).firstOrNull;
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
      customTitle:
          'Grade ${widget.grade} ${widget.subject} • Unit ${video.unitNumber}',
      customSubtitle: widget.languageCode == 'am'
          ? 'ይህ የቪዲዮ ትምህርት የተቆለፈ ነው። ለመክፈት ከታች ካሉት አማራጮች አንዱን ይምረጡ፡'
          : 'This video lesson is locked. Renew or subscribe to unlock and continue:',
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      onUnlocked: () {
        _checkSubscription();
        if (mounted) setState(() {});
      },
    );
  }

  bool _isYoutubeUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('youtube.com') || lower.contains('youtu.be');
  }

  Future<void> _openExternalVideoUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      try {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (_) {}
    }
  }

  ChewieController _buildChewieController(
    VideoPlayerController controller,
    bool autoPlay,
  ) {
    return ChewieController(
      videoPlayerController: controller,
      autoPlay: autoPlay,
      looping: false,
      allowFullScreen: true,
      allowMuting: true,
      allowPlaybackSpeedChanging: true,
      playbackSpeeds: const [0.75, 1.0, 1.25, 1.5, 2.0],
      showControlsOnInitialize: true,
      materialProgressColors: ChewieProgressColors(
        playedColor: _brandPrimary,
        handleColor: _brandAccent,
        backgroundColor: Colors.white24,
        bufferedColor: Colors.white38,
      ),
      placeholder: Container(color: Colors.black),
      errorBuilder: (context, errorMessage) {
        final bool isAm = widget.languageCode == 'am';
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              isAm
                  ? 'ቪዲዮውን ማጫወት አልተቻለም። እባክዎ ግንኙነትዎን ያረጋግጡ።'
                  : 'Unable to play video. Please check your connection.',
              style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              textAlign: TextAlign.center,
            ),
          ),
        );
      },
    );
  }

  Future<void> _selectAndPlayVideo(VideoModel video,
      {bool autoPlay = true}) async {
    if (!_isVideoUnlocked(video)) {
      _openLockedUnitPaywall(video);
      return;
    }

    final sessionOk = await _verifySessionIfAuthenticated();
    if (!sessionOk || !mounted) return;

    _disposeActivePlayer();
    setState(() {
      _currentVideo = video;
      _isPlayerInitializing = true;
      _playerErrorMessage = null;
    });

    VideoPlayerController? pendingController;
    try {
      if (!kIsWeb &&
          video.localFilePath != null &&
          video.localFilePath!.isNotEmpty) {
        final file = File(video.localFilePath!);
        if (await file.exists()) {
          pendingController = VideoPlayerController.file(file);
          await pendingController
              .initialize()
              .timeout(const Duration(seconds: 12));
          if (!mounted) {
            await pendingController.dispose();
            return;
          }
          final chewie = _buildChewieController(pendingController, autoPlay);
          setState(() {
            _videoController = pendingController;
            _chewieController = chewie;
            _isPlayerInitializing = false;
            _playerErrorMessage = null;
          });
          return;
        }
      }

      final String streamUrl = video.streamUrl.trim();
      final String ytId = video.youtubeId.isNotEmpty
          ? video.youtubeId
          : VideoModel.extractYoutubeIdFromUrl(streamUrl);
      if (ytId.isNotEmpty) {
        if (mounted) {
          setState(() {
            _activeYoutubeId = ytId;
            _isPlayerInitializing = false;
            _playerErrorMessage = null;
          });
        }
        return;
      }

      if (streamUrl.isNotEmpty &&
          streamUrl.startsWith('http') &&
          !_isYoutubeUrl(streamUrl)) {
        final bool hasNet = await OfflineManager.isNetworkAvailable();
        if (!hasNet) {
          if (mounted) {
            setState(() {
              _isPlayerInitializing = false;
              _playerErrorMessage = widget.languageCode == 'am'
                  ? 'የኢንተርኔት ግንኙነት የለም። እባክዎ ዳታ ወይም Wi-Fi ያብሩ።'
                  : 'No internet connection. Turn on Mobile Data or Wi-Fi to stream.';
            });
          }
          return;
        }

        pendingController = VideoPlayerController.networkUrl(
          Uri.parse(streamUrl),
          httpHeaders: HuggingFaceService.headersForUrl(streamUrl),
        );
        await pendingController
            .initialize()
            .timeout(const Duration(seconds: 15));
        if (!mounted) {
          await pendingController.dispose();
          return;
        }
        final chewie = _buildChewieController(pendingController, autoPlay);
        setState(() {
          _videoController = pendingController;
          _chewieController = chewie;
          _isPlayerInitializing = false;
          _playerErrorMessage = null;
        });
        return;
      }

      if (mounted) {
        setState(() {
          _isPlayerInitializing = false;
          if (streamUrl.isEmpty) {
            _playerErrorMessage = widget.languageCode == 'am'
                ? 'ይህ ቪዲዮ በቅርቡ ይለቀቃል (Coming Soon)።'
                : 'This video lesson will be available soon.';
          }
        });
      }
    } catch (e) {
      debugPrint('[VideoLessonScreen] Video init error/timeout: $e');
      try {
        await pendingController?.dispose();
      } catch (_) {}
      final hasNet = await OfflineManager.isNetworkAvailable();
      if (mounted) {
        setState(() {
          _isPlayerInitializing = false;
          _playerErrorMessage = !hasNet
              ? (widget.languageCode == 'am'
                  ? 'የኢንተርኔት ግንኙነት የለም። እባክዎ ዳታ ወይም Wi-Fi ያብሩ።'
                  : 'No internet connection. Please turn on data or Wi-Fi.')
              : (widget.languageCode == 'am'
                  ? 'ቪዲዮውን መጫን አልተቻለም። እባክዎ እንደገና ይሞክሩ።'
                  : 'Video took too long to load. Check your connection and tap Retry.');
        });
      }
    }
  }
  
  
  final Map<String, int> _fetchedVideoBytes = {};

  String _formatSizeMb(int bytes) {
    if (bytes <= 0) return '';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
  
  Future<int?> _probeVideoBytes(VideoModel video) async {
    if (video.fileSize != null && video.fileSize! > 0) {
      _fetchedVideoBytes[video.id] = video.fileSize!;
      return video.fileSize!;
    }
    if (_fetchedVideoBytes.containsKey(video.id)) {
      return _fetchedVideoBytes[video.id];
    }
    final url = video.streamUrl.trim();
    if (!url.startsWith('http') || _isYoutubeUrl(url)) return null;

    final client = HuggingFaceService.createClient(
      connectionTimeout: const Duration(seconds: 8),
    );
    try {
      final req = http.Request('HEAD', Uri.parse(url));
      HuggingFaceService.applyHeaders(req);
      final res = await client.send(req).timeout(const Duration(seconds: 8));
      final lenStr = res.headers['content-length'];
      final bytes = int.tryParse(lenStr ?? '');
      if (bytes != null && bytes > 0) {
        if (mounted) {
          setState(() => _fetchedVideoBytes[video.id] = bytes);
        }
        return bytes;
      }
    } catch (_) {} finally {
      client.close();
    }
    return null;
  }

  Future<void> _startDownload(VideoModel video) async {
    if (!_isVideoUnlocked(video)) {
      _openLockedUnitPaywall(video);
      return;
    }

    final sessionOk = await _verifySessionIfAuthenticated();
    if (!sessionOk || !mounted) return;

    if (video.isDownloadBlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.languageCode == 'am'
                ? 'ይህ video download እንዳይሆን ተደርጓል'
                : 'This video is disabled from downloading',
          ),
          backgroundColor: const Color(0xFFF59E0B),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final int? bytes = await _probeVideoBytes(video);
    if (!mounted) return;
    final String sizeLabel =
        bytes != null && bytes > 0 ? _formatSizeMb(bytes) : 'Auto MB';
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;
    final unitVideos = _videos
        .where((v) =>
            v.unitNumber == video.unitNumber &&
            _isVideoUnlocked(v) &&
            !v.isDownloadBlocked)
        .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAm ? 'የማውረጃ አይነት ይምረጡ (Download Options)' : 'Choose Download Option',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: isLight ? const Color(0xFF0F172A) : Colors.white,
                ),
              ),
              const SizedBox(height: 12),

              // Option 1: Single Lesson HD (Exact MB)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.hd_rounded, color: Color(0xFF0284C7)),
                title: Text(
                  isAm ? '1. ይህን ቪዲዮ ብቻ አውርድ (Original HD)' : '1. Download This Lesson (Original HD)',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
                subtitle: Text(
                  isAm ? 'መጠን: $sizeLabel • ከፍተኛ ፍጥነት' : 'Size: $sizeLabel • Direct fast download',
                ),
                trailing: const Icon(Icons.download_rounded, color: Color(0xFF0284C7)),
                onTap: () {
                  Navigator.pop(ctx);
                  _executeVideoDownload(video);
                },
              ),

              // Option 2: Full Unit All Parts
              if (unitVideos.length > 1)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: const Icon(Icons.playlist_add_check_rounded,
                      color: Color(0xFF10B981)),
                  title: Text(
                    isAm
                        ? '2. የምዕራፍ ${video.unitNumber} ቪዲዮዎችን በሙሉ (${unitVideos.length})'
                        : '2. Full Unit ${video.unitNumber} Pack (${unitVideos.length} videos)',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                  subtitle: Text(
                    bytes != null && bytes > 0
                        ? '~${_formatSizeMb(bytes * unitVideos.length)} (est.)'
                        : (isAm ? 'ሁሉንም ክፍሎች በአንዴ ያወርዳል' : 'Downloads all unlocked parts'),
                  ),
                  trailing: const Icon(Icons.download_for_offline_rounded,
                      color: Color(0xFF10B981)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    for (final uv in unitVideos) {
                      if (!mounted) break;
                      await _executeVideoDownload(uv);
                    }
                  },
                ),

              // Option 3: Bookmark Only (0 MB Data Saver)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.bookmark_add_rounded,
                    color: Color(0xFFF59E0B)),
                title: Text(
                  isAm ? '3. ማስታወሻ/Bookmark ብቻ አስቀምጥ (0 MB)' : '3. Save Bookmark Only (0 MB Data Saver)',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
                subtitle: Text(
                  isAm ? 'ዳታ ሳይጠቀም ትምህርቱን ለበኋላ ያስቀምጣል' : 'Saves lesson shortcut without downloading video',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  if (!_bookmarkedIds.contains(video.id)) {
                    _toggleBookmark(video);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _executeVideoDownload(VideoModel video) async {
    final DownloadQuality? pickedQuality = await VideoDownloadSheet.pick(
      context,
      video: video,
      isDarkMode: widget.isDarkMode,
      isAmharic: widget.languageCode == 'am',
    );
    if (pickedQuality == null || !mounted) return;
    try {
      setState(() => _downloadingIds.add(video.id));
      await DownloadService.downloadVideo(video: video, quality: pickedQuality);
      if (mounted) {
        setState(() {
          _downloadingIds.remove(video.id);
          _downloadedIds.add(video.id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.languageCode == 'am'
                  ? '${video.title} በተሳካ ሁኔታ ወርዷል!'
                  : '${video.title} downloaded successfully!',
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _downloadingIds.remove(video.id));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.languageCode == 'am'
                  ? 'ቪዲዮውን ማውረድ አልተቻለም። እባክዎ ኢንተርኔት ያረጋግጡ።'
                  : 'Could not download video. Please check your connection.',
            ),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _shareLesson(VideoModel video) {
    SharePlus.instance.share(
    
      ShareParams(
        text: '${video.title}\nGrade ${widget.grade} ${widget.subject}',
      ),
    );
  }

  int _currentPlaylistIndex() {
    if (_currentVideo == null || _videos.isEmpty) return -1;
    return _videos.indexWhere((v) => v.id == _currentVideo!.id);
  }

  void _playAdjacent(int offset) {
    final idx = _currentPlaylistIndex();
    if (idx < 0) return;
    final nextIdx = idx + offset;
    if (nextIdx >= 0 && nextIdx < _videos.length) {
      _selectAndPlayVideo(_videos[nextIdx], autoPlay: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

    final Color bgColor =
        isLight ? const Color(0xFFF8FAFC) : const Color(0xFF090D16);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF111827);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF1F2937);

    final active = _currentVideo;
    final bool isEffectiveLandscape = _isLandscape ||
        MediaQuery.of(context).orientation == Orientation.landscape;

    if (isEffectiveLandscape && _videos.isNotEmpty && !_isLoading) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildPlayerStage(isAm, isFullscreen: true),
              Positioned(
                top: 12,
                left: 12,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.65),
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    tooltip: isAm ? 'ወደ መደበኛ እይታ ተመለስ' : 'Exit Landscape',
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
        scrolledUnderElevation: 0,
        backgroundColor: cardBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: textColor, size: 20),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: isAm ? 'ተመለስ' : 'Back',
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Grade ${widget.grade} • ${widget.subject}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15.5,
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
          IconButton(
            icon: const Icon(Icons.screen_rotation_rounded,
                color: _brandPrimary, size: 21),
            tooltip: isAm ? 'ወደ ጎን አሳይ' : 'Landscape',
            onPressed: _toggleLandscape,
          ),
          if (active != null && _isVideoUnlocked(active))
            IconButton(
              icon: Icon(
                _bookmarkedIds.contains(active.id)
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                color: _bookmarkedIds.contains(active.id)
                    ? _brandPrimary
                    : textColor,
                size: 21,
              ),
              tooltip: isAm ? 'አስቀምጥ' : 'Bookmark',
              onPressed: () => _toggleBookmark(active),
            ),
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textColor, size: 21),
            tooltip: isAm ? 'አድስ' : 'Refresh',
            onPressed: _loadVideos,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: borderColor),
        ),
      ),
      body: _isLoading && _videos.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 34,
                    height: 34,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.8,
                      color: _brandPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isAm
                        ? 'የትምህርት ቪዲዮዎችን በመጫን ላይ...'
                        : 'Loading video lessons...',
                    style: TextStyle(
                      color: subColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          : (_videos.isEmpty
              ? _buildOfflineNoVideosBox(
                  isAm, textColor, subColor, cardBg, borderColor)
              : Column(
                  children: [
                    _buildPlayerStage(isAm),
                    Expanded(
                      child: ListView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.zero,
                        children: [
                          if (active != null)
                            _buildLessonHeaderCard(
                              active,
                              isAm,
                              isLight,
                              textColor,
                              subColor,
                              cardBg,
                              borderColor,
                            ),
                          _buildSegmentedTabBar(
                            isAm,
                            isLight,
                            cardBg,
                            borderColor,
                          ),
                          if (_activeTab == 0)
                            _buildCourseContentTab(
                              isAm,
                              isLight,
                              textColor,
                              subColor,
                              cardBg,
                              borderColor,
                            )
                          else if (_activeTab == 1)
                            _buildOverviewTab(
                              active,
                              isAm,
                              isLight,
                              textColor,
                              subColor,
                              cardBg,
                              borderColor,
                            )
                          else
                            _buildAskTutorTab(
                              isAm,
                              textColor,
                              subColor,
                              cardBg,
                              borderColor,
                            ),
                          const SizedBox(height: 36),
                        ],
                      ),
                    ),
                  ],
                )),
    );
  }
  Widget _buildPlayerStage(bool isAm, {bool isFullscreen = false}) {
    final chewie = _chewieController;
    final ctrl = _videoController;
    final bool isVideoReady =
        chewie != null && ctrl != null && ctrl.value.isInitialized;

    final Widget surface = Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_activeYoutubeId != null && _activeYoutubeId!.isNotEmpty)
            YoutubeEmbedPlayer(
              key: ValueKey('yt_lesson_$_activeYoutubeId'),
              videoId: _activeYoutubeId!,
              title: _currentVideo?.title ?? '',
              autoPlay: true,
              languageCode: widget.languageCode,
              isFullscreen: isFullscreen,
              onToggleFullscreen: _toggleLandscape,
            )
          else if (isVideoReady)
            Center(child: Chewie(controller: chewie))
          else if (_isPlayerInitializing)
            Container(
              color: const Color(0xFF0B1120),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                        color: _brandAccent,
                        strokeWidth: 2.8,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isAm ? 'ቪዲዮውን በመክፈት ላይ...' : 'Preparing video lesson...',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (_playerErrorMessage != null && _currentVideo != null)
            _buildPlayerErrorOverlay(_currentVideo!, isAm)
          else
            _buildCoverOrPlaceholder(isAm),
        ],
      ),
    );

    if (isFullscreen) {
      return SizedBox.expand(child: surface);
    }

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: surface,
    );
  }

  Widget _buildPlayerErrorOverlay(VideoModel video, bool isAm) {
    final String extUrl = video.streamUrl.isNotEmpty
        ? video.streamUrl
        : (video.youtubeId.isNotEmpty
            ? 'https://www.youtube.com/watch?v=${video.youtubeId}'
            : '');
    final bool showExternal =
        extUrl.isNotEmpty && !HuggingFaceService.isHuggingFaceUrl(extUrl);

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0B1120), Color(0xFF1E293B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.play_circle_outline_rounded,
                  color: _brandAccent, size: 36),
              const SizedBox(height: 8),
              Text(
                _playerErrorMessage ??
                    (isAm
                        ? 'ቪዲዮውን ማጫወት አልተቻለም'
                        : 'Unable to stream video directly'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _selectAndPlayVideo(video, autoPlay: true),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(isAm ? 'እንደገና ሞክር' : 'Retry'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brandPrimary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  if (showExternal)
                    OutlinedButton.icon(
                      onPressed: () => _openExternalVideoUrl(extUrl),
                      icon: const Icon(Icons.open_in_new_rounded,
                          size: 15, color: _brandAccent),
                      label: Text(
                        isAm ? 'በውጭ አጫውት' : 'Open Externally',
                        style: const TextStyle(color: _brandAccent),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _brandAccent),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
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

  Widget _buildCoverOrPlaceholder(bool isAm) {
    final v = _currentVideo;
    if (v != null &&
        v.effectiveCoverUrl.isNotEmpty &&
        v.effectiveCoverUrl.startsWith('http')) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            v.effectiveCoverUrl,
            headers: HuggingFaceService.headersForUrl(v.effectiveCoverUrl),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildPlaceholderFallback(isAm),
          ),
          Container(color: Colors.black.withValues(alpha: 0.35)),
          Center(
            child: InkWell(
              onTap: () => _selectAndPlayVideo(v),
              borderRadius: BorderRadius.circular(40),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _brandPrimary.withValues(alpha: 0.92),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: _brandPrimary.withValues(alpha: 0.45),
                      blurRadius: 18,
                    ),
                  ],
                ),
                child: const Icon(Icons.play_arrow_rounded,
                    color: Colors.white, size: 38),
              ),
            ),
          ),
        ],
      );
    }
    return _buildPlaceholderFallback(isAm);
  }

  Widget _buildPlaceholderFallback(bool isAm) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0B1120), Color(0xFF1E293B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: _currentVideo != null
                ? () => _selectAndPlayVideo(_currentVideo!)
                : null,
            borderRadius: BorderRadius.circular(40),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: _brandPrimary.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.play_arrow_rounded,
                  color: _brandAccent, size: 38),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _currentVideo?.title ??
                (isAm ? 'ትምህርቱን ለመክፈት ይጫኑ' : 'Tap to start lesson'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildLessonHeaderCard(
    VideoModel video,
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    final bool isDownloaded =
        _downloadedIds.contains(video.id) || video.isOfflineDownloaded;
    final bool isDownloading = _downloadingIds.contains(video.id);
    final double prog = _downloadProgress[video.id] ?? 0.0;
    final bool isSaved = _bookmarkedIds.contains(video.id);
    final int currentIdx = _currentPlaylistIndex();
    final bool hasPrev = currentIdx > 0;
    final bool hasNext = currentIdx >= 0 && currentIdx < _videos.length - 1;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(bottom: BorderSide(color: borderColor, width: 1.0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildInfoChip(
                label: 'Grade ${widget.grade}',
                color: _brandPrimary,
              ),
              _buildInfoChip(
                label: widget.subject,
                color: const Color(0xFF10B981),
              ),
              _buildInfoChip(
                label: video.partNumber > 0
                    ? 'Unit ${video.unitNumber} • Part ${video.partNumber}'
                    : 'Unit ${video.unitNumber}',
                color: const Color(0xFF6366F1),
              ),
              if (video.durationText != null && video.durationText!.isNotEmpty)
                _buildInfoChip(
                  label: video.durationText!,
                  color: subColor,
                  neutral: true,
                  isLight: isLight,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            video.title.isNotEmpty
                ? video.title
                : 'Unit ${video.unitNumber} Video Lesson',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: textColor,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isDownloading ? null : () => _startDownload(video),
                  icon: isDownloading
                      ? SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            value: prog > 0 ? prog : null,
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isDownloaded
                              ? Icons.check_circle_rounded
                              : Icons.download_rounded,
                          size: 17,
                        ),
                  label: Text(
                    isDownloaded
                        ? (isAm ? 'Offline ወርዷል' : 'Downloaded Offline')
                        : (isDownloading
                            ? '${(prog * 100).toInt()}%'
                            : (isAm ? 'አውርድ (Offline)' : 'Save Offline')),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDownloaded
                        ? const Color(0xFF10B981)
                        : _brandPrimary,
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
              _buildSquareActionBtn(
                icon: isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                color: isSaved ? _brandPrimary : subColor,
                isLight: isLight,
                borderColor: borderColor,
                onTap: () => _toggleBookmark(video),
              ),
              const SizedBox(width: 8),
              _buildSquareActionBtn(
                icon: Icons.share_rounded,
                color: subColor,
                isLight: isLight,
                borderColor: borderColor,
                onTap: () => _shareLesson(video),
              ),
            ],
          ),
          if (_videos.length > 1) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: hasPrev ? () => _playAdjacent(-1) : null,
                    icon: const Icon(Icons.skip_previous_rounded, size: 18),
                    label: Text(
                      isAm ? 'ቀዳሚ' : 'Previous',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textColor,
                      side: BorderSide(color: borderColor),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: hasNext ? () => _playAdjacent(1) : null,
                    icon: const Icon(Icons.skip_next_rounded, size: 18),
                    label: Text(
                      isAm ? 'ቀጣይ ክፍል' : 'Next Lesson',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _brandPrimary,
                      side: BorderSide(
                        color: hasNext
                            ? _brandPrimary.withValues(alpha: 0.5)
                            : borderColor,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoChip({
    required String label,
    required Color color,
    bool neutral = false,
    bool isLight = true,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: neutral
            ? (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B))
            : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  Widget _buildSquareActionBtn({
    required IconData icon,
    required Color color,
    required bool isLight,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }

  Widget _buildSegmentedTabBar(
    bool isAm,
    bool isLight,
    Color cardBg,
    Color borderColor,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _buildSegmentTabItem(
            index: 0,
            title: isAm ? 'ትምህርቶች' : 'Lessons',
            icon: Icons.play_lesson_rounded,
            isLight: isLight,
          ),
          _buildSegmentTabItem(
            index: 1,
            title: isAm ? 'ማብራሪያ' : 'Overview',
            icon: Icons.article_rounded,
            isLight: isLight,
          ),
          _buildSegmentTabItem(
            index: 2,
            title: isAm ? 'ድጋፍ' : 'Ask Tutor',
            icon: Icons.support_agent_rounded,
            isLight: isLight,
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentTabItem({
    required int index,
    required String title,
    required IconData icon,
    required bool isLight,
  }) {
    final bool isSelected = _activeTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = index),
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: isSelected
                ? (isLight ? Colors.white : const Color(0xFF0F172A))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected
                    ? _brandPrimary
                    : (isLight
                        ? const Color(0xFF64748B)
                        : const Color(0xFF94A3B8)),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected
                        ? (isLight ? const Color(0xFF0F172A) : Colors.white)
                        : (isLight
                            ? const Color(0xFF64748B)
                            : const Color(0xFF94A3B8)),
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

  Widget _buildCourseContentTab(
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    final Map<int, List<VideoModel>> grouped = {};
    for (final v in _videos) {
      grouped.putIfAbsent(v.unitNumber, () => []).add(v);
    }
    grouped.forEach(
        (_, list) => list.sort((a, b) => a.partNumber.compareTo(b.partNumber)));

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
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isUnlocked
                    ? borderColor
                    : const Color(0xFFF59E0B).withValues(alpha: 0.4),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  color: isUnlocked
                      ? (isLight
                          ? const Color(0xFFF8FAFC)
                          : const Color(0xFF1E293B))
                      : const Color(0xFFF59E0B).withValues(alpha: 0.1),
                  child: Row(
                    children: [
                      Icon(
                        isUnlocked
                            ? Icons.folder_open_rounded
                            : Icons.lock_rounded,
                        size: 17,
                        color: isUnlocked
                            ? _brandPrimary
                            : const Color(0xFFF59E0B),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isAm ? 'ምዕራፍ $uNum ትምህርቶች' : 'Unit $uNum Lessons',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isUnlocked
                              ? const Color(0xFF10B981).withValues(alpha: 0.14)
                              : const Color(0xFFF59E0B).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isUnlocked
                              ? (isUnitFree
                                  ? (isAm ? 'ነጻ (Free)' : 'Free Preview')
                                  : (isAm ? 'ተከፍቷል' : 'Unlocked'))
                              : (isAm ? 'የተቆለፈ' : 'Locked'),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: isUnlocked
                                ? const Color(0xFF10B981)
                                : const Color(0xFFD97706),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: unitVideos.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: borderColor),
                  itemBuilder: (context, idx) {
                    final video = unitVideos[idx];
                    final bool isPlaying = _currentVideo?.id == video.id;
                    final bool isDownloaded = _downloadedIds.contains(video.id);

                    return InkWell(
                      onTap: () {
                        if (isUnlocked) {
                          _selectAndPlayVideo(video, autoPlay: true);
                        } else {
                          _openLockedUnitPaywall(video);
                        }
                      },
                      child: Container(
                        color: isPlaying
                            ? _brandPrimary.withValues(alpha: 0.06)
                            : Colors.transparent,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: isPlaying
                                    ? _brandPrimary
                                    : (isUnlocked
                                        ? _brandPrimary.withValues(alpha: 0.12)
                                        : Colors.grey.withValues(alpha: 0.15)),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                isPlaying
                                    ? Icons.equalizer_rounded
                                    : (isUnlocked
                                        ? Icons.play_arrow_rounded
                                        : Icons.lock_outline_rounded),
                                color: isPlaying
                                    ? Colors.white
                                    : (isUnlocked
                                        ? _brandPrimary
                                        : Colors.grey),
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    video.title.isNotEmpty
                                        ? video.title
                                        : 'Part ${video.partNumber}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: isPlaying
                                          ? FontWeight.w800
                                          : FontWeight.w700,
                                      color:
                                          isPlaying ? _brandPrimary : textColor,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Text(
                                        video.durationText ??
                                            (isAm ? 'የቪዲዮ ክፍል' : 'Video Lesson'),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: subColor,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      if (isDownloaded) ...[
                                        const SizedBox(width: 8),
                                        const Icon(Icons.offline_pin_rounded,
                                            size: 13, color: Color(0xFF10B981)),
                                        const SizedBox(width: 3),
                                        const Text(
                                          'Offline',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: Color(0xFF10B981),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (isUnlocked && isPlaying)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: _brandPrimary.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isAm ? 'እየተጫወተ' : 'Playing',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: _brandPrimary,
                                  ),
                                ),
                              )
                            else if (!isUnlocked)
                              const Icon(Icons.lock_rounded,
                                  size: 17, color: Color(0xFFF59E0B))
                            else
                              Icon(Icons.play_circle_outline_rounded,
                                  size: 20, color: subColor),
                          ],
                        ),
                      ),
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

  Widget _buildOverviewTab(
    VideoModel? active,
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    final String desc = (active?.description != null &&
            active!.description!.trim().isNotEmpty)
        ? active.description!.trim()
        : (isAm
            ? 'በዚህ የትምህርት ቪዲዮ ውስጥ የምዕራፉ ዋና ዋና ጽንሰ-ሀሳቦች፣ ቀመሮች እና የተመረጡ የፈተና ምሳሌዎች በግልጽ ተብራርተዋል።'
            : 'This lesson covers core syllabus concepts, key formulas, and step-by-step solved examples tailored for exam preparation.');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.menu_book_rounded,
                    color: _brandPrimary, size: 20),
                const SizedBox(width: 8),
                Text(
                  isAm ? 'የትምህርቱ ማብራሪያ' : 'Lesson Overview',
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
              desc,
              style: TextStyle(
                fontSize: 13,
                color: subColor,
                height: 1.55,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAskTutorTab(
    bool isAm,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.support_agent_rounded,
                    color: _brandPrimary, size: 22),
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
                  ? 'በቪዲዮው ላይ ያልገባዎትን ማንኛውንም ጥያቄ ወይም አስተያየት በቀጥታ በመተግበሪያው ውስጥ መላክ ይችላሉ።'
                  : 'Send any lesson questions or topic requests directly through our in-app student support form.',
              style: TextStyle(fontSize: 12.8, color: subColor, height: 1.5),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FeedbackReportScreen(
                        isDarkMode: widget.isDarkMode,
                        languageCode: widget.languageCode,
                        initialTabIndex: 1,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.send_rounded, size: 16),
                label: Text(
                  isAm ? 'ጥያቄ / ሪፖርት ላክ' : 'Ask Tutor / Send Question',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brandPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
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
    );
  }

  Widget _buildOfflineNoVideosBox(
    bool isAm,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
        margin: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor),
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
                height: 1.45,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loadVideos,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: Text(isAm ? 'እንደገና ሞክር' : 'Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _brandPrimary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}