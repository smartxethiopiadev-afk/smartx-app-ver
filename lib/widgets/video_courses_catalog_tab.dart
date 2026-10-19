import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/download_service.dart';
import '../models/video_model.dart';
import '../services/video_service.dart';
import '../services/video_cache_service.dart';
import '../services/offline_manager.dart';
import '../screens/app_tutorials_screen.dart';
import '../screens/how_to_start_screen.dart';
import '../screens/video_subject_selection_screen.dart';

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
  int _selectedGrade = 9;
  List<VideoModel> _tutorialVideos = [];
  Map<int, List<VideoModel>> _gradeVideos = {9: [], 10: [], 11: [], 12: []};
  final Set<String> _downloadingIds = {};
  final Set<String> _downloadedIds = {};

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
                    const SizedBox(height: 8),

                    // =========================================================
                    // 1. MODERN GRADE SWITCHER (Grades 9 - 12)
                    // =========================================================
                    _buildGradeSwitcher(textColor, subColor, isAmharic),

                    const SizedBox(height: 14),

                    // =========================================================
                    // 2. SELECTED GRADE CURRICULUM SUBJECTS (Horizontal / Cards)
                    // =========================================================
                    _buildSelectedGradeSubjects(textColor, subColor, isAmharic),

                    const SizedBox(height: 20),

                    // =========================================================
                    // 3. TUTORIALS & STARTER GUIDES (from `app_tutorials`)
                    // =========================================================
                    _buildTutorialsAndGuidesSection(textColor, subColor, isAmharic),

                    const SizedBox(height: 48),
                  ],
                ),
              ),
            ),
    );
  }

  /// 1. Grade Switcher Bar: [Grade 9] [Grade 10] [Grade 11] [Grade 12]
  Widget _buildGradeSwitcher(Color textColor, Color subColor, bool isAmharic) {
    final grades = [9, 10, 11, 12];
    final bool isLight = widget.isLight;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isAmharic ? 'የትምህርት ክፍሎች (Select Grade)' : 'Curriculum by Grade',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                  letterSpacing: -0.2,
                ),
              ),
              InkWell(
                onTap: () => _navigateToGrade(_selectedGrade),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isAmharic ? 'ሁሉንም እይ' : 'See All',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF2563EB),
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Color(0xFF2563EB)),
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
                final bool isSelected = _selectedGrade == g;
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: InkWell(
                    onTap: () {
                      setState(() => _selectedGrade = g);
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF2563EB)
                            : (isLight ? Colors.white : const Color(0xFF1E293B)),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF2563EB)
                              : (isLight ? const Color(0xFFCBD5E1) : const Color(0xFF334155)),
                          width: 1.0,
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF2563EB).withValues(alpha: 0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.school_rounded,
                            size: 15,
                            color: isSelected ? Colors.white : const Color(0xFF2563EB),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isAmharic ? '$gኛ ክፍል' : 'Grade $g',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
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
          ),
        ],
      ),
    );
  }

  /// 2. Selected Grade Curriculum Subjects (Subject Cards with instant navigation)
  Widget _buildSelectedGradeSubjects(Color textColor, Color subColor, bool isAmharic) {
    final dbList = _gradeVideos[_selectedGrade] ?? [];
    final items = dbList.isNotEmpty ? dbList : _buildStandardGradeSubjects(_selectedGrade);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isAmharic ? '$_selectedGradeኛ ክፍል የትምህርት አይነቶች (Subjects)' : 'Grade $_selectedGrade Subjects',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),

        // Horizontal List of Subject Cards
        SizedBox(
          height: 195,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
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

  /// 3. App Tutorials & Guides Section (from `app_tutorials` table)
  Widget _buildTutorialsAndGuidesSection(Color textColor, Color subColor, bool isAmharic) {
    final items = _tutorialVideos.isNotEmpty ? _tutorialVideos : _getDefaultNewCourses();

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
                    isAmharic ? 'የመተግበሪያ መመሪያዎች (App Tutorials)' : 'App Tutorials & Guides',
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
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    isAmharic ? 'ሁሉንም' : 'See All',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Horizontal List of Tutorial Cards
        SizedBox(
          height: 200,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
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

  /// Modern Course / Subject Card:
  /// - 16:9 Thumbnail (with duration)
  /// - If missing thumbnail in database: white box with subject title, play badge & status
  /// - If thumbnail cover exists: shows thumbnail with duration badge + "Offline Download" button
  /// - Zero fake likes/comments!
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

    final bool isDownloaded = _downloadedIds.contains(video.id) || video.isOfflineDownloaded;
    final bool isDownloading = _downloadingIds.contains(video.id);

    final bool hasValidCover = video.thumbnailUrl.isNotEmpty &&
        (video.thumbnailUrl.startsWith('http://') || video.thumbnailUrl.startsWith('https://'));

    return Container(
      width: 182,
      decoration: BoxDecoration(
        color: widget.isLight ? Colors.white : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: widget.isLight ? 0.04 : 0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Cover Image (16:9) with fallback
          InkWell(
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
            child: AspectRatio(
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
                          color: Colors.black.withValues(alpha: 0.78),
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
          ),

          // 2. Title (Snug to thumbnail, clean bold font)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 2),
            child: Text(
              courseTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: textColor,
                height: 1.25,
              ),
            ),
          ),

          const Spacer(),

          // 3. Action Row: "offline download" button when cover is present, or Watch button
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              children: [
                // Download button if thumbnail is present and video URL available
                if (hasValidCover && (video.videoUrl?.isNotEmpty ?? false))
                  Expanded(
                    child: InkWell(
                      onTap: isDownloading
                          ? null
                          : () async {
                              setState(() => _downloadingIds.add(video.id));
                              try {
                                await DownloadService.downloadVideo(video: video);
                                if (mounted) {
                                  setState(() {
                                    _downloadingIds.remove(video.id);
                                    _downloadedIds.add(video.id);
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        isAmharic
                                            ? 'ቪዲዮው ወደ Offline ተጭኗል!'
                                            : 'Video downloaded offline!',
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
                            },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
                        decoration: BoxDecoration(
                          color: isDownloaded
                              ? const Color(0xFFECFDF5)
                              : (widget.isLight ? const Color(0xFFEFF6FF) : const Color(0xFF1E293B)),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isDownloaded
                                ? const Color(0xFF10B981)
                                : const Color(0xFF2563EB).withValues(alpha: 0.3),
                            width: 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isDownloaded
                                  ? Icons.check_circle_rounded
                                  : (isDownloading ? Icons.sync_rounded : Icons.download_rounded),
                              size: 13,
                              color: isDownloaded
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFF2563EB),
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                isDownloaded
                                    ? (isAmharic ? 'Offline ወርዷል' : 'Offline Saved')
                                    : (isDownloading
                                        ? '...'
                                        : (isAmharic ? 'Offline አውርድ' : 'Offline Download')),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: isDownloaded
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF2563EB),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: InkWell(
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
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.play_arrow_rounded, size: 14, color: Colors.white),
                            const SizedBox(width: 3),
                            Text(
                              isAmharic ? 'ይመልከቱ' : 'Watch',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                if (hasValidCover && (video.videoUrl?.isNotEmpty ?? false)) ...[
                  const SizedBox(width: 6),
                  InkWell(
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
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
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

  /// Custom Educational Cover Card when offline without thumbnail:
  /// Crisp white box displaying subject title, play icon badge, and "Image Loading Failed"
  /// Exactly satisfies: "በ data base ላይ video ከሌለ box ላይ ነጭ ሆኖ image looding field ይበለው"
  static Widget _buildCustomOfflineCover(VideoModel video, bool isAmharic) {
    final String subjectRaw = video.subject.isNotEmpty
        ? video.subject
        : (video.title.isNotEmpty ? video.title : 'Curriculum');
    final String capSubject = subjectRaw.toUpperCase();

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.smart_display_rounded,
                size: 20,
                color: Color(0xFF2563EB),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              capSubject,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF0F172A),
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              isAmharic ? 'ምስል ማምጣት አልተቻለም (Image Loading Field)' : 'Image Loading Field',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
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
