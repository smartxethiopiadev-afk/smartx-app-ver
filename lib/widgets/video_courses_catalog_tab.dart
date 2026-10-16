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
import '../screens/video_lesson_screen.dart';

/// Database-driven Video Courses Page matching user's exact requirements:
/// 1. Card dimensions: Height reduced by 10% (189px, thumbnail 95px), Width increased by 8% (206px)
/// 2. Removed all fake/sample likes, favorites, comments counters
/// 3. Explore Grade cards directly open the Grade's subject selection page without any popup
/// 4. Offline state shows clean "Check your internet connection" box
/// 5. High-speed local cache for instant offline access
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

  @override
  Widget build(BuildContext context) {
    final bool isAmharic = widget.languageCode == 'am';
    final Color textColor =
        widget.isLight ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color subColor =
        widget.isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    final bool allEmpty = _tutorialVideos.isEmpty &&
        _gradeVideos.values.every((list) => list.isEmpty);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _isLoading && allEmpty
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
                    // 1. TOP EXPLORE GRADES STRIP (WITH BEAUTIFUL BACKGROUND GRADIENT BANNER & GRADE 9-12)
                    _buildExploreGradesDirectStrip(textColor, subColor, isAmharic),

                    const SizedBox(height: 6),

                    // 2. SUBJECT FILTER BAR
                    _buildSubjectFilterBar(textColor, subColor, isAmharic),

                    const SizedBox(height: 6),

                    // 3. "NEW COURSES / TUTORIALS" SECTION: Strictly from database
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

  /// 1. Top Explore Grades Direct Strip - Styled with a beautiful background color/gradient banner & Grade 9 - 12
  Widget _buildExploreGradesDirectStrip(Color textColor, Color subColor, bool isAmharic) {
    final bool isLight = widget.isLight;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isLight
              ? const [Color(0xFF0D2353), Color(0xFF163B82), Color(0xFF1E40AF)]
              : const [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF1E3A8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0D2353).withValues(alpha: isLight ? 0.22 : 0.45),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
        border: Border.all(
          color: Colors.white.withValues(alpha: isLight ? 0.14 : 0.08),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.explore_rounded,
                      color: Color(0xFF38BDF8),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAmharic ? 'ክፍልዎን ይምረጡ (Explore Grades)' : 'Explore Grades',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        isAmharic ? 'የስርዓተ ትምህርት የቪዲዮ ክፍሎች' : 'Official curriculum video lessons',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.0),
                ),
                child: const Text(
                  '9 - 12',
                  style: TextStyle(
                    color: Color(0xFF38BDF8),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 4 Direct Grade Cards: Grade 9, 10, 11, 12
          Row(
            children: [
              _buildGradeQuickCard(9, const Color(0xFF38BDF8), isAmharic),
              const SizedBox(width: 8),
              _buildGradeQuickCard(10, const Color(0xFF10B981), isAmharic),
              const SizedBox(width: 8),
              _buildGradeQuickCard(11, const Color(0xFFF59E0B), isAmharic),
              const SizedBox(width: 8),
              _buildGradeQuickCard(12, const Color(0xFFA855F7), isAmharic),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGradeQuickCard(int grade, Color color, bool isAmharic) {
    return Expanded(
      child: InkWell(
        onTap: () => _navigateToGrade(grade),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: color.withValues(alpha: 0.55),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.15),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 1.2),
                ),
                child: Center(
                  child: Text(
                    '$grade',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                isAmharic ? '$gradeኛ ክፍል' : 'Grade $grade',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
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

  /// 3. "New Courses" Section strictly from database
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

        // Subcategory Chips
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

        // Carousel of Tutorial Cards or Clean Offline Box
        if (tutorials.isEmpty)
          _buildOfflineBox(isAmharic, textColor, subColor)
        else
          SizedBox(
            height: 212,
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
              InkWell(
                onTap: () => _navigateToGrade(grade),
                borderRadius: BorderRadius.circular(6),
                child: Row(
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
              ),
              InkWell(
                onTap: () => _navigateToGrade(grade),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isAmharic ? 'ክፍሉን ክፈት' : 'View Grade',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.arrow_forward_ios_rounded, size: 12, color: accentColor),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Carousel of Grade Video Cards or Clean Offline Box
        if (videos.isEmpty)
          _buildOfflineBox(isAmharic, textColor, subColor)
        else
          SizedBox(
            height: 212,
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
  /// Width: 206px (+8% from 190)
  /// Total Height: 189px (-10% from 210)
  /// Thumbnail Height: 95px (-10% from 105)
  /// Clean, strictly NO fake likes or fake comments!
  Widget _buildDatabaseCourseCard({
    required VideoModel video,
    required bool isTutorial,
    required Color accentColor,
    required Color textColor,
    required Color subColor,
    required bool isAmharic,
  }) {
    final String courseTitle = video.title.isNotEmpty ? video.title : 'Lesson Unit ${video.unitNumber}';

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
          VideoLessonScreen.openVideo(
            context,
            video: video,
            isDarkMode: !widget.isLight,
            languageCode: widget.languageCode,
          );
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 206,
        height: 200, // Height reduced by 3% from 207 (from bottom to top)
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
            // 1. Clean 16:9 YouTube Cover Page Thumbnail from Database
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildDatabaseThumbnail(video, isAmharic),

                  // Duration text overlay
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

            // 2. Card Content (Title & Unit/Part Pill - watch icon removed so thumbnail/info are clear)
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title (2 lines max)
                  SizedBox(
                    height: 32,
                    child: Text(
                      courseTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                        height: 1.25,
                      ),
                    ),
                  ),

                  const SizedBox(height: 5),

                  // Bottom Info Row: Unit/Part Chip (Watch button removed for clean thumbnail & layout)
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          video.partNumber > 0
                              ? (isAmharic ? 'ክፍል ${video.partNumber}' : 'Part ${video.partNumber}')
                              : (isAmharic ? 'ምዕራፍ ${video.unitNumber}' : 'Unit ${video.unitNumber}'),
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: accentColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (video.subject.isNotEmpty)
                        Expanded(
                          child: Text(
                            video.subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: subColor,
                            ),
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
  /// Auto-caches database thumbnails locally and displays custom capitalized cover when offline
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
    return const Color(0xFF1E3A8A);
  }

  /// Custom Educational Cover Card when offline without thumbnail:
  /// Shows Subject in CAPITAL letters covering the box, Grade & Part only, and database Unit title.
  /// Zero watch icon overlay so the cover is 100% unobstructed and clear.
  static Widget _buildCustomOfflineCover(VideoModel video, bool isAmharic) {
    final String subjectRaw = video.subject.isNotEmpty ? video.subject : 'CURRICULUM';
    final String capSubject = subjectRaw.toUpperCase();
    final Color primaryColor = _getSubjectCoverColor(subjectRaw);

    // Database title: Grade & Part only
    final String gradePart = video.partNumber > 0
        ? (isAmharic ? 'ክፍል ${video.grade} • ክፍል ${video.partNumber}' : 'GRADE ${video.grade} • PART ${video.partNumber}')
        : (isAmharic ? 'ክፍል ${video.grade}' : 'GRADE ${video.grade}');

    // Database Unit title
    final String unitTitle = video.title.isNotEmpty
        ? video.title
        : (video.unitNumber > 0
            ? (isAmharic ? 'ምዕራፍ ${video.unitNumber}' : 'Unit ${video.unitNumber}')
            : (isAmharic ? 'የትምህርት ክፍል' : 'Curriculum Lesson'));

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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Background stylized subject watermark covering the box
          Positioned(
            right: -6,
            bottom: -6,
            child: Opacity(
              opacity: 0.18,
              child: Text(
                capSubject.length > 8 ? capSubject.substring(0, 8) : capSubject,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 32,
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
              // 1. Subject Name in BOLD CAPITAL letters covering the cover box
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.38),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.28),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  capSubject,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                    color: Colors.white,
                  ),
                ),
              ),

              // 2. Grade & Part only + Database Unit Title
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    gradePart,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF38BDF8),
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    unitTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.2,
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

  /// Pixel-perfect Ash/Grey Fallback Container with Slashed Image Icon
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
          Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.image_outlined,
                size: 28,
                color: iconAshColor.withValues(alpha: 0.8),
              ),
              Transform.rotate(
                angle: -0.785398, // -45 degrees
                child: Container(
                  width: 30,
                  height: 2.2,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isAmharic ? 'የምስል ቦታ\nImage Loading Field' : 'Image Loading Field',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: textAshColor,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }

  /// Clean Offline Box: "Check your internet connection" / "የኢንተርኔት ግንኙነትዎን ያረጋግጡ"
  Widget _buildOfflineBox(bool isAmharic, Color textColor, Color subColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        decoration: BoxDecoration(
          color: widget.isLight ? Colors.white : const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: widget.isLight ? 0.03 : 0.15),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_off_rounded,
                color: Color(0xFFEF4444),
                size: 26,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isAmharic ? 'የኢንተርኔት ግንኙነትዎን ያረጋግጡ' : 'Check your internet connection',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              isAmharic
                  ? 'ቪዲዮዎችን ከዳታቤዝ ለመጫን እባክዎ ኢንተርኔት ያብሩ'
                  : 'Connect to the internet to load video courses from database',
              style: TextStyle(fontSize: 11.5, color: subColor),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _fetchDatabaseData,
              icon: const Icon(Icons.refresh_rounded, size: 15),
              label: Text(
                isAmharic ? 'እንደገና ሞክር' : 'Retry',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1E60D5),
                side: const BorderSide(color: Color(0xFF1E60D5)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getSubjectBadgeColor(String subject) {
    switch (subject.toLowerCase()) {
      case 'mathematics':
        return const Color(0xFF2563EB);
      case 'physics':
        return const Color(0xFFDC2626);
      case 'chemistry':
        return const Color(0xFFEA580C);
      case 'biology':
        return const Color(0xFF16A34A);
      case 'civics':
        return const Color(0xFF0284C7);
      case 'english':
        return const Color(0xFF7C3AED);
      case 'economics':
        return const Color(0xFFD97706);
      case 'geography':
        return const Color(0xFF0D9488);
      case 'history':
        return const Color(0xFF9333EA);
      case 'ict':
        return const Color(0xFF0284C7);
      case 'agriculture':
        return const Color(0xFF059669);
      default:
        return const Color(0xFF1E60D5);
    }
  }

  String _translateSubject(String subject, bool isAmharic) {
    if (!isAmharic) return subject;
    switch (subject) {
      case 'Mathematics':
        return 'ሂሳብ';
      case 'Physics':
        return 'ፊዚክስ';
      case 'Chemistry':
        return 'ኬሚስትሪ';
      case 'Biology':
        return 'ስነ-ህይወት';
      case 'English':
        return 'እንግሊዝኛ';
      case 'Civics':
        return 'የዜግነት ትምህርት';
      case 'Economics':
        return 'ኢኮኖሚክስ';
      case 'Geography':
        return 'ጂኦግራፊ';
      case 'History':
        return 'ታሪክ';
      case 'ICT':
        return 'ኢንፎርሜሽን ቴክኖሎጂ (ICT)';
      case 'Agriculture':
        return 'ግብርና';
      default:
        return subject;
    }
  }
}

/// Auto-caching video thumbnail widget:
/// Automatically caches online thumbnails to disk so they display offline,
/// and falls back to custom capitalized subject cover when offline or missing.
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
                  color: Color(0xFF0284C7),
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

