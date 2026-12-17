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

  @override
  void initState() {
    super.initState();
    _fetchDatabaseData();
    OfflineManager.addListener(_onOfflineDataChanged);
  }

  @override
  void dispose() {
    OfflineManager.removeListener(_onOfflineDataChanged);
    super.dispose();
  }

  void _onOfflineDataChanged() {
    if (mounted) {
      _fetchDatabaseData();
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
                            _buildGradeSwitcher(
                                textColor, isAmharic, activeGrades),
                            const SizedBox(height: 14),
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

  Widget _buildGradeSwitcher(
      Color textColor, bool isAmharic, List<int> activeGrades) {
    final grades = [0, ...activeGrades];
    final bool isLight = widget.isLight;
    final int effectiveGrade =
        (_selectedGrade == 0 || activeGrades.contains(_selectedGrade))
            ? _selectedGrade
            : 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isAmharic ? 'የትምህርት ክፍሎች (Grades)' : 'Curriculum Grades',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                ),
              ),
              InkWell(
                onTap: () => setState(() => _selectedGrade = 0),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isAmharic ? 'ሁሉንም እይ' : 'Show All',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0284C7),
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(Icons.apps_rounded,
                          size: 14, color: Color(0xFF0284C7)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: grades.map((g) {
                final bool isSelected = effectiveGrade == g;
                final label = g == 0
                    ? (isAmharic ? 'ሁሉም' : 'All')
                    : (isAmharic ? '$gኛ ክፍል' : 'Grade $g');

                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: InkWell(
                    onTap: () => setState(() => _selectedGrade = g),
                    borderRadius: BorderRadius.circular(20),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 15, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF0284C7)
                            : (isLight
                                ? Colors.white
                                : const Color(0xFF111827)),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF0284C7)
                              : (isLight
                                  ? const Color(0xFFCBD5E1)
                                  : const Color(0xFF1F2937)),
                        ),
                      ),
                      child: Text(
                        label,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected ? Colors.white : textColor,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedGradeSubjects(Color textColor, Color subColor,
      bool isAmharic, List<int> activeGrades) {
    final int effectiveGrade =
        (_selectedGrade == 0 || activeGrades.contains(_selectedGrade))
            ? _selectedGrade
            : 0;

    if (effectiveGrade == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: activeGrades
            .map((g) => _buildSingleGradeSection(g, textColor, isAmharic))
            .toList(),
      );
    }

    return _buildSingleGradeSection(effectiveGrade, textColor, isAmharic);
  }

  Widget _buildSingleGradeSection(
      int grade, Color textColor, bool isAmharic) {
    final items = _gradeVideos[grade] ?? [];
    if (items.isEmpty) return const SizedBox.shrink();

    Color gradeColor = const Color(0xFF0284C7);
    if (grade == 10) gradeColor = const Color(0xFF4F46E5);
    if (grade == 11) gradeColor = const Color(0xFF0D9488);
    if (grade == 12) gradeColor = const Color(0xFFD97706);

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: gradeColor.withValues(
                        alpha: widget.isLight ? 0.12 : 0.22),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Grade $grade',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: gradeColor,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAmharic
                        ? 'የ$gradeኛ ክፍል ቪዲዮ ትምህርቶች'
                        : 'Grade $grade Video Lessons',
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
          ),
          SizedBox(
            height: 194,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                return _buildCourseCard(
                  video: items[index],
                  isTutorial: false,
                  textColor: textColor,
                  isAmharic: isAmharic,
                );
              },
            ),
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
                        ? 'የመተግበሪያ መመሪያዎች (Tutorials)'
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
                onTap: () {
                  AppTutorialsScreen.open(
                    context,
                    isDarkMode: !widget.isLight,
                    languageCode: widget.languageCode,
                  );
                },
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
          height: 194,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              return _buildCourseCard(
                video: items[index],
                isTutorial: true,
                textColor: textColor,
                isAmharic: isAmharic,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCourseCard({
    required VideoModel video,
    required bool isTutorial,
    required Color textColor,
    required bool isAmharic,
  }) {
    final String courseTitle = video.title.isNotEmpty
        ? video.title
        : (video.subject.isNotEmpty
            ? video.subject
            : 'Lesson Unit ${video.unitNumber}');

    final Color accentColor = isTutorial
        ? (video.isMotivation
            ? const Color(0xFF7C3AED)
            : const Color(0xFF10B981))
        : _subjectColor(video.subject);

    final String sizeTag = (video.fileSize != null && video.fileSize! > 0)
        ? '${(video.fileSize! / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '';

    void openTarget() {
      if (isTutorial) {
        HowToStartScreen.open(
          context,
          video: video,
          isDarkMode: !widget.isLight,
          languageCode: widget.languageCode,
          initialCategory: video.isMotivation ? 'motivation' : 'how_to_start',
        );
      } else {
        _openUnitPlaylist(video.grade, video.subject);
      }
    }

    return Container(
      width: 222,
      decoration: BoxDecoration(
        color: widget.isLight ? Colors.white : const Color(0xFF111827),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: widget.isLight
              ? const Color(0xFFE2E8F0)
              : const Color(0xFF1F2937),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: widget.isLight ? 0.04 : 0.2),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: openTarget,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Wide, prominent 16:9 image area
            SizedBox(
              height: 112,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _AutoCachingThumbnail(
                    video: video,
                    accentColor: accentColor,
                    isLight: widget.isLight,
                  ),
                  if (sizeTag.isNotEmpty)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          sizeTag,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  if (video.durationText != null &&
                      video.durationText!.isNotEmpty)
                    Positioned(
                      bottom: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          video.durationText!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
              child: Text(
                courseTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 9),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isTutorial
                            ? (video.isMotivation
                                ? (isAmharic ? 'ተነሳሽነት' : 'Motivation')
                                : (isAmharic ? 'መመሪያ' : 'Guide'))
                            : video.subject,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isAmharic ? 'ቀጥል' : 'Continue',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 3),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 12,
                          color: Colors.white,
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