import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/video_model.dart';
import '../services/video_service.dart';
import '../services/video_cache_service.dart';
import '../services/offline_manager.dart';
import '../screens/app_tutorials_screen.dart';
import '../screens/how_to_start_screen.dart';
import '../screens/video_subject_selection_screen.dart';

/// Database-driven Video Courses Page matching the user's uploaded screenshot:
/// 1. Top bar: [Blue accent pill] Explore Courses >
/// 2. "New Courses" section with "See All" and horizontal card scrolling from `app_tutorials`
/// 3. "Grade 9", "Grade 10", "Grade 11", "Grade 12" sections scrolling horizontally ("grade subject ወደ ጎን ይዘርጉ")
/// 4. Card layout: 16:9 cover image + Course/Subject Title + Bottom row with `♡ 0` and `💬 0`
/// 5. Offline Fallback: "Image Loading Field" title with prominent Subject (Physics, Chemistry, Math, etc.) & Grade!
/// 6. Primary database source is `app_tutorials`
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

  /// Fetches all course and tutorial videos primarily from `app_tutorials` table
  Future<void> _fetchDatabaseData() async {
    // 1. Fast zero-latency load from local persistent cache
    try {
      final cachedTutorials = await VideoCacheService().getCachedTutorialVideos();
      final cachedG9 = await VideoCacheService().getCachedGradeVideos(9);
      final cachedG10 = await VideoCacheService().getCachedGradeVideos(10);
      final cachedG11 = await VideoCacheService().getCachedGradeVideos(11);
      final cachedG12 = await VideoCacheService().getCachedGradeVideos(12);

      if ((cachedTutorials.isNotEmpty || cachedG9.isNotEmpty || cachedG10.isNotEmpty) && mounted) {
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

    // 2. Query `app_tutorials` as primary database source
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

        // Persist to local cache for instant offline access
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

  void _navigateToGrade(int grade) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoSubjectSelectionScreen(
          grade: grade,
          isDarkMode: !widget.isLight,
          languageCode: widget.languageCode,
        ),
      ),
    );
  }

  void _showExploreCoursesBottomSheet() {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = widget.isLight;

    showModalBottomSheet(
      context: context,
      backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isAm ? 'የትምህርት ክፍሎች (Explore Grades)' : 'Explore Courses by Grade',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: isLight ? const Color(0xFF0F172A) : Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildGradeSheetItem(ctx, 9, const Color(0xFF0066FF), isAm),
                    const SizedBox(width: 10),
                    _buildGradeSheetItem(ctx, 10, const Color(0xFF10B981), isAm),
                    const SizedBox(width: 10),
                    _buildGradeSheetItem(ctx, 11, const Color(0xFFEA580C), isAm),
                    const SizedBox(width: 10),
                    _buildGradeSheetItem(ctx, 12, const Color(0xFF8B5CF6), isAm),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGradeSheetItem(BuildContext ctx, int grade, Color color, bool isAm) {
    return Expanded(
      child: InkWell(
        onTap: () {
          Navigator.pop(ctx);
          _navigateToGrade(grade);
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.3), width: 1.2),
          ),
          child: Column(
            children: [
              Text(
                '$grade',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isAm ? '$gradeኛ ክፍል' : 'Grade $grade',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Generates the standard Ethiopian curriculum subject cards for a grade
  /// when specific individual video rows are not yet populated from database
  List<VideoModel> _buildStandardGradeSubjects(int grade) {
    final List<Map<String, String>> templates = grade == 9
        ? [
            {'subject': 'Mathematics', 'title': 'Math - Algebra & Functions'},
            {'subject': 'Physics', 'title': 'Physics - Mechanics & Motion'},
            {'subject': 'Chemistry', 'title': 'Chemistry - Structure of Atom'},
            {'subject': 'Biology', 'title': 'Biology - Cell Biology & Systems'},
            {'subject': 'English', 'title': 'English - Reading & Grammar'},
            {'subject': 'Civics', 'title': 'Civics - Constitutional Principles'},
            {'subject': 'Geography', 'title': 'Geography - Physical Earth'},
            {'subject': 'History', 'title': 'History - Ancient Civilizations'},
            {'subject': 'ICT', 'title': 'ICT - Computer Hardware & Software'},
          ]
        : grade == 10
            ? [
                {'subject': 'Mathematics', 'title': 'Math - 11 Programs & Polynomials'},
                {'subject': 'Physics', 'title': 'Physics - Mechanics & Dynamics'},
                {'subject': 'Chemistry', 'title': 'Chemistry - Chemical Reactions'},
                {'subject': 'Biology', 'title': 'Biology - Human Biology & Health'},
                {'subject': 'English', 'title': 'English - Communication Skills'},
                {'subject': 'Civics', 'title': 'Civics - Rule of Law & Ethics'},
                {'subject': 'Geography', 'title': 'Geography - Population & Resources'},
                {'subject': 'History', 'title': 'History - Modern Global Events'},
                {'subject': 'ICT', 'title': 'ICT - Networking & Web Skills'},
              ]
            : grade == 11
                ? [
                    {'subject': 'Mathematics', 'title': 'Math - Vectors & Matrices'},
                    {'subject': 'Physics', 'title': 'Physics - Kinematics & Energy'},
                    {'subject': 'Chemistry', 'title': 'Chemistry - Atomic Theory & Bonding'},
                    {'subject': 'Biology', 'title': 'Biology - Genetics & Evolution'},
                    {'subject': 'Economics', 'title': 'Economics - Microeconomics'},
                    {'subject': 'Agriculture', 'title': 'Agriculture - Crop Management'},
                    {'subject': 'English', 'title': 'English - Advanced Composition'},
                    {'subject': 'Geography', 'title': 'Geography - Spatial Analysis'},
                    {'subject': 'History', 'title': 'History - Ethiopian Heritage'},
                    {'subject': 'ICT', 'title': 'ICT - Algorithms & Logic'},
                  ]
                : [
                    {'subject': 'Mathematics', 'title': 'Math - Calculus & Probability'},
                    {'subject': 'Physics', 'title': 'Physics - Electromagnetism & Modern'},
                    {'subject': 'Chemistry', 'title': 'Chemistry - Electrochemistry & Organic'},
                    {'subject': 'Biology', 'title': 'Biology - Ecology & Biotechnology'},
                    {'subject': 'Economics', 'title': 'Economics - Macroeconomics'},
                    {'subject': 'Agriculture', 'title': 'Agriculture - Animal Production'},
                    {'subject': 'English', 'title': 'English - National Exam Prep'},
                    {'subject': 'Geography', 'title': 'Geography - Ethiopian Development'},
                    {'subject': 'History', 'title': 'History - Contemporary Africa'},
                    {'subject': 'ICT', 'title': 'ICT - Database Management'},
                  ];

    return templates.map((t) {
      return VideoModel(
        id: 'curriculum_${grade}_${t['subject']}',
        grade: grade,
        subject: t['subject']!,
        unitNumber: 1,
        partNumber: 1,
        title: t['title']!,
        videoType: 'curriculum',
      );
    }).toList();
  }

  /// Default "New Courses" fallback items from `app_tutorials`
  List<VideoModel> _getDefaultNewCourses() {
    return [
      VideoModel(
        id: 'prep_batch_2',
        grade: 12,
        subject: 'Entrance Prep',
        unitNumber: 1,
        partNumber: 1,
        title: '10 Month Entrance Prep (Batch 2)',
        videoType: 'how_to_start',
        description: 'Comprehensive study programs, mock exams, and concept coaching.',
      ),
      VideoModel(
        id: 'prep_batch_1',
        grade: 12,
        subject: 'Entrance Prep',
        unitNumber: 1,
        partNumber: 1,
        title: '2019 Entrance Prep (Batch 1)',
        videoType: 'how_to_start',
        description: 'Special entrance exam coaching and practice sessions.',
      ),
      VideoModel(
        id: 'prep_grade_11_focus',
        grade: 11,
        subject: 'Remedial & Prep',
        unitNumber: 1,
        partNumber: 1,
        title: 'Grade 11 Intensive Concept Booster',
        videoType: 'motivation',
        description: 'Fast-track foundation review for Natural and Social sciences.',
      ),
    ];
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
      body: _isLoading &&
              _tutorialVideos.isEmpty &&
              _gradeVideos.values.every((list) => list.isEmpty)
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Color(0xFF0066FF),
                    ),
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
              color: const Color(0xFF0066FF),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // =========================================================
                    // 1. TOP BAR: [Blue Pill] Explore Courses            >
                    // Exactly matching Screenshot_20261013_012410.jpg
                    // =========================================================
                    _buildExploreCoursesTopBar(textColor, subColor, isAmharic),

                    const SizedBox(height: 8),

                    // =========================================================
                    // 2. "NEW COURSES" SECTION: Horizontal scrolling cards
                    // =========================================================
                    _buildNewCoursesSection(textColor, subColor, isAmharic),

                    const SizedBox(height: 16),

                    // =========================================================
                    // 3. "GRADE 9" SECTION: Horizontal subject cards
                    // =========================================================
                    _buildGradeHorizontalSection(
                      grade: 9,
                      textColor: textColor,
                      subColor: subColor,
                      isAmharic: isAmharic,
                    ),

                    const SizedBox(height: 16),

                    // =========================================================
                    // 4. "GRADE 10" SECTION: Horizontal subject cards
                    // =========================================================
                    _buildGradeHorizontalSection(
                      grade: 10,
                      textColor: textColor,
                      subColor: subColor,
                      isAmharic: isAmharic,
                    ),

                    const SizedBox(height: 16),

                    // =========================================================
                    // 5. "GRADE 11" SECTION: Horizontal subject cards
                    // =========================================================
                    _buildGradeHorizontalSection(
                      grade: 11,
                      textColor: textColor,
                      subColor: subColor,
                      isAmharic: isAmharic,
                    ),

                    const SizedBox(height: 16),

                    // =========================================================
                    // 6. "GRADE 12" SECTION: Horizontal subject cards
                    // =========================================================
                    _buildGradeHorizontalSection(
                      grade: 12,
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

  /// 1. Top Bar: [Blue Accent Pill] Explore Courses            >
  Widget _buildExploreCoursesTopBar(Color textColor, Color subColor, bool isAmharic) {
    final bool isLight = widget.isLight;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: InkWell(
        onTap: _showExploreCoursesBottomSheet,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isLight ? Colors.white : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.22),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              // Blue vertical accent pill
              Container(
                width: 4.5,
                height: 20,
                decoration: BoxDecoration(
                  color: const Color(0xFF0066FF),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isAmharic ? 'Explore Courses' : 'Explore Courses',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 15,
                color: Color(0xFF94A3B8),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 2. "New Courses" section with "See All" and horizontal card scrolling
  Widget _buildNewCoursesSection(Color textColor, Color subColor, bool isAmharic) {
    final items = _tutorialVideos.isNotEmpty ? _tutorialVideos : _getDefaultNewCourses();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Row: New Courses       See All
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isAmharic ? 'የመተግበሪያ አጠቃቀም (App Tutorials)' : 'App Tutorials & Guides',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                  letterSpacing: -0.2,
                ),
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
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    'See All',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0066FF),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Horizontal List of Cards
        SizedBox(
          height: 188,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final video = items[index];
              return _buildCourseCard(
                video: video,
                isTutorial: true,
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

  /// 3-6. Grade Sections: "Grade 9", "Grade 10", "Grade 11", "Grade 12"
  /// "grade subject ወደ ጎን ይዘርጊ" - horizontally scrolling cards for each grade
  Widget _buildGradeHorizontalSection({
    required int grade,
    required Color textColor,
    required Color subColor,
    required bool isAmharic,
  }) {
    final dbList = _gradeVideos[grade] ?? [];
    final items = dbList.isNotEmpty ? dbList : _buildStandardGradeSubjects(grade);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header: Grade 9 / Grade 10 / Grade 11 / Grade 12
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: InkWell(
            onTap: () => _navigateToGrade(grade),
            borderRadius: BorderRadius.circular(6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isAmharic ? '$gradeኛ ክፍል የትምህርት ቪዲዮዎች' : 'Grade $grade Lessons',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Horizontal List of Subject Cards
        SizedBox(
          height: 188,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final video = items[index];
              return _buildCourseCard(
                video: video,
                isTutorial: false,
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

  /// Individual Course / Subject Card matching Screenshot_20261013_012410.jpg
  /// - Cover image (16:9) with rounded corners
  /// - Course / Subject Title (bold, 2 lines)
  /// - Bottom row: `♡ 0` and `💬 0`
  Widget _buildCourseCard({
    required VideoModel video,
    required bool isTutorial,
    required Color textColor,
    required Color subColor,
    required bool isAmharic,
  }) {
    final String courseTitle = video.title.isNotEmpty
        ? video.title
        : (video.subject.isNotEmpty ? video.subject : 'Lesson Unit ${video.unitNumber}');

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
          widget.onOpenCourse(video.grade, video.subject, video.title);
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 178,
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
            // 1. Cover Image (16:9) with fallback "Image Loading Field"
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildDatabaseThumbnail(video, isAmharic),

                  // Duration badge if present
                  if (video.durationText != null && video.durationText!.isNotEmpty)
                    Positioned(
                      bottom: 5,
                      right: 5,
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

            // 2. Title (2 lines max, bold font, snug to thumbnail)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 5, 8, 2),
              child: SizedBox(
                height: 32,
                child: Text(
                  courseTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                    height: 1.2,
                  ),
                ),
              ),
            ),

            const Spacer(),

            // 3. Bottom Row: `♡ 0` and `💬 0`
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Like / Favorite counter: ♡ 0 (Tappable feedback)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.favorite_border_rounded,
                        size: 14,
                        color: subColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '0',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: subColor,
                        ),
                      ),
                    ],
                  ),

                  // Comment counter: 💬 0
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 13,
                        color: subColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '0',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: subColor,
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
  /// Auto-caches database thumbnails locally and displays custom cover when offline
  Widget _buildDatabaseThumbnail(VideoModel video, bool isAmharic) {
    return _AutoCachingThumbnail(
      video: video,
      isAmharic: isAmharic,
      isLight: widget.isLight,
    );
  }

  /// Subject cover theme color resolver
  static Color _getSubjectCoverColor(String subject) {
    final s = subject.toLowerCase();
    if (s.contains('math') || s.contains('ሂሳብ')) return const Color(0xFF2563EB);
    if (s.contains('phys') || s.contains('ፊዚክስ')) return const Color(0xFF0284C7);
    if (s.contains('chem') || s.contains('ኬሚስትሪ')) return const Color(0xFF10B981);
    if (s.contains('bio') || s.contains('ባዮሎጂ')) return const Color(0xFF059669);
    if (s.contains('eng') || s.contains('እንግሊዝኛ')) return const Color(0xFF8B5CF6);
    if (s.contains('econ') || s.contains('ኢኮኖሚክስ')) return const Color(0xFFEA580C);
    if (s.contains('geo') || s.contains('ጂኦግራፊ')) return const Color(0xFFD97706);
    if (s.contains('hist') || s.contains('ታሪክ')) return const Color(0xFFB45309);
    if (s.contains('it') || s.contains('አይቲ')) return const Color(0xFF4F46E5);
    return const Color(0xFF0066FF);
  }

  /// Custom Educational Cover Card when offline without thumbnail:
  /// Exactly satisfies: "internet connection ከሌለ image is looking field ብለህ title አርግበት ስለሚታወቅ physics chemistry grade title ይታወቅ የለ እሱን አርግበት"
  static Widget _buildCustomOfflineCover(VideoModel video, bool isAmharic) {
    final String subjectRaw = video.subject.isNotEmpty
        ? video.subject
        : (video.title.isNotEmpty ? video.title : 'CURRICULUM');
    final String capSubject = subjectRaw.toUpperCase();
    final Color primaryColor = _getSubjectCoverColor(subjectRaw);

    final String gradeLabel = video.grade > 0
        ? (isAmharic ? '${video.grade}ኛ ክፍል' : 'GRADE ${video.grade}')
        : '';

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            primaryColor,
            primaryColor.withValues(alpha: 0.85),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Background stylized subject watermark
          Positioned(
            right: -6,
            bottom: -6,
            child: Opacity(
              opacity: 0.16,
              child: Text(
                capSubject.length > 8 ? capSubject.substring(0, 8) : capSubject,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: -1.0,
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Top Badge: "Image Loading Field" / "የምስል ቦታ • Image Loading Field"
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.3),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.image_outlined,
                      size: 11,
                      color: Color(0xFF38BDF8),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Loading is Field',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),

              // Bottom Info: Prominent Subject (e.g. Physics, Chemistry, Math) & Grade
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (gradeLabel.isNotEmpty)
                    Text(
                      gradeLabel,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF38BDF8),
                        letterSpacing: 0.5,
                      ),
                    ),
                  const SizedBox(height: 1),
                  Text(
                    capSubject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 0.5,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Auto-caching thumbnail loader for smooth offline experience
class _AutoCachingThumbnail extends StatefulWidget {
  final VideoModel video;
  final bool isAmharic;
  final bool isLight;

  const _AutoCachingThumbnail({
    required this.video,
    required this.isAmharic,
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

  void _resolveAndCacheThumbnail() async {
    final video = widget.video;
    // 1. Check local file path if already downloaded
    if (video.localThumbnailPath != null && video.localThumbnailPath!.isNotEmpty) {
      final f = File(video.localThumbnailPath!);
      if (f.existsSync()) {
        if (mounted) setState(() => _localThumbnailPath = f.path);
        return;
      }
    }

    final String url = video.thumbnailUrl;
    if (url.isEmpty || !url.startsWith('http')) return;

    // 2. Auto-cache image asynchronously from database
    final cached = await OfflineManager.getCachedImagePath(url);
    if (cached != null && mounted) {
      setState(() => _localThumbnailPath = cached);
    }
  }

  @override
  Widget build(BuildContext context) {
    final video = widget.video;
    final isAmharic = widget.isAmharic;

    // 1. If downloaded / cached locally, load from disk
    if (_localThumbnailPath != null && File(_localThumbnailPath!).existsSync()) {
      return Image.file(
        File(_localThumbnailPath!),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            _VideoCoursesCatalogTabState._buildCustomOfflineCover(video, isAmharic),
      );
    }

    // 2. If online and URL available, load network image and trigger auto-cache
    final String thumbUrl = video.thumbnailUrl;
    if (thumbUrl.isNotEmpty &&
        (thumbUrl.startsWith('http://') || thumbUrl.startsWith('https://'))) {
      return Image.network(
        thumbUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            _VideoCoursesCatalogTabState._buildCustomOfflineCover(video, isAmharic),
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
                  color: Color(0xFF0066FF),
                ),
              ),
            ),
          );
        },
      );
    }

    // 3. Fallback when offline or missing thumbnail in database
    return _VideoCoursesCatalogTabState._buildCustomOfflineCover(video, isAmharic);
  }
}
