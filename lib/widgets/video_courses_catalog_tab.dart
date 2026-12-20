import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/video_model.dart';
import '../services/cache_services.dart';
import '../services/hugging_face_service.dart';
import '../services/offline_manager.dart';
import '../services/video_service.dart';
import '../screens/app_tutorials_screen.dart';
import '../screens/how_to_start_screen.dart';
import '../screens/unit_video_playlist_screen.dart';
import '../services/download_service.dart';
import '../services/video_compression_service.dart';
import '../services/video_engagement_service.dart';
import 'video_download_sheet.dart';

class VideoCoursesCatalogTab extends StatefulWidget {
  final bool isLight;
  final String languageCode;
  final void Function(int grade, String subject, String title) onOpenCourse;

  const VideoCoursesCatalogTab({
    super.key,
    required this.isLight,
    required this.languageCode,
    required this.onOpenCourse,
  });

  @override
  State<VideoCoursesCatalogTab> createState() => _VideoCoursesCatalogTabState();
}

class _VideoCoursesCatalogTabState extends State<VideoCoursesCatalogTab> {
  bool _isLoading = true;
  int _selectedGrade = 0;
  List<VideoModel> _tutorialVideos = [];
  Map<int, List<VideoModel>> _gradeVideos = {9: [], 10: [], 11: [], 12: []};
  Set<String> _downloadedIds = {};
  final Map<String, double> _dlProgress = {};
  final Set<String> _compressing = {};

  @override
  void initState() {
    super.initState();
    _fetchDatabaseData();
    _refreshDownloaded();
    VideoEngagementService.ensureLoaded();
    VideoEngagementService.changes.addListener(_onEngagementChanged);
    OfflineManager.addListener(_onOfflineDataChanged);
  }

  @override
  void dispose() {
    VideoEngagementService.changes.removeListener(_onEngagementChanged);
    OfflineManager.removeListener(_onOfflineDataChanged);
    super.dispose();
  }

  void _onEngagementChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshDownloaded() async {
    try {
      final list = await OfflineManager.getOfflineVideos();
      if (mounted) {
        setState(() => _downloadedIds = list.map((v) => v.id).toSet());
      }
    } catch (_) {}
  }

