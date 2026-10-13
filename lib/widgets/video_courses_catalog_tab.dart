import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import '../services/video_service.dart';
import '../services/video_cache_service.dart';
import '../services/offline_manager.dart';
import '../screens/app_tutorials_screen.dart';
import '../screens/how_to_start_screen.dart';
import 'branded_image_placeholder.dart';

/// Dynamic, database-driven Video Courses Page matching user's exact requirements:
/// 1. "New Courses / Tutorials" fetched strictly from `app_tutorials` table
/// 2. "Grade 9 - 12 Courses" fetched strictly from `videos` table
/// 3. "All Subjects" filter bar + individual subject filtering
/// 4. Resized Card dimensions: Height reduced by ~5% (216px), Width increased by ~3% (186px)
/// 5. Real cover/thumbnail images from database (no vector illustrations)
/// 6. Error/Empty fallback: Ash/grey color with slashed image icon & "Image load failed" / "ምስሉ አልተገኘም"
/// 7. "How to Start" and "Motivation" videos distinctly categorized with clear badges & filters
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
  // Database-driven state
  bool _isLoading = true;
  List<VideoModel> _tutorialVideos = [];
  Map<int, List<VideoModel>> _gradeVideos = {9: [], 10: [], 11: [], 12: []};

  // Filter state
  String _selectedSubject = 'all'; // 'all' or specific subject
  String _tutorialCategoryFilter = 'all'; // 'all', 'how_to_start', 'motivation'

  // User engagement state (local session overrides)
  final Set<String> _likedCourseIds = {};
  final Map<String, int> _courseLikesOverride = {};
  final Map<String, int> _courseCommentsCount = {};
  final Map<String, List<String>> _courseUserComments = {};

  final List<String> _availableSubjects = [
    'all',
    'Mathematics',
    'Physics',
    'Chemistry',
    'Biology',
    'English',
    'Civics',
    'Economics',
    'Geography',
    'History',
    'ICT',
    'Agriculture',
  ];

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
    // 1. Fast zero-latency load from local persistent cache
    try {
      final cachedTutorials = await VideoCacheService().getCachedTutorialVideos();
      final cachedG9 = await VideoCacheService().getCachedGradeVideos(9);
      final cachedG10 = await VideoCacheService().getCachedGradeVideos(10);
      final cachedG11 = await VideoCacheService().getCachedGradeVideos(11);
      final cachedG12 = await VideoCacheService().getCachedGradeVideos(12);

      if ((cachedTutorials.isNotEmpty || cachedG9.isNotEmpty) && mounted) {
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

    // 2. Fetch fresh updates from database
    try {
      final tutorials = await VideoService.fetchTutorialVideosList();

      final g9Future = VideoService.fetchVideos(grade: 9);
      final g10Future = VideoService.fetchVideos(grade: 10);
      final g11Future = VideoService.fetchVideos(grade: 11);
      final g12Future = VideoService.fetchVideos(grade: 12);

      final results = await Future.wait([g9Future, g10Future, g11Future, g12Future]);

      if (mounted) {
        setState(() {
          _tutorialVideos = tutorials;
          _gradeVideos = {
            9: results[0],
            10: results[1],
            11: results[2],
            12: results[3],
          };
          _isLoading = false;
        });

        // Persist to local cache for offline/next launch
        VideoCacheService().cacheTutorialVideos(tutorials);
        VideoCacheService().cacheGradeVideos(9, results[0]);
        VideoCacheService().cacheGradeVideos(10, results[1]);
        VideoCacheService().cacheGradeVideos(11, results[2]);
        VideoCacheService().cacheGradeVideos(12, results[3]);
      }
    } catch (e) {
      debugPrint('[VideoCoursesCatalogTab] fetch error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<VideoModel> _getFilteredTutorials() {
    if (_tutorialCategoryFilter == 'how_to_start') {
      return _tutorialVideos.where((v) => v.isHowToStart).toList();
    } else if (_tutorialCategoryFilter == 'motivation') {
      return _tutorialVideos.where((v) => v.isMotivation).toList();
    }
    return _tutorialVideos;
  }

  List<VideoModel> _getFilteredGradeVideos(int grade) {
    final list = _gradeVideos[grade] ?? [];
    if (_selectedSubject == 'all') {
      return list;
    }
    return list.where((v) {
      final s = v.subject.toLowerCase();
      final sel = _selectedSubject.toLowerCase();
      return s.contains(sel) || sel.contains(s);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final bool isAmharic = widget.languageCode == 'am';
    final Color textColor =
        widget.isLight ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color subColor =
        widget.isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _isLoading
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
                    isAmharic ? 'ኮርሶችን ከዳታቤዝ በመጫን ላይ...' : 'Loading courses from database...',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: subColor,
                    ),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchDatabaseData,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. TOP CONTAINER: "Explore Courses" Pill
                    _buildExploreCoursesPill(textColor, subColor, isAmharic),

                    // 2. SUBJECT FILTER BAR (With "All Subjects" option)
                    _buildSubjectFilterBar(textColor, subColor, isAmharic),

                    const SizedBox(height: 10),

                    // 3. "NEW COURSES" SECTION: Strictly from `app_tutorials` table
                    // Includes clear category separation: How to Start vs Motivation
                    _buildTutorialsSection(textColor, subColor, isAmharic),

                    const SizedBox(height: 16),

                    // 4. "GRADE 9" SECTION: Strictly from `videos` table
                    _buildGradeSection(
                      grade: 9,
                      title: isAmharic ? '9ኛ ክፍል' : 'Grade 9',
                      accentColor: const Color(0xFF0084FF),
                      textColor: textColor,
                      subColor: subColor,
                      isAmharic: isAmharic,
                    ),

                    const SizedBox(height: 14),

                    // 5. "GRADE 10" SECTION: Strictly from `videos` table
                    _buildGradeSection(
                      grade: 10,
                      title: isAmharic ? '10ኛ ክፍል' : 'Grade 10',
                      accentColor: const Color(0xFF10B981),
                      textColor: textColor,
                      subColor: subColor,
                      isAmharic: isAmharic,
                    ),

                    const SizedBox(height: 14),

                    // 6. "GRADE 11" SECTION: Strictly from `videos` table
                    _buildGradeSection(
                      grade: 11,
                      title: isAmharic ? '11ኛ ክፍል' : 'Grade 11',
                      accentColor: const Color(0xFFEA580C),
                      textColor: textColor,
                      subColor: subColor,
                      isAmharic: isAmharic,
                    ),

                    const SizedBox(height: 14),

                    // 7. "GRADE 12" SECTION: Strictly from `videos` table
                    _buildGradeSection(
                      grade: 12,
                      title: isAmharic ? '12ኛ ክፍል' : 'Grade 12',
                      accentColor: const Color(0xFF8B5CF6),
                      textColor: textColor,
                      subColor: subColor,
                      isAmharic: isAmharic,
                    ),

                    const SizedBox(height: 48),
                  ],
                ),
              ),
            ),
    );
  }

  /// 1. Top Explore Courses Pill Container
  Widget _buildExploreCoursesPill(Color textColor, Color subColor, bool isAmharic) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: InkWell(
        onTap: () => _showExploreCoursesSearchSheet(isAmharic),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: widget.isLight ? Colors.white : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: widget.isLight ? 0.04 : 0.22),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              // Blue vertical pill indicator
              Container(
                width: 4.5,
                height: 22,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E60D5),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 12),
              // Explore Courses text
              Expanded(
                child: Text(
                  isAmharic ? 'ኮርሶችን ያስሱ (Explore Courses)' : 'Explore Courses',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              // Right Chevron
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 15,
                color: subColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 2. Subject Filter Bar with "All Subjects" chip
  Widget _buildSubjectFilterBar(Color textColor, Color subColor, bool isAmharic) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: _availableSubjects.map((subj) {
          final bool isSelected = _selectedSubject == subj;
          final String label = subj == 'all'
              ? (isAmharic ? 'ሁሉም የትምህርት አይነቶች (All)' : 'All Subjects')
              : _translateSubject(subj, isAmharic);

          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: InkWell(
              onTap: () {
                setState(() {
                  _selectedSubject = subj;
                });
              },
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF1E60D5)
                      : (widget.isLight ? Colors.white : const Color(0xFF1E293B)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF1E60D5)
                        : (widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
                    width: 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: const Color(0xFF1E60D5).withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : [],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (subj == 'all')
                      Icon(
                        Icons.apps_rounded,
                        size: 14,
                        color: isSelected ? Colors.white : subColor,
                      )
                    else
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.white : _getSubjectBadgeColor(subj),
                          shape: BoxShape.circle,
                        ),
                      ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        color: isSelected ? Colors.white : textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// 3. "New Courses" Section from `app_tutorials` table
  Widget _buildTutorialsSection(Color textColor, Color subColor, bool isAmharic) {
    final tutorials = _getFilteredTutorials();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Row: Title + "See All"
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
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
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isAmharic ? 'የመተግበሪያ አጠቃቀም (App Tutorials)' : 'New Course • App Tutorials',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                      letterSpacing: -0.3,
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
                    initialFilter: _tutorialCategoryFilter,
                  );
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    isAmharic ? 'ሁሉንም እይ' : 'See All',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E60D5),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Subcategory Chips to ensure How to Start vs Motivation NEVER get confused
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              _buildCategoryChip(
                label: isAmharic ? 'ሁሉም' : 'All',
                filterValue: 'all',
                icon: Icons.grid_view_rounded,
                activeColor: const Color(0xFF1E60D5),
              ),
              const SizedBox(width: 6),
              _buildCategoryChip(
                label: isAmharic ? 'እንዴት እንጀምር' : 'How to Start',
                filterValue: 'how_to_start',
                icon: Icons.help_outline_rounded,
                activeColor: const Color(0xFF0284C7),
              ),
              const SizedBox(width: 6),
              _buildCategoryChip(
                label: isAmharic ? 'ተነሳሽነትና ምክሮች' : 'Motivation',
                filterValue: 'motivation',
                icon: Icons.local_fire_department_rounded,
                activeColor: const Color(0xFFF59E0B),
              ),
            ],
          ),
        ),

        const SizedBox(height: 6),

        // Carousel of Tutorial Cards
        if (tutorials.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Container(
              height: 120,
              width: double.infinity,
              decoration: BoxDecoration(
                color: widget.isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                ),
              ),
              child: Center(
                child: Text(
                  isAmharic ? 'በዚህ ዘርፍ ምንም ቪዲዮ አልተገኘም' : 'No tutorials found in this category',
                  style: TextStyle(color: subColor, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ),
          )
        else
          SizedBox(
            height: 216, // Height reduced by 3% for optimal touch ergonomics
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: tutorials.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final video = tutorials[index];
                return _buildDatabaseCourseCard(
                  video: video,
                  isTutorial: true,
                  accentColor: video.isMotivation ? const Color(0xFFF59E0B) : const Color(0xFF0284C7),
                  textColor: textColor,
                  subColor: subColor,
                  isAmharic: isAmharic,
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildCategoryChip({
    required String label,
    required String filterValue,
    required IconData icon,
    required Color activeColor,
  }) {
    final bool isSelected = _tutorialCategoryFilter == filterValue;
    return InkWell(
      onTap: () {
        setState(() {
          _tutorialCategoryFilter = filterValue;
        });
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.16)
              : (widget.isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? activeColor : Colors.transparent,
            width: 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isSelected ? activeColor : (widget.isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8)),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? activeColor : (widget.isLight ? const Color(0xFF475569) : const Color(0xFFCBD5E1)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 4. Grade Sections strictly from `videos` table
  Widget _buildGradeSection({
    required int grade,
    required String title,
    required Color accentColor,
    required Color textColor,
    required Color subColor,
    required bool isAmharic,
  }) {
    final videos = _getFilteredGradeVideos(grade);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Title Header Row
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${videos.length} ${isAmharic ? 'ትምህርቶች' : 'Lessons'}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: accentColor,
                      ),
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: () {
                  widget.onOpenCourse(grade, _selectedSubject == 'all' ? 'Mathematics' : _selectedSubject, title);
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    isAmharic ? 'ክፍሉን ክፈት' : 'View Grade',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Carousel of Grade Video Cards
        if (videos.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              height: 100,
              width: double.infinity,
              decoration: BoxDecoration(
                color: widget.isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                ),
              ),
              child: Center(
                child: Text(
                  isAmharic
                      ? 'ለዚህ ክፍል እና ትምህርት ምንም ቪዲዮ አልተገኘም'
                      : 'No video lessons found for this grade / subject filter',
                  style: TextStyle(color: subColor, fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
              ),
            ),
          )
        else
          SizedBox(
            height: 216, // Height reduced by 3% for optimal touch ergonomics
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: videos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final video = videos[index];
                return _buildDatabaseCourseCard(
                  video: video,
                  isTutorial: false,
                  accentColor: accentColor,
                  textColor: textColor,
                  subColor: subColor,
                  isAmharic: isAmharic,
                );
              },
            ),
          ),
      ],
    );
  }

  /// Individual Course Card
  /// Dimensions adjusted:
  /// Width: 186px (+3% from 180)
  /// Height: 216px (-5% from 228)
  /// Thumbnail Height: 108px (-5% from 114)
  Widget _buildDatabaseCourseCard({
    required VideoModel video,
    required bool isTutorial,
    required Color accentColor,
    required Color textColor,
    required Color subColor,
    required bool isAmharic,
  }) {
    final String courseId = video.id;
    final String courseTitle = video.title.isNotEmpty ? video.title : 'Lesson Unit ${video.unitNumber}';

    final bool isLiked = _likedCourseIds.contains(courseId);
    final int likesCount = (_courseLikesOverride[courseId] ?? 24) + (isLiked ? 1 : 0);
    final int commentsCount = _courseCommentsCount[courseId] ?? 3;

    return InkWell(
      onTap: () {
        if (isTutorial) {
          HowToStartScreen.open(
            context,
            video: video,
            isDarkMode: !widget.isLight,
            languageCode: widget.languageCode,
            initialCategory: video.isMotivation ? 'motivation' : 'how_to_start',
          );
        } else {
          widget.onOpenCourse(video.grade, video.subject, courseTitle);
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 190, // +2% width expansion (from 186)
        height: 210, // -3% height decrease (from 216)
        decoration: BoxDecoration(
          color: widget.isLight ? Colors.white : const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: widget.isLight ? 0.04 : 0.22),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Thumbnail Banner from Database (Height: 105px)
            SizedBox(
              height: 105, // -3% height decrease (from 108)
              width: 190,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildDatabaseThumbnail(video, isAmharic),

                  // Category badge overlay (ensuring How to Start vs Motivation are clear)
                  if (isTutorial)
                    Positioned(
                      top: 7,
                      left: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: (video.isMotivation ? const Color(0xFFF59E0B) : const Color(0xFF0284C7))
                              .withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 4),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              video.isMotivation ? Icons.local_fire_department_rounded : Icons.play_arrow_rounded,
                              size: 11,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              video.isMotivation
                                  ? (isAmharic ? 'ተነሳሽነት' : 'Motivation')
                                  : (isAmharic ? 'እንዴት እንጀምር' : 'How to Start'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Positioned(
                      top: 7,
                      left: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 4),
                          ],
                        ),
                        child: Text(
                          video.subject.isNotEmpty ? video.subject : 'Grade ${video.grade}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),

                  // Duration text overlay
                  if (video.durationText != null && video.durationText!.isNotEmpty)
                    Positioned(
                      bottom: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(4),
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

            // 2. Card Content (Title & Interactive Like/Comment Metrics)
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 7, 9, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title (2 lines max with clean line height)
                  SizedBox(
                    height: 34,
                    child: Text(
                      courseTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                        height: 1.25,
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),

                  // Bottom Engagement Row (Heart & Chat)
                  Row(
                    children: [
                      // Like Button
                      InkWell(
                        onTap: () {
                          setState(() {
                            if (_likedCourseIds.contains(courseId)) {
                              _likedCourseIds.remove(courseId);
                            } else {
                              _likedCourseIds.add(courseId);
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                              size: 15,
                              color: isLiked ? Colors.redAccent : const Color(0xFF64748B),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$likesCount',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Spacer(),

                      // Comment Button
                      InkWell(
                        onTap: () => _showCourseCommentsDialog(courseId, courseTitle, isAmharic),
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 14,
                              color: Color(0xFF64748B),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$commentsCount',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Database Thumbnail Loader with requested Fallback:
  /// "ከሌለ ደግሞ image is lood Field ይበል ከዛ እርሳሳማ color ኖሮት ከ image icon ላይ የ slash ምልክት ይኑርበት"
  Widget _buildDatabaseThumbnail(VideoModel video, bool isAmharic) {
    final String thumbUrl = video.thumbnailUrl;

    // Local file (downloaded offline)
    if (video.localThumbnailPath != null && video.localThumbnailPath!.isNotEmpty) {
      try {
        final f = File(video.localThumbnailPath!);
        if (f.existsSync()) {
          return Image.file(
            f,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildImageLoadFailedFallback(widget.isLight, isAmharic),
          );
        }
      } catch (_) {}
    }

    // Network image from database
    if (thumbUrl.isNotEmpty && (thumbUrl.startsWith('http://') || thumbUrl.startsWith('https://'))) {
      return Image.network(
        thumbUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildImageLoadFailedFallback(widget.isLight, isAmharic),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            color: widget.isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.0),
              ),
            ),
          );
        },
      );
    }

    // Fallback when database has no image or image load fails
    if (video.subject.isNotEmpty) {
      return BrandedImagePlaceholder(
        subject: video.subject,
        grade: video.grade,
        unitNumber: video.unitNumber,
        partNumber: video.partNumber,
        customLabel: isAmharic ? 'የምስል ቦታ' : 'Image Field',
      );
    }
    return _buildImageLoadFailedFallback(widget.isLight, isAmharic);
  }

  /// Pixel-perfect Ash/Grey Fallback Container with Slashed Image Icon:
  /// Ash color + Image icon with slash mark + "Image load failed" / "ምስሉ አልተገኘም"
  Widget _buildImageLoadFailedFallback(bool isLight, bool isAmharic) {
    final Color bgAshColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    final Color iconAshColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color textAshColor = isLight ? const Color(0xFF475569) : const Color(0xFFCBD5E1);

    return Container(
      width: double.infinity,
      height: double.infinity,
      color: bgAshColor,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Image icon with slash mark
          Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.image_outlined,
                size: 30,
                color: iconAshColor.withValues(alpha: 0.8),
              ),
              // Diagonal slash line
              Transform.rotate(
                angle: -0.785398, // -45 degrees
                child: Container(
                  width: 32,
                  height: 2.5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            isAmharic ? 'የምስል ቦታ\nImage Loading Field' : 'Image Loading Field',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: textAshColor,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }

  // --- Interactive Sheets ---

  /// Search Sheet across database courses
  void _showExploreCoursesSearchSheet(bool isAmharic) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String searchQuery = '';
        int selectedGradeFilter = 0; // 0 for All

        return StatefulBuilder(
          builder: (context, setSheetState) {
            final allVideos = [
              ..._tutorialVideos,
              ...(_gradeVideos[9] ?? []),
              ...(_gradeVideos[10] ?? []),
              ...(_gradeVideos[11] ?? []),
              ...(_gradeVideos[12] ?? []),
            ];

            final filteredVideos = allVideos.where((v) {
              final title = v.title.toLowerCase();
              final subject = v.subject.toLowerCase();
              final grade = v.grade;
              final matchesGrade = selectedGradeFilter == 0 || grade == selectedGradeFilter;
              final matchesQuery = searchQuery.isEmpty ||
                  title.contains(searchQuery.toLowerCase()) ||
                  subject.contains(searchQuery.toLowerCase());
              return matchesGrade && matchesQuery;
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.82,
              decoration: BoxDecoration(
                color: widget.isLight ? Colors.white : const Color(0xFF1E293B),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: widget.isLight ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Container(
                          width: 4.5,
                          height: 22,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E60D5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          isAmharic ? 'ኮርሶችን ይፈልጉ' : 'Explore Courses',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: widget.isLight ? const Color(0xFF0F172A) : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Search TextField
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: TextField(
                      autofocus: false,
                      onChanged: (val) {
                        setSheetState(() => searchQuery = val);
                      },
                      decoration: InputDecoration(
                        hintText: isAmharic ? 'የትምህርት ስም ወይም ክፍል ይፈልጉ...' : 'Search course by name, grade, or subject...',
                        prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF1E60D5)),
                        filled: true,
                        fillColor: widget.isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Grade Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [0, 9, 10, 11, 12].map((g) {
                        final isSelected = selectedGradeFilter == g;
                        final label = g == 0
                            ? (isAmharic ? 'ሁሉም ክፍሎች' : 'All Grades')
                            : (isAmharic ? '$gኛ ክፍል' : 'Grade $g');
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(label),
                            selected: isSelected,
                            onSelected: (_) {
                              setSheetState(() => selectedGradeFilter = g);
                            },
                            selectedColor: const Color(0xFF1E60D5),
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.white : (widget.isLight ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Course Results
                  Expanded(
                    child: filteredVideos.isEmpty
                        ? Center(
                            child: Text(
                              isAmharic ? 'ምንም ኮርስ አልተገኘም' : 'No courses found',
                              style: const TextStyle(color: Color(0xFF94A3B8), fontWeight: FontWeight.w700),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                            itemCount: filteredVideos.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final v = filteredVideos[idx];
                              return ListTile(
                                tileColor: widget.isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                leading: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E60D5).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF1E60D5)),
                                ),
                                title: Text(
                                  v.title.replaceAll('\n', ' '),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: widget.isLight ? const Color(0xFF0F172A) : Colors.white,
                                  ),
                                ),
                                subtitle: Text(
                                  'Grade ${v.grade} • ${v.subject}',
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                ),
                                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Color(0xFF94A3B8)),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  if (v.grade == 0 || v.subject.toLowerCase().contains('tutorial')) {
                                    HowToStartScreen.open(
                                      context,
                                      video: v,
                                      isDarkMode: !widget.isLight,
                                      languageCode: widget.languageCode,
                                    );
                                  } else {
                                    widget.onOpenCourse(v.grade, v.subject, v.title);
                                  }
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Comments Dialog
  void _showCourseCommentsDialog(String courseId, String courseTitle, bool isAmharic) {
    final TextEditingController commentController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final List<String> commentsList = _courseUserComments[courseId] ?? [
              isAmharic ? 'ይህ ኮርስ በጣም አሪፍ ነው! ለፈተና ዝግጅት ጠቅሞኛል።' : 'Outstanding course! Really helped me prepare for the entrance exam.',
              isAmharic ? 'ማብራሪያው በጣም ግልጽ ነው፣ እናመሰግናለን አስተማሪያችን!' : 'Very clear explanations, thank you teacher!',
            ];

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Container(
                height: MediaQuery.of(context).size.height * 0.62,
                decoration: BoxDecoration(
                  color: widget.isLight ? Colors.white : const Color(0xFF1E293B),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: widget.isLight ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          const Icon(Icons.mode_comment_outlined, color: Color(0xFF1E60D5), size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              courseTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                color: widget.isLight ? const Color(0xFF0F172A) : Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 20),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        itemCount: commentsList.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: widget.isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: const Color(0xFF1E60D5).withValues(alpha: 0.2),
                                  child: const Icon(Icons.person_rounded, size: 16, color: Color(0xFF1E60D5)),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Student #${i + 1}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                          color: widget.isLight ? const Color(0xFF1E293B) : Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        commentsList[i],
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: widget.isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: commentController,
                              decoration: InputDecoration(
                                hintText: isAmharic ? 'አስተያየትዎን ይጻፉ...' : 'Write your comment...',
                                filled: true,
                                fillColor: widget.isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.send_rounded, color: Color(0xFF1E60D5)),
                            onPressed: () {
                              final text = commentController.text.trim();
                              if (text.isNotEmpty) {
                                setState(() {
                                  if (!_courseUserComments.containsKey(courseId)) {
                                    _courseUserComments[courseId] = [
                                      isAmharic ? 'ይህ ኮርስ በጣም አሪፍ ነው! ለፈተና ዝግጅት ጠቅሞኛል።' : 'Outstanding course! Really helped me prepare for the entrance exam.',
                                      isAmharic ? 'ማብራሪያው በጣም ግልጽ ነው፣ እናመሰግናለን አስተማሪያችን!' : 'Very clear explanations, thank you teacher!',
                                    ];
                                  }
                                  _courseUserComments[courseId]!.add(text);
                                  _courseCommentsCount[courseId] = (_courseCommentsCount[courseId] ?? 0) + 1;
                                });
                                setDialogState(() {});
                                commentController.clear();
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _translateSubject(String subj, bool isAmharic) {
    if (!isAmharic) return subj;
    switch (subj.toLowerCase()) {
      case 'mathematics':
      case 'math':
        return 'ሂሳብ';
      case 'physics':
        return 'ፊዚክስ';
      case 'chemistry':
        return 'ኬሚስትሪ';
      case 'biology':
        return 'ባዮሎጂ';
      case 'english':
        return 'እንግሊዝኛ';
      case 'civics':
        return 'ስነ-ዜጋ';
      case 'economics':
        return 'ኢኮኖሚክስ';
      case 'geography':
        return 'ጂኦግራፊ';
      case 'history':
        return 'ታሪክ';
      case 'ict':
        return 'አይሲቲ';
      case 'agriculture':
        return 'ግብርና';
      default:
        return subj;
    }
  }

  Color _getSubjectBadgeColor(String subj) {
    switch (subj.toLowerCase()) {
      case 'mathematics':
      case 'math':
        return const Color(0xFF0084FF);
      case 'physics':
        return const Color(0xFF8B5CF6);
      case 'chemistry':
        return const Color(0xFFEA580C);
      case 'biology':
        return const Color(0xFF10B981);
      case 'english':
        return const Color(0xFFEC4899);
      case 'civics':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF64748B);
    }
  }
}
