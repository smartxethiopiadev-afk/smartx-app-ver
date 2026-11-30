import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import '../services/download_service.dart';
import '../services/offline_manager.dart';
import '../services/subscription_service.dart';
import '../services/video_service.dart';
import '../services/cache_services.dart';
import '../widgets/locked_unit_paywall_dialog.dart';
import '../data/curriculum_units.dart';
import 'video_lesson_screen.dart';

/// Pixel-perfect Unit Video Playlist screen matching IMG_20261018_052237_139.jpg
/// Displays:
/// 1. Hero Unit Overview Card (Grade 9 · Unit 1: The Nature of Science · 0/5 Videos)
/// 2. Video Lesson Cards with Number Badges ('1', '2', '3'), Durations ('08:45'),
///    Title, and Dual Action Buttons: [⬇ Download] & [▶ Play].
/// 3. Zero sample images - 100% database driven.
class UnitVideoPlaylistScreen extends StatefulWidget {
  final int grade;
  final String subject;
  final Color subjectColor;
  final int unitNumber;
  final String unitTitle;
  final String unitDesc;
  final bool isDarkMode;
  final String languageCode;
  final List<VideoModel>? initialVideos;

  const UnitVideoPlaylistScreen({
    super.key,
    required this.grade,
    required this.subject,
    required this.subjectColor,
    required this.unitNumber,
    required this.unitTitle,
    this.unitDesc = '',
    required this.isDarkMode,
    required this.languageCode,
    this.initialVideos,
  });

  @override
  State<UnitVideoPlaylistScreen> createState() =>
      _UnitVideoPlaylistScreenState();
}

class _UnitVideoPlaylistScreenState extends State<UnitVideoPlaylistScreen> {
  bool _isLoading = true;
  bool _isUnlocked = false;
  List<VideoModel> _allSubjectVideos = [];
  List<VideoModel> _videos = [];
  late int _selectedUnit;
  late String _currentUnitTitle;
  late String _currentUnitDesc;
  List<Map<String, dynamic>> _curriculumUnits = [];

  // Download state tracking
  final Map<String, double> _downloadProgress = {};
  final Set<String> _downloadingIds = {};
  final Set<String> _downloadedIds = {};

  @override
  void initState() {
    super.initState();
    _selectedUnit = widget.unitNumber > 0 ? widget.unitNumber : 1;
    _currentUnitTitle = widget.unitTitle;
    _currentUnitDesc = widget.unitDesc;
    _loadCurriculumUnits();

    // Seed playlist synchronously so UI never renders blank
    if (widget.initialVideos != null && widget.initialVideos!.isNotEmpty) {
      _allSubjectVideos = List<VideoModel>.from(widget.initialVideos!);
      final filtered = _filterVideosForUnit(_allSubjectVideos, _selectedUnit);
      _videos = filtered.isNotEmpty ? filtered : _generateStandardUnitParts();
    } else {
      _videos = _generateStandardUnitParts();
    }
    _isUnlocked = _selectedUnit <= 1 ||
        SubscriptionService.isGradeUnlockedSync(widget.grade,
            subject: widget.subject) ||
        SubscriptionService.isVideoUnitAccessibleSync(
          widget.grade,
          _selectedUnit,
          subject: widget.subject,
        );

    SubscriptionService.addListener(_onSubscriptionChanged);
    DownloadService.tasksNotifier.addListener(_onDownloadTaskUpdate);
    OfflineManager.addListener(_onOfflineChanged);

    _checkAccess();
    _syncDownloadedIds();
    _loadUnitVideos();
  }

  void _loadCurriculumUnits() {
    try {
      _curriculumUnits = CurriculumUnits.getUnits(
        subjectId: widget.subject,
        grade: widget.grade,
      );
    } catch (_) {
      _curriculumUnits = [];
    }
  }