  Future<void> _handleDownload(VideoModel video) async {
    final bool am = widget.languageCode == 'am';
    final messenger = ScaffoldMessenger.of(context);

    if (_downloadedIds.contains(video.id)) {
      messenger.showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(am
            ? 'ቪዲዮው አስቀድሞ ወርዷል (ከመስመር ውጭ ማዕከል ውስጥ ያገኙታል)'
            : 'Already downloaded. Find it in the Offline Hub.'),
      ));
      return;
    }
    if (_dlProgress.containsKey(video.id)) return;

    if (video.isDownloadBlocked) {
      messenger.showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFFF59E0B),
        content: Text(am
            ? 'ይህ video download እንዳይሆን ተደርጓል'
            : 'This video is disabled from downloading'),
      ));
      return;
    }
    if (!await OfflineManager.isNetworkAvailable()) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFFEF4444),
        content: Text(am
            ? 'ለማውረድ እባክዎ ዳታ ወይም Wi-Fi ያብሩ።'
            : 'Please turn on Mobile Data or Wi-Fi to download.'),
      ));
      return;
    }

    if (!mounted) return;
    final DownloadQuality? quality = await VideoDownloadSheet.pick(
      context,
      video: video,
      isDarkMode: !widget.isLight,
      isAmharic: am,
    );
    if (quality == null || !mounted) return;

    setState(() => _dlProgress[video.id] = 0.03);
    try {
      await DownloadService.downloadVideo(
        video: video,
        quality: quality,
        onProgress: (p, _, __) {
          if (mounted) setState(() => _dlProgress[video.id] = p);
        },
        onCompressProgress: (_) {
          if (mounted && !_compressing.contains(video.id)) {
            setState(() => _compressing.add(video.id));
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _dlProgress.remove(video.id);
        _compressing.remove(video.id);
        _downloadedIds.add(video.id);
      });
      messenger.showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF10B981),
        content: Text(am ? 'ቪዲዮው ወርዷል!' : 'Video downloaded!'),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _dlProgress.remove(video.id);
        _compressing.remove(video.id);
      });
      messenger.showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFFEF4444),
        content: Text(am ? 'ማውረድ አልተቻለም' : 'Download failed'),
      ));
    }
  }

  void _onOfflineDataChanged() {
    if (mounted) {
      _fetchDatabaseData();
      _refreshDownloaded();
    }
  }

  Future<void> _fetchDatabaseData() async {
    try {
      final cachedTutorials =
          await VideoCacheService().getCachedTutorialVideos();
      final cachedG9 = await VideoCacheService().getCachedGradeVideos(9);
      final cachedG10 = await VideoCacheService().getCachedGradeVideos(10);
      final cachedG11 = await VideoCacheService().getCachedGradeVideos(11);
      final cachedG12 = await VideoCacheService().getCachedGradeVideos(12);

      if ((cachedTutorials.isNotEmpty ||
              cachedG9.isNotEmpty ||
              cachedG10.isNotEmpty ||
              cachedG11.isNotEmpty ||
              cachedG12.isNotEmpty) &&
          mounted) {
        setState(() {
          if (cachedTutorials.isNotEmpty) _tutorialVideos = cachedTutorials;
          _gradeVideos = {
            9: cachedG9,
            10: cachedG10,
            11: cachedG11,
            12: cachedG12,
          };
          _isLoading = false;
        });
      }
    } catch (_) {}

    try {
      final results = await Future.wait([
        VideoService.fetchTutorialVideosList(),
        VideoService.fetchVideos(grade: 9),
        VideoService.fetchVideos(grade: 10),
        VideoService.fetchVideos(grade: 11),
        VideoService.fetchVideos(grade: 12),
      ]).timeout(const Duration(seconds: 7));

      final tutorials = results[0];

      if (mounted) {
        setState(() {
          _tutorialVideos = tutorials;
          _gradeVideos = {
            9: results[1],
            10: results[2],
            11: results[3],
            12: results[4],
          };
          _isLoading = false;
        });

        VideoCacheService().cacheTutorialVideos(tutorials);
        VideoCacheService().cacheGradeVideos(9, results[1]);
        VideoCacheService().cacheGradeVideos(10, results[2]);
        VideoCacheService().cacheGradeVideos(11, results[3]);
        VideoCacheService().cacheGradeVideos(12, results[4]);
      }
    } catch (e) {
      debugPrint('[VideoCoursesCatalogTab] fetch error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Color _subjectColor(String subject) {
    final sub = subject.toLowerCase();
    if (sub.contains('math')) return const Color(0xFF2563EB);
    if (sub.contains('phys')) return const Color(0xFF7C3AED);
    if (sub.contains('chem')) return const Color(0xFFEA580C);
    if (sub.contains('bio')) return const Color(0xFF16A34A);
    if (sub.contains('eng')) return const Color(0xFFDC2626);
    if (sub.contains('civ')) return const Color(0xFF0D9488);
    if (sub.contains('geo')) return const Color(0xFF059669);
    if (sub.contains('hist')) return const Color(0xFFD97706);
    if (sub.contains('econ')) return const Color(0xFF0F766E);
    if (sub.contains('ict') || sub.contains('tech')) {
      return const Color(0xFF4F46E5);
    }
    if (sub.contains('agr')) return const Color(0xFF15803D);
    return const Color(0xFF0284C7);
  }

  void _openUnitPlaylist(int grade, String subject) {
    final Color subjectColor = _subjectColor(subject);
    final sub = subject.trim().toLowerCase();

    final List<VideoModel> preloaded = (_gradeVideos[grade] ?? [])
        .where((v) => v.subject.trim().toLowerCase() == sub)
        .toList();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UnitVideoPlaylistScreen(
          grade: grade,
          subject: subject,
          subjectColor: subjectColor,
          unitNumber: 1,
          unitTitle: 'Unit 1: $subject',
          isDarkMode: !widget.isLight,
          languageCode: widget.languageCode,
          initialVideos: preloaded.isNotEmpty ? preloaded : null,
        ),
      ),
    );
  }

  List<int> get _availableGrades {
    return [9, 10, 11, 12]
        .where((g) => (_gradeVideos[g] ?? []).isNotEmpty)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final bool isAmharic = widget.languageCode == 'am';
    final Color textColor =
        widget.isLight ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color subColor =
        widget.isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    final activeGrades = _availableGrades;
    final bool completelyEmpty =
        !_isLoading && _tutorialVideos.isEmpty && activeGrades.isEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          if (_isLoading)
            const LinearProgressIndicator(
              minHeight: 2.5,
              color: Color(0xFF0284C7),
              backgroundColor: Colors.transparent,
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetchDatabaseData,
              color: const Color(0xFF0284C7),
              child: completelyEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.55,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.ondemand_video_rounded,
                                    size: 52, color: subColor),
                                const SizedBox(height: 12),
                                Text(
                                  isAmharic
                                      ? 'ገና የተጫነ ቪዲዮ የለም'
                                      : 'No videos published yet',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 10),
                          if (_tutorialVideos.isNotEmpty) ...[
                            _buildTutorialsAndGuidesSection(
                                textColor, isAmharic),
                            const SizedBox(height: 18),
                          ],
                          if (activeGrades.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                              child: Text(
                                isAmharic ? 'የቪዲዮ ትምህርቶች' : 'Video Lessons',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: textColor,
                                ),
                              ),
                            ),
                            _buildGradeSwitcher(
                                textColor, isAmharic, activeGrades),
                            const SizedBox(height: 16),
                            _buildSelectedGradeSubjects(
                                textColor, subColor, isAmharic, activeGrades),
                          ],
                          const SizedBox(height: 48),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── YouTube-style UI ─────────────────────────

  int _visibleCount = 8;

  /// Filter chips: All | Grade 9 | Grade 10 ...
  Widget _buildGradeSwitcher(
      Color textColor, bool isAmharic, List<int> activeGrades) {
    final grades = [0, ...activeGrades];
    final bool isLight = widget.isLight;
    final int effective =
        (_selectedGrade == 0 || activeGrades.contains(_selectedGrade))
            ? _selectedGrade
            : 0;

    return SizedBox(
      height: 40,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: grades.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final g = grades[i];
          final sel = effective == g;
          final label = g == 0
              ? (isAmharic ? 'ሁሉም' : 'All')
              : (isAmharic ? '$gኛ ክፍል' : 'Grade $g');
          return GestureDetector(
            onTap: () => setState(() {
              _selectedGrade = g;
              _visibleCount = 8;
            }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sel
                    ? (isLight ? const Color(0xFF0F172A) : Colors.white)
                    : (isLight
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFF1E293B)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: sel
                      ? (isLight ? Colors.white : const Color(0xFF0F172A))
                      : textColor,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Vertical feed (YouTube home style) of the lesson videos.
  Widget _buildSelectedGradeSubjects(Color textColor, Color subColor,
      bool isAmharic, List<int> activeGrades) {
    final int effective =
        (_selectedGrade == 0 || activeGrades.contains(_selectedGrade))
            ? _selectedGrade
            : 0;

    final List<VideoModel> all = effective == 0
        ? [for (final g in activeGrades) ...(_gradeVideos[g] ?? [])]
        : List<VideoModel>.from(_gradeVideos[effective] ?? []);

    if (all.isEmpty) return const SizedBox.shrink();
    final shown = all.take(_visibleCount).toList();

    return Column(
      children: [
        for (final v in shown)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: _buildFeedCard(v, textColor, subColor, isAmharic),
          ),
        if (all.length > shown.length)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextButton.icon(
              onPressed: () => setState(() => _visibleCount += 8),
              icon: const Icon(Icons.expand_more_rounded),
              label: Text(isAmharic ? 'ተጨማሪ አሳይ' : 'Show more'),
            ),
          ),
      ],
    );
  }

  Widget _durationBadge(String text) => Positioned(
        bottom: 8,
        right: 8,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(
            text,
            style: const TextStyle(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
      );

  /// Small round icon button used for Favorite / Like / Download.
  Widget _actionIcon({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    String? tooltip,
    double size = 20,
  }) {
    return Tooltip(
      message: tooltip ?? '',
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Icon(icon, size: size, color: color),
        ),
      ),
    );
  }

  Widget _downloadAction(VideoModel video, Color muted) {
    final bool am = widget.languageCode == 'am';
    if (_dlProgress.containsKey(video.id)) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            value: _compressing.contains(video.id)
                ? null
                : _dlProgress[video.id]?.clamp(0.05, 1.0),
            color: const Color(0xFF0284C7),
          ),
        ),
      );
    }
    final bool done = _downloadedIds.contains(video.id);
    return _actionIcon(
      icon: done ? Icons.download_done_rounded : Icons.download_rounded,
      color: done ? const Color(0xFF10B981) : muted,
      tooltip: am ? 'አውርድ' : 'Download',
      onTap: () => _handleDownload(video),
    );
  }

  Widget _favLikeActions(VideoModel video, Color muted) {
    final bool fav = VideoEngagementService.isFavorite(video.id);
    final bool liked = VideoEngagementService.isLiked(video.id);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _actionIcon(
          icon: fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          color: fav ? const Color(0xFFEF4444) : muted,
          onTap: () => VideoEngagementService.toggleFavorite(video.id),
        ),
        _actionIcon(
          icon: liked ? Icons.thumb_up_alt_rounded : Icons.thumb_up_off_alt_rounded,
          color: liked ? const Color(0xFF2563EB) : muted,
          onTap: () => VideoEngagementService.toggleLike(video.id),
        ),
        _downloadAction(video, muted),
      ],
    );
  }

  String _sizeText(VideoModel v) => (v.fileSize != null && v.fileSize! > 0)
      ? '${(v.fileSize! / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '';

  /// Big 16:9 YouTube-like card for a lesson video.
  Widget _buildFeedCard(
      VideoModel video, Color textColor, Color subColor, bool isAmharic) {
    final Color accent = _subjectColor(video.subject);
    final String title = video.title.isNotEmpty
        ? video.title
        : (video.subject.isNotEmpty
            ? video.subject
            : 'Lesson Unit ${video.unitNumber}');
    final meta = [
      if (video.subject.isNotEmpty) video.subject,
      isAmharic ? '${video.grade}ኛ ክፍል' : 'Grade ${video.grade}',
      if (_sizeText(video).isNotEmpty) _sizeText(video),
    ].join('  •  ');

    return GestureDetector(
      onTap: () => _openUnitPlaylist(video.grade, video.subject),
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _AutoCachingThumbnail(
                    video: video,
                    accentColor: accent,
                    isLight: widget.isLight,
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.28),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.play_arrow_rounded,
                          color: Colors.white, size: 30),
                    ),
                  ),
                  if (video.durationText != null &&
                      video.durationText!.isNotEmpty)
                    _durationBadge(video.durationText!),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  (video.subject.isNotEmpty ? video.subject : 'L')
                      .substring(0, 1)
                      .toUpperCase(),
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 16, fontWeight: FontWeight.w900, color: accent),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.8, color: subColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 40, top: 2),
            child: _favLikeActions(video, subColor),
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialsAndGuidesSection(Color textColor, bool isAmharic) {
    final items = _tutorialVideos;
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isAmharic
                        ? 'የመተግበሪያ መመሪያዎች'
                        : 'App Tutorials & Guides',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: () => AppTutorialsScreen.open(
                  context,
                  isDarkMode: !widget.isLight,
                  languageCode: widget.languageCode,
                ),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    isAmharic ? 'ሁሉንም' : 'See All',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0284C7),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 218,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _buildTutorialCard(
              items[i],
              textColor,
              widget.isLight
                  ? const Color(0xFF64748B)
                  : const Color(0xFF94A3B8),
              isAmharic,
            ),
          ),
        ),
      ],
    );
  }

  /// Tutorial card: thumbnail + title + [favorite] [like] [download].
  /// No category label and no "Continue" button.
  Widget _buildTutorialCard(
      VideoModel video, Color textColor, Color muted, bool isAmharic) {
    final Color accent = video.isMotivation
        ? const Color(0xFF7C3AED)
        : const Color(0xFF10B981);
    final bool isLight = widget.isLight;
    final String title =
        video.title.isNotEmpty ? video.title : 'Lesson ${video.unitNumber}';

    return GestureDetector(
      onTap: () => HowToStartScreen.open(
        context,
        video: video,
        isDarkMode: !isLight,
        languageCode: widget.languageCode,
        initialCategory: video.isMotivation ? 'motivation' : 'how_to_start',
      ),
      child: Container(
        width: 250,
        decoration: BoxDecoration(
          color: isLight ? Colors.white : const Color(0xFF111827),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color:
                isLight ? const Color(0xFFE8EDF3) : const Color(0xFF1F2937),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isLight ? 0.05 : 0.25),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _AutoCachingThumbnail(
                    video: video,
                    accentColor: accent,
                    isLight: isLight,
                  ),
                  if (video.durationText != null &&
                      video.durationText!.isNotEmpty)
                    _durationBadge(video.durationText!),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  height: 1.3,
                  color: textColor,
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
              child: Row(
                children: [
                  _favLikeActions(video, muted),
                  const Spacer(),
                  if (_sizeText(video).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        _sizeText(video),
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: muted),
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

class _AutoCachingThumbnail extends StatefulWidget {
  final VideoModel video;
  final Color accentColor;
  final bool isLight;

  const _AutoCachingThumbnail({
    required this.video,
    required this.accentColor,
    required this.isLight,
  });

  @override
  State<_AutoCachingThumbnail> createState() => _AutoCachingThumbnailState();
}

class _AutoCachingThumbnailState extends State<_AutoCachingThumbnail> {
  String? _localThumbnailPath;

  @override
  void initState() {
    super.initState();
    _resolveAndCacheThumbnail();
  }

  @override
  void didUpdateWidget(covariant _AutoCachingThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.video.thumbnailUrl != widget.video.thumbnailUrl ||
        oldWidget.video.localThumbnailPath != widget.video.localThumbnailPath) {
      _localThumbnailPath = null;
      _resolveAndCacheThumbnail();
    }
  }

  void _resolveAndCacheThumbnail() async {
    final video = widget.video;
    if (video.localThumbnailPath != null &&
        video.localThumbnailPath!.isNotEmpty) {
      final f = File(video.localThumbnailPath!);
      if (f.existsSync()) {
        if (mounted) setState(() => _localThumbnailPath = f.path);
        return;
      }
    }

    final String url = video.thumbnailUrl;
    if (url.isEmpty || !url.startsWith('http')) return;

    final cached = await OfflineManager.getCachedImagePath(url);
    if (cached != null && mounted) {
      setState(() => _localThumbnailPath = cached);
    }
  }

  @override
  Widget build(BuildContext context) {
    final video = widget.video;

    if (_localThumbnailPath != null &&
        File(_localThumbnailPath!).existsSync()) {
      return Image.file(
        File(_localThumbnailPath!),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildFallbackCover(),
      );
    }

    final String thumbUrl = video.thumbnailUrl;
    if (thumbUrl.isNotEmpty &&
        (thumbUrl.startsWith('http://') || thumbUrl.startsWith('https://'))) {
      return Image.network(
        thumbUrl,
        headers: HuggingFaceService.headersForUrl(thumbUrl),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildFallbackCover(),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            color: widget.isLight
                ? const Color(0xFFF1F5F9)
                : const Color(0xFF0F172A),
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.0,
                  color: Color(0xFF0284C7),
                ),
              ),
            ),
          );
        },
      );
    }

    return _buildFallbackCover();
  }

  Widget _buildFallbackCover() {
    final String label = widget.video.subject.isNotEmpty
        ? widget.video.subject
        : (widget.video.title.isNotEmpty ? widget.video.title : 'Lesson');

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            widget.accentColor.withValues(alpha: 0.9),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.all(10),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.smart_display_rounded,
              size: 26,
              color: Colors.white,
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}