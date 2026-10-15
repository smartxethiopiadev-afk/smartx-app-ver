import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/video_model.dart';
import '../services/video_service.dart';
import '../services/video_cache_service.dart';
import '../services/offline_manager.dart';
import '../screens/video_lesson_screen.dart';
import '../screens/how_to_start_screen.dart';
import '../screens/app_tutorials_screen.dart';

/// Database-driven Video Courses Page matching user's exact requirements:
/// 1. NO "no internet connection" screen or box - always shows interactive Grade & Subject cards
/// 2. Top Grade Selector boxes (Grade 9, 10, 11, 12)
/// 3. Clear section title and list of 10 Subjects with titles, icons, colors, and "Unit 1 Free" badge
/// 4. Tapping any subject directly opens the Unit Course Page matching the requested screenshot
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
  int _selectedGrade = 9;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  // Database-driven tutorial & featured videos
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
    _searchController.dispose();
    OfflineManager.removeListener(_onOfflineDataChanged);
    super.dispose();
  }

  void _onOfflineDataChanged() {
    if (mounted) {
      _fetchDatabaseData();
    }
  }

  Future<void> _fetchDatabaseData() async {
    // 1. Load from local cache for instant rendering
    try {
      final cachedTutorials = await VideoCacheService().getCachedTutorialVideos();
      final cachedG9 = await VideoCacheService().getCachedGradeVideos(9);
      final cachedG10 = await VideoCacheService().getCachedGradeVideos(10);
      final cachedG11 = await VideoCacheService().getCachedGradeVideos(11);
      final cachedG12 = await VideoCacheService().getCachedGradeVideos(12);

      if (mounted && (cachedTutorials.isNotEmpty || cachedG9.isNotEmpty || cachedG10.isNotEmpty)) {
        setState(() {
          if (cachedTutorials.isNotEmpty) _tutorialVideos = cachedTutorials;
          _gradeVideos = {
            9: cachedG9,
            10: cachedG10,
            11: cachedG11,
            12: cachedG12,
          };
        });
      }
    } catch (_) {}

    // 2. Fetch fresh updates from Supabase database
    try {
      final tutorials = await VideoService.fetchTutorialVideosList();
      final g9 = await VideoService.fetchVideos(grade: 9);
      final g10 = await VideoService.fetchVideos(grade: 10);
      final g11 = await VideoService.fetchVideos(grade: 11);
      final g12 = await VideoService.fetchVideos(grade: 12);

      if (mounted) {
        setState(() {
          _tutorialVideos = tutorials;
          _gradeVideos = {
            9: g9,
            10: g10,
            11: g11,
            12: g12,
          };
        });

        // Update persistent cache
        VideoCacheService().cacheTutorialVideos(tutorials);
        VideoCacheService().cacheGradeVideos(9, g9);
        VideoCacheService().cacheGradeVideos(10, g10);
        VideoCacheService().cacheGradeVideos(11, g11);
        VideoCacheService().cacheGradeVideos(12, g12);
      }
    } catch (e) {
      debugPrint('[VideoCoursesCatalogTab] sync notice: $e');
    }
  }

  List<Map<String, dynamic>> _get10Subjects(int grade) {
    final List<Map<String, dynamic>> list = [
      {
        'id': 'Mathematics',
        'en': 'Mathematics',
        'am': 'ሒሳብ (Mathematics)',
        'icon': Icons.calculate_rounded,
        'color': const Color(0xFF2563EB),
        'units': 9,
      },
      {
        'id': 'Physics',
        'en': 'Physics',
        'am': 'ፊዚክስ (Physics)',
        'icon': Icons.bolt_rounded,
        'color': const Color(0xFFDC2626),
        'units': 6,
      },
      {
        'id': 'Chemistry',
        'en': 'Chemistry',
        'am': 'ኬሚስትሪ (Chemistry)',
        'icon': Icons.science_rounded,
        'color': const Color(0xFFEA580C),
        'units': 6,
      },
      {
        'id': 'Biology',
        'en': 'Biology',
        'am': 'ስነ-ህይወት (Biology)',
        'icon': Icons.eco_rounded,
        'color': const Color(0xFF16A34A),
        'units': 6,
      },
      {
        'id': 'English',
        'en': 'English',
        'am': 'እንግሊዝኛ (English)',
        'icon': Icons.menu_book_rounded,
        'color': const Color(0xFF7C3AED),
        'units': 8,
      },
    ];

    if (grade == 9 || grade == 10) {
      list.addAll([
        {
          'id': 'Civics',
          'en': 'Civics',
          'am': 'የዜግነት ትምህርት (Civics)',
          'icon': Icons.account_balance_rounded,
          'color': const Color(0xFF0284C7),
          'units': 5,
        },
        {
          'id': 'Geography',
          'en': 'Geography',
          'am': 'ጂኦግራፊ (Geography)',
          'icon': Icons.public_rounded,
          'color': const Color(0xFF0D9488),
          'units': 6,
        },
        {
          'id': 'History',
          'en': 'History',
          'am': 'ታሪክ (History)',
          'icon': Icons.history_edu_rounded,
          'color': const Color(0xFF9333EA),
          'units': 6,
        },
        {
          'id': 'ICT',
          'en': 'ICT',
          'am': 'ኢንፎርሜሽን ቴክኖሎጂ (ICT)',
          'icon': Icons.devices_rounded,
          'color': const Color(0xFF0284C7),
          'units': 5,
        },
        {
          'id': 'Economics',
          'en': 'Economics',
          'am': 'ኢኮኖሚክስ (Economics)',
          'icon': Icons.trending_up_rounded,
          'color': const Color(0xFFD97706),
          'units': 6,
        },
      ]);
    } else {
      list.addAll([
        {
          'id': 'Agriculture',
          'en': 'Agriculture',
          'am': 'ግብርና (Agriculture)',
          'icon': Icons.agriculture_rounded,
          'color': const Color(0xFF059669),
          'units': 6,
        },
        {
          'id': 'Economics',
          'en': 'Economics',
          'am': 'ኢኮኖሚክስ (Economics)',
          'icon': Icons.trending_up_rounded,
          'color': const Color(0xFFD97706),
          'units': 6,
        },
        {
          'id': 'Geography',
          'en': 'Geography',
          'am': 'ጂኦግራፊ (Geography)',
          'icon': Icons.public_rounded,
          'color': const Color(0xFF0D9488),
          'units': 6,
        },
        {
          'id': 'History',
          'en': 'History',
          'am': 'ታሪክ (History)',
          'icon': Icons.history_edu_rounded,
          'color': const Color(0xFF9333EA),
          'units': 6,
        },
        {
          'id': 'ICT',
          'en': 'ICT',
          'am': 'ኢንፎርሜሽን ቴክኖሎጂ (ICT)',
          'icon': Icons.devices_rounded,
          'color': const Color(0xFF0284C7),
          'units': 5,
        },
      ]);
    }

    return list;
  }

  void _onOpenSubjectCourse(String subjectId, String displayTitle) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoLessonScreen(
          grade: _selectedGrade,
          subject: subjectId,
          unitNumber: 1,
          unitTitle: '$displayTitle • Full Video Course',
          isDarkMode: !widget.isLight,
          languageCode: widget.languageCode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final Color textColor = widget.isLight ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color subColor = widget.isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color cardBg = widget.isLight ? Colors.white : const Color(0xFF1E293B);
    final Color borderColor = widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    final subjects = _get10Subjects(_selectedGrade);
    final filtered = subjects.where((s) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return s['en'].toString().toLowerCase().contains(q) ||
          s['am'].toString().toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: _fetchDatabaseData,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. TOP GRADE SELECTOR BOXES (Grade 9, 10, 11, 12)
              _buildGradeSelectorBoxes(textColor, isAm),

              const SizedBox(height: 14),

              // 2. SEARCH BAR
              _buildSearchBar(cardBg, borderColor, textColor, subColor, isAm),

              const SizedBox(height: 16),

              // 3. SECTION TITLE: "Grade X - 10 Subjects • Unit 1 Free"
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 4,
                    height: 20,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E60D5),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAm
                              ? 'የ${_selectedGrade}ኛ ክፍል የ 10 ትምህርቶች'
                              : 'Grade $_selectedGrade • 10 Subjects',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          isAm
                              ? 'የትምህርት አይነት ይምረጡ • Unit 1 ነጻ (Free Preview)'
                              : 'Select a subject to watch • Unit 1 Free Preview',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: subColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 4. THE 10 SUBJECT CARDS LIST
              ...filtered.map((sub) {
                return _buildSubjectCard(
                  sub: sub,
                  cardBg: cardBg,
                  borderColor: borderColor,
                  textColor: textColor,
                  subColor: subColor,
                  isAm: isAm,
                );
              }),

              const SizedBox(height: 16),

              // 5. OPTIONAL TUTORIAL / MOTIVATION STRIP (IF AVAILABLE IN DATABASE)
              if (_tutorialVideos.isNotEmpty)
                _buildTutorialSection(textColor, subColor, isAm),
            ],
          ),
        ),
      ),
    );
  }

  /// 1. Top Grade Selector Boxes: Grade 9, 10, 11, 12
  Widget _buildGradeSelectorBoxes(Color textColor, bool isAm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildGradeBox(9, const Color(0xFF0084FF), isAm),
            const SizedBox(width: 8),
            _buildGradeBox(10, const Color(0xFF10B981), isAm),
            const SizedBox(width: 8),
            _buildGradeBox(11, const Color(0xFFEA580C), isAm),
            const SizedBox(width: 8),
            _buildGradeBox(12, const Color(0xFF8B5CF6), isAm),
          ],
        ),
      ],
    );
  }

  Widget _buildGradeBox(int grade, Color color, bool isAm) {
    final bool isSelected = _selectedGrade == grade;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedGrade = grade;
          });
        },
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected
                ? color
                : (widget.isLight ? Colors.white : const Color(0xFF1E293B)),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? color
                  : (widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
              width: isSelected ? 1.8 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : [],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Grade $grade',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: isSelected
                      ? Colors.white
                      : (widget.isLight ? const Color(0xFF0F172A) : Colors.white),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                isAm ? '${grade}ኛ ክፍል' : 'Standard',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.9)
                      : (widget.isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 2. Search Bar
  Widget _buildSearchBar(
    Color cardBg,
    Color borderColor,
    Color textColor,
    Color subColor,
    bool isAm,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (val) {
          setState(() => _searchQuery = val.trim());
        },
        style: TextStyle(
          color: textColor,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          hintText: isAm
              ? 'የትምህርት አይነት ይፈልጉ (ለምሳሌ፡ ፊዚክስ፣ ሒሳብ)...'
              : 'Search subjects (e.g. Mathematics, Physics)...',
          hintStyle: TextStyle(color: subColor, fontSize: 12),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: Color(0xFF1E60D5),
            size: 20,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
    );
  }

  /// 3. Individual Subject Card
  Widget _buildSubjectCard({
    required Map<String, dynamic> sub,
    required Color cardBg,
    required Color borderColor,
    required Color textColor,
    required Color subColor,
    required bool isAm,
  }) {
    final String subjectId = sub['id'] as String;
    final String title = isAm ? sub['am'] as String : sub['en'] as String;
    final Color color = sub['color'] as Color;
    final IconData icon = sub['icon'] as IconData;
    final int unitsCount = sub['units'] as int;

    // Check if database has videos for this grade and subject
    final dbVideos = (_gradeVideos[_selectedGrade] ?? []).where((v) {
      final s = v.subject.toLowerCase();
      final sel = subjectId.toLowerCase();
      return s.contains(sel) || sel.contains(s);
    }).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: widget.isLight ? 0.03 : 0.16),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _onOpenSubjectCourse(subjectId, title),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // Icon Box
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 26),
                ),
                const SizedBox(width: 12),

                // Title & Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              isAm ? 'Unit 1 ነጻ' : 'Unit 1 Free',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF10B981),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            dbVideos.isNotEmpty
                                ? '${dbVideos.length} ${isAm ? 'ቪዲዮዎች' : 'Videos'}'
                                : '$unitsCount ${isAm ? 'ምዕራፎች' : 'Units'}',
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

                // Trailing Arrow Action
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 4. Optional Tutorial & Motivation Section from Database
  Widget _buildTutorialSection(Color textColor, Color subColor, bool isAm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isAm ? 'ልዩ የቪዲዮ ትምህርቶችና ምክሮች' : 'Study Skills & Motivation',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: textColor,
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
              child: Text(
                isAm ? 'ሁሉንም እይ' : 'See All',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E60D5),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 180,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _tutorialVideos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final video = _tutorialVideos[index];
              return InkWell(
                onTap: () {
                  HowToStartScreen.open(
                    context,
                    video: video,
                    isDarkMode: !widget.isLight,
                    languageCode: widget.languageCode,
                  );
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 220,
                  decoration: BoxDecoration(
                    color: widget.isLight ? Colors.white : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: (video.thumbnailUrl.isNotEmpty && video.thumbnailUrl.startsWith('http'))
                            ? Image.network(video.thumbnailUrl, fit: BoxFit.cover)
                            : Container(
                                color: const Color(0xFF1E293B),
                                alignment: Alignment.center,
                                child: const Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 36),
                              ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          video.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