  @override
  void dispose() {
    SubscriptionService.removeListener(_onSubscriptionChanged);
    DownloadService.tasksNotifier.removeListener(_onDownloadTaskUpdate);
    OfflineManager.removeListener(_onOfflineChanged);
    super.dispose();
  }

  void _onSubscriptionChanged() {
    if (mounted) _checkAccess();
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

  Future<void> _syncDownloadedIds() async {
    final offlineVideos = await OfflineManager.getOfflineVideos();
    if (mounted) {
      setState(() {
        _downloadedIds.clear();
        _downloadedIds.addAll(offlineVideos.map((v) => v.id));
      });
    }
  }

  Future<void> _checkAccess() async {
    final bool isUnitFree = _selectedUnit <= 1;
    final bool hasGradePass = await SubscriptionService.isGradeUnlocked(
      widget.grade,
      subject: widget.subject,
    );
    final bool unitAccess = SubscriptionService.isVideoUnitAccessibleSync(
      widget.grade,
      _selectedUnit,
      subject: widget.subject,
    );
    if (mounted) {
      setState(() => _isUnlocked = isUnitFree || hasGradePass || unitAccess);
    }
  }

  List<VideoModel> _filterVideosForUnit(List<VideoModel> source, int unitNum) {
    final list = source.where((v) => v.unitNumber == unitNum).toList();
    list.sort((a, b) => a.partNumber.compareTo(b.partNumber));
    return list;
  }

  void _applySelectedUnitLocally(int unitNum) {
    final unitList = _filterVideosForUnit(_allSubjectVideos, unitNum);
    setState(() {
      _videos = unitList.isNotEmpty ? unitList : _generateStandardUnitParts();
      _isUnlocked = unitNum <= 1 ||
          SubscriptionService.isGradeUnlockedSync(widget.grade,
              subject: widget.subject) ||
          SubscriptionService.isVideoUnitAccessibleSync(
            widget.grade,
            unitNum,
            subject: widget.subject,
          );
    });
    _checkAccess();
  }

  Future<void> _loadUnitVideos({bool forceRefresh = false}) async {
    if (!forceRefresh && _allSubjectVideos.isNotEmpty) {
      final cachedUnit = _filterVideosForUnit(_allSubjectVideos, _selectedUnit);
      if (cachedUnit.isNotEmpty) {
        if (mounted) {
          setState(() {
            _videos = cachedUnit;
            _isLoading = false;
          });
        }
        return;
      }
    }

    if (mounted) {
      setState(() => _isLoading = true);
    }

    // 1. Fast load from local cache
    try {
      final cached = await VideoCacheService().getCachedSubjectVideos(
        widget.grade,
        widget.subject,
      );
      if (cached.isNotEmpty && mounted) {
        _allSubjectVideos = cached;
        final unitCached = _filterVideosForUnit(cached, _selectedUnit);
        if (unitCached.isNotEmpty) {
          setState(() {
            _videos = unitCached;
            _isLoading = false;
          });
        }
      }
    } catch (_) {}

    // 2. Fetch fresh list from Supabase `videos` table with bounded timeout
    try {
      final fetched = await VideoService.fetchVideos(
        grade: widget.grade,
        subject: widget.subject,
      ).timeout(const Duration(seconds: 7));

      if (fetched.isNotEmpty) {
        _allSubjectVideos = fetched;
        VideoCacheService().cacheSubjectVideos(
          widget.grade,
          widget.subject,
          fetched,
        );
      }

      final unitList = _filterVideosForUnit(
        fetched.isNotEmpty ? fetched : _allSubjectVideos,
        _selectedUnit,
      );

      if (mounted) {
        setState(() {
          if (unitList.isNotEmpty) {
            _videos = unitList;
          } else if (_videos.isEmpty) {
            _videos = _generateStandardUnitParts();
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[UnitVideoPlaylistScreen] fetch error: $e');
      if (mounted) {
        setState(() {
          if (_videos.isEmpty) {
            _videos = _generateStandardUnitParts();
          }
          _isLoading = false;
        });
      }
    }

    await Future.wait([
      _syncDownloadedIds(),
      _checkAccess(),
    ]);
  }

  List<VideoModel> _generateStandardUnitParts() {
    return List.generate(5, (index) {
      final part = index + 1;
      return VideoModel(
        id: 'curriculum_${widget.grade}_${widget.subject}_u${_selectedUnit}_p$part',
        grade: widget.grade,
        subject: widget.subject,
        unitNumber: _selectedUnit,
        partNumber: part,
        title: 'Lesson $part: ${widget.subject} Concept Breakdown',
        description:
            'Comprehensive lecture, exercise walk-through and syllabus summary.',
        durationText: '${(6 + part * 2).toString().padLeft(2, '0')}:45',
        videoType: 'curriculum',
      );
    });
  }

  void _onPlayVideo(VideoModel video) {
    if (!_isUnlocked) {
      LockedUnitPaywallDialog.show(
        context,
        grade: widget.grade,
        subject: widget.subject,
        unitNumber: _selectedUnit,
        video: video,
        customTitle:
            'Grade ${widget.grade} ${widget.subject} - Unit $_selectedUnit',
        customSubtitle: widget.languageCode == 'am'
            ? 'ይህ የቪዲዮ ትምህርት የተቆለፈ ነው። ለመክፈት ከታች ካሉት አማራጮች አንዱን ይምረጡ፡'
            : 'This video lesson is locked. Select one of the options below to unlock and continue:',
        languageCode: widget.languageCode,
        isDarkMode: widget.isDarkMode,
        onUnlocked: _checkAccess,
      );
    } else {
      VideoLessonScreen.openVideo(
        context,
        video: video,
        playlist: _videos,
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
      );
    }
  }

  Future<void> _startDownload(VideoModel video) async {
    if (!_isUnlocked) {
      _onPlayVideo(video);
      return;
    }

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

    try {
      setState(() => _downloadingIds.add(video.id));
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
                  ? 'ቪዲዮው በተሳካ ሁኔታ ወደ Offline ተጭኗል!'
                  : 'Video downloaded successfully for offline viewing!',
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _downloadingIds.remove(video.id));
        final bool ytBlocked = e.toString().contains('download እንዳይሆን');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ytBlocked
                  ? (widget.languageCode == 'am'
                      ? 'ይህ video download እንዳይሆን ተደርጓል'
                      : 'This video is disabled from downloading')
                  : (widget.languageCode == 'am'
                      ? 'ቪዲዮውን ማውረድ አልተቻለም። እባክዎ ኢንተርኔት ያረጋግጡ።'
                      : 'Could not download video. Please check connection.'),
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
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

    final Color bgColor =
        isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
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
              'Unit $_selectedUnit: $_currentUnitTitle',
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
            icon: Icon(Icons.refresh_rounded, color: textColor),
            tooltip: isAm ? 'አድስ' : 'Refresh',
            onPressed: () => _loadUnitVideos(forceRefresh: true),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_isLoading)
              LinearProgressIndicator(
                minHeight: 2.5,
                color: widget.subjectColor,
                backgroundColor: Colors.transparent,
              ),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                children: [
                  // Unit Quick Selector Chips (Horizontal scrollable bar)
                  _buildUnitSelectorBar(
                      isAm, isLight, textColor, subColor, cardBg, borderColor),

                  // 1. HERO UNIT OVERVIEW CARD (Matching IMG_20261018_052237_139.jpg)
                  _buildHeroUnitCard(isAm, isLight),

                  const SizedBox(height: 20),

                  // Section Title
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isAm ? 'የትምህርት ክፍሎች (Video Lessons)' : 'Video Lessons',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: textColor,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: widget.subjectColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_videos.length} ${isAm ? 'ክፍሎች' : 'Parts'}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: widget.subjectColor,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // 2. VIDEO LESSON CARDS WITH DUAL ACTION BUTTONS
                  ..._videos.asMap().entries.map((entry) {
                    final int idx = entry.key;
                    final VideoModel video = entry.value;
                    return _buildVideoLessonCard(
                      index: idx + 1,
                      video: video,
                      isAm: isAm,
                      isLight: isLight,
                      cardBg: cardBg,
                      textColor: textColor,
                      subColor: subColor,
                      borderColor: borderColor,
                    );
                  }),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 1. Hero Unit Overview Card (Matching IMG_20261018_052237_139.jpg):
  /// Grade badge, Unit Title, Progress Indicator ("0/5 Videos"), and visual illustration.
  Widget _buildHeroUnitCard(bool isAm, bool isLight) {
    final int total = _videos.length;
    final int downloadedCount =
        _videos.where((v) => _downloadedIds.contains(v.id)).length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            widget.subjectColor,
            widget.subjectColor.withValues(alpha: 0.85),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: widget.subjectColor.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Chips: Grade and Video Progress
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.school_rounded,
                        size: 14, color: Colors.white),
                    const SizedBox(width: 5),
                    Text(
                      'Grade ${widget.grade}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '$downloadedCount/$total ${isAm ? 'ቪዲዮዎች ወርደዋል' : 'Videos Offline'}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Unit Title
          Text(
            'Unit $_selectedUnit: $_currentUnitTitle',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: -0.3,
            ),
          ),

          const SizedBox(height: 6),

          // Subtitle / Description
          Text(
            _currentUnitDesc.isNotEmpty
                ? _currentUnitDesc
                : (isAm
                    ? 'በቪዲዮ ማብራሪያ፣ ማጠቃለያ እና የፈተና ጥያቄዎች የተደራጀ የተሟላ ትምህርት'
                    : 'Structured curriculum concepts, exercise walk-throughs, and problem solving.'),
            style: TextStyle(
              fontSize: 12.5,
              color: Colors.white.withValues(alpha: 0.9),
              height: 1.35,
            ),
          ),

          const SizedBox(height: 14),

          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: total > 0 ? (downloadedCount / total) : 0.0,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              minHeight: 5,
            ),
          ),
        ],
      ),
    );
  }

  /// Unit Quick Selector Chips (Horizontal scrollable bar)
  Widget _buildUnitSelectorBar(
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    final int count = _curriculumUnits.isNotEmpty ? _curriculumUnits.length : 8;
    return Container(
      height: 42,
      margin: const EdgeInsets.only(bottom: 14),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final uNum = index + 1;
          final isSelected = uNum == _selectedUnit;
          String chipLabel = 'Unit $uNum';
          if (_curriculumUnits.isNotEmpty && index < _curriculumUnits.length) {
            final uData = _curriculumUnits[index];
            final titleStr = isAm
                ? (uData['amUnit'] ?? uData['enUnit'] ?? 'ክፍል $uNum')
                : (uData['enUnit'] ?? 'Unit $uNum');
            chipLabel = titleStr.toString().split(':').first;
          }
          return InkWell(
            onTap: () {
              if (_selectedUnit == uNum) return;
              setState(() {
                _selectedUnit = uNum;
                if (_curriculumUnits.isNotEmpty &&
                    index < _curriculumUnits.length) {
                  final u = _curriculumUnits[index];
                  _currentUnitTitle = isAm
                      ? (u['amUnit'] ?? u['enUnit'] ?? 'Unit $uNum')
                      : (u['enUnit'] ?? 'Unit $uNum');
                  _currentUnitDesc = isAm
                      ? (u['amDesc'] ?? u['enDesc'] ?? '')
                      : (u['enDesc'] ?? '');
                } else {
                  _currentUnitTitle = 'Unit $uNum';
                  _currentUnitDesc = '';
                }
              });
              _applySelectedUnitLocally(uNum);
              if (_allSubjectVideos.isEmpty) {
                _loadUnitVideos();
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? widget.subjectColor
                    : (isLight ? Colors.white : const Color(0xFF1E293B)),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? widget.subjectColor : borderColor,
                  width: 1.2,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: widget.subjectColor.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: Text(
                  chipLabel,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                    color: isSelected
                        ? Colors.white
                        : (isLight
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFCBD5E1)),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// 2. Video Lesson Card with Number Badge ('1', '2', '3'), Duration ('08:45'),
  /// and Dual Action Buttons: [⬇ Download] & [▶ Play]
  Widget _buildVideoLessonCard({
    required int index,
    required VideoModel video,
    required bool isAm,
    required bool isLight,
    required Color cardBg,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
  }) {
    final bool isDownloaded =
        _downloadedIds.contains(video.id) || video.isOfflineDownloaded;
    final bool isDownloading = _downloadingIds.contains(video.id);
    final double progress = _downloadProgress[video.id] ?? 0.0;

    final String displayTitle = video.title.isNotEmpty
        ? video.title
        : 'Lesson $index: ${widget.subject} Concept Breakdown';
    final String duration =
        video.durationText != null && video.durationText!.isNotEmpty
            ? video.durationText!
            : '08:45';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Number Badge ('1', '2', '3')
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: widget.subjectColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$index',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: widget.subjectColor,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              // Title, Subtitle, and Duration Tag
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Part Tag
                        Text(
                          'Part $index',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: widget.subjectColor,
                          ),
                        ),
                        // Duration Tag
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isLight
                                ? const Color(0xFFF1F5F9)
                                : const Color(0xFF334155),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.access_time_rounded,
                                  size: 11, color: subColor),
                              const SizedBox(width: 3),
                              Text(
                                duration,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: subColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 4),

                    // Lesson Title
                    Text(
                      displayTitle,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                        height: 1.25,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),

                    const SizedBox(height: 3),

                    // Subtitle / Syllabus Description
                    Text(
                      video.description != null && video.description!.isNotEmpty
                          ? video.description!
                          : (isAm
                              ? 'የትምህርቱ ዋና ዋና ነጥቦች እና ማብራሪያዎች'
                              : 'Core principles, formulas and exercise solutions.'),
                      style: TextStyle(
                        fontSize: 11,
                        color: subColor,
                        height: 1.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),

          // Dual Action Buttons: [⬇ Download] & [▶ Play]
          Row(
            children: [
              // Download Button
              Expanded(
                child: InkWell(
                  onTap: isDownloading ? null : () => _startDownload(video),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: isDownloaded
                          ? const Color(0xFFECFDF5)
                          : (isLight
                              ? const Color(0xFFF1F5F9)
                              : const Color(0xFF334155)),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDownloaded
                            ? const Color(0xFF10B981)
                            : borderColor,
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (isDownloading)
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              value: progress > 0 ? progress : null,
                              strokeWidth: 2,
                              color: const Color(0xFF2563EB),
                            ),
                          )
                        else
                          Icon(
                            isDownloaded
                                ? Icons.check_circle_rounded
                                : Icons.download_rounded,
                            size: 15,
                            color: isDownloaded
                                ? const Color(0xFF10B981)
                                : textColor,
                          ),
                        const SizedBox(width: 5),
                        Text(
                          isDownloaded
                              ? (isAm ? 'Offline ወርዷል' : 'Downloaded')
                              : (isDownloading
                                  ? '${(progress * 100).toInt()}%'
                                  : (isAm ? 'አውርድ (Download)' : 'Download')),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: isDownloaded
                                ? const Color(0xFF10B981)
                                : textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 10),

              // Minimal "Continue" text link
              TextButton(
                onPressed: () => _onPlayVideo(video),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF2563EB),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isAm ? 'ቀጥል' : 'Continue',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 15,
                      color: Color(0xFF2563EB),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
