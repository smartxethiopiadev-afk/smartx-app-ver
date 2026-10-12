import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Pixel-Perfect Video Courses Page matching user's uploaded screenshot.
/// Features:
/// 1. Top "Explore Courses" pill with blue accent indicator & right chevron
/// 2. "New Courses" section with "See All" header & horizontal course card carousel
/// 3. "Grade 9", "Grade 10", "Grade 11", "Grade 12" sections with horizontal course cards
/// 4. High-Fidelity Thumbnails:
///    - Green Chalkboard "10 Month Entrance Prep!" with checklists & educator in teal blazer
///    - Ocean Blue "2019" Mechanics with educator in light blue suit
/// 5. Interactive Cards:
///    - 2-line title
///    - Like button (heart icon with like count)
///    - Comment button (chat icon with count and comment bottom sheet)
///    - Tapping opens course video curriculum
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
  final Set<String> _likedCourseIds = {};
  final Map<String, int> _courseLikesOverride = {};
  final Map<String, int> _courseCommentsCount = {};
  final Map<String, List<String>> _courseUserComments = {};

  @override
  Widget build(BuildContext context) {
    final bool isAmharic = widget.languageCode == 'am';
    final Color textColor =
        widget.isLight ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color subColor =
        widget.isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. TOP CONTAINER: "Explore Courses" Pill with Left Blue Indicator & Right Chevron
            _buildExploreCoursesPill(textColor, subColor, isAmharic),

            // 2. "New Courses" Section with "See All" Header & Horizontal Course Cards
            _buildCourseSection(
              title: isAmharic ? 'አዳዲስ ኮርሶች' : 'New Courses',
              hasSeeAll: true,
              onSeeAll: () => _showAllNewCoursesSheet(isAmharic),
              courses: _getNewCoursesData(isAmharic),
              textColor: textColor,
              subColor: subColor,
              isAmharic: isAmharic,
            ),

            const SizedBox(height: 12),

            // 3. "Grade 9" Section Header & Horizontal Course Cards
            _buildCourseSection(
              title: isAmharic ? '9ኛ ክፍል' : 'Grade 9',
              hasSeeAll: false,
              courses: _getGrade9CoursesData(isAmharic),
              textColor: textColor,
              subColor: subColor,
              isAmharic: isAmharic,
            ),

            const SizedBox(height: 12),

            // 4. "Grade 10" Section Header & Horizontal Course Cards
            _buildCourseSection(
              title: isAmharic ? '10ኛ ክፍል' : 'Grade 10',
              hasSeeAll: false,
              courses: _getGrade10CoursesData(isAmharic),
              textColor: textColor,
              subColor: subColor,
              isAmharic: isAmharic,
            ),

            const SizedBox(height: 12),

            // 5. "Grade 11" Section Header & Horizontal Course Cards
            _buildCourseSection(
              title: isAmharic ? '11ኛ ክፍል' : 'Grade 11',
              hasSeeAll: false,
              courses: _getGrade11CoursesData(isAmharic),
              textColor: textColor,
              subColor: subColor,
              isAmharic: isAmharic,
            ),

            const SizedBox(height: 12),

            // 6. "Grade 12" Section Header & Horizontal Course Cards
            _buildCourseSection(
              title: isAmharic ? '12ኛ ክፍል' : 'Grade 12',
              hasSeeAll: false,
              courses: _getGrade12CoursesData(isAmharic),
              textColor: textColor,
              subColor: subColor,
              isAmharic: isAmharic,
            ),

            const SizedBox(height: 44),
          ],
        ),
      ),
    );
  }

  /// 1. Top Explore Courses Pill Container matching the screenshot
  Widget _buildExploreCoursesPill(Color textColor, Color subColor, bool isAmharic) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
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
                    fontSize: 16,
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

  /// Section with Header and Horizontal Course Carousel
  Widget _buildCourseSection({
    required String title,
    required bool hasSeeAll,
    VoidCallback? onSeeAll,
    required List<Map<String, dynamic>> courses,
    required Color textColor,
    required Color subColor,
    required bool isAmharic,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Title Header Row
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                  letterSpacing: -0.3,
                ),
              ),
              if (hasSeeAll)
                InkWell(
                  onTap: onSeeAll,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      isAmharic ? 'ሁሉንም እይ' : 'See All',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E60D5),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Horizontal List of Cards
        SizedBox(
          height: 232,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: courses.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final course = courses[index];
              return _buildCourseCard(
                course: course,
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

  /// Individual Course Card matching the screenshot
  Widget _buildCourseCard({
    required Map<String, dynamic> course,
    required Color textColor,
    required Color subColor,
    required bool isAmharic,
  }) {
    final String courseId = course['id'] as String;
    final String courseTitle = course['title'] as String;
    final String courseType = course['type'] as String? ?? 'prep_green';
    final int grade = course['grade'] as int? ?? 9;
    final String subject = course['subject'] as String? ?? 'Mathematics';

    final bool isLiked = _likedCourseIds.contains(courseId);
    final int likesCount = (_courseLikesOverride[courseId] ?? (course['likes'] as int? ?? 0)) + (isLiked ? 1 : 0);
    final int commentsCount = _courseCommentsCount[courseId] ?? (course['comments'] as int? ?? 0);

    return InkWell(
      onTap: () => widget.onOpenCourse(grade, subject, courseTitle),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 180,
        height: 228,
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
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. High-Fidelity Thumbnail Banner (Green Chalkboard or Studio Blue)
            SizedBox(
              height: 114,
              width: 180,
              child: _buildCourseThumbnailBanner(
                course: course,
                courseType: courseType,
                isAmharic: isAmharic,
              ),
            ),

            // 2. Card Content (Title & Interactive Like/Comment Metrics)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title (2 lines max with clean line height)
                  SizedBox(
                    height: 38,
                    child: Text(
                      courseTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                        height: 1.25,
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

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
                              size: 16,
                              color: isLiked ? Colors.redAccent : const Color(0xFF64748B),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$likesCount',
                              style: const TextStyle(
                                fontSize: 12.5,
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
                        onTap: () => _showCourseCommentsDialog(course, isAmharic),
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 15,
                              color: Color(0xFF64748B),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$commentsCount',
                              style: const TextStyle(
                                fontSize: 12.5,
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

  /// High-Fidelity Thumbnail Banner matching the screenshot
  Widget _buildCourseThumbnailBanner({
    required Map<String, dynamic> course,
    required String courseType,
    required bool isAmharic,
  }) {
    if (courseType == 'studio_blue') {
      // Deep Blue Studio Background with bold 3D "2019" and Tutor in light blue suit
      return Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0C4A6E), Color(0xFF032840)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          // Large 3D "2019" numeral watermark
          Positioned(
            left: 10,
            bottom: 12,
            child: Text(
              '2019',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: Colors.white.withValues(alpha: 0.35),
                letterSpacing: -1.0,
              ),
            ),
          ),
          Positioned(
            left: 10,
            top: 14,
            child: Text(
              course['badge'] as String? ?? '2019',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: Colors.white.withValues(alpha: 0.25),
                letterSpacing: -1.5,
              ),
            ),
          ),
          // Tutor in light blue suit & tie
          Positioned(
            right: 4,
            bottom: -2,
            child: _buildEducatorPortrait(isBlueSuit: true),
          ),
          // Subtitle watermark in bottom right
          Positioned(
            right: 8,
            bottom: 4,
            child: Text(
              '2019',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.white.withValues(alpha: 0.9),
                shadows: const [
                  Shadow(color: Colors.black54, blurRadius: 4),
                ],
              ),
            ),
          ),
        ],
      );
    }

    // Default: Green Chalkboard "10 Month Entrance Prep!" banner with checkmarks & Tutor
    final String badge = course['badge'] as String? ?? '10 Month';
    final String heading = course['heading'] as String? ?? 'Entrance Prep!';
    final List<String> checklist = (course['checklist'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
        ['Study Programs', 'Mock Exams', 'Mock Competets', 'Track & Stats'];

    return Stack(
      fit: StackFit.expand,
      children: [
        // Green Chalkboard background
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0F5132), Color(0xFF06331D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        // Chalkboard fine grid pattern
        CustomPaint(
          painter: _ChalkboardGridPainter(),
        ),
        // Content on left
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 65, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Pill badge (e.g. "10 Month" or "10 Month 2019")
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF1D4ED8),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              // Heading
              Text(
                heading,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 3),
              // Checkmark list
              ...checklist.take(4).map((item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 1.5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_rounded,
                        size: 8,
                        color: Color(0xFF38BDF8),
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          item,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 7.2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        // Tutor in turquoise/green blazer on the right
        Positioned(
          right: 2,
          bottom: -4,
          child: _buildEducatorPortrait(isBlueSuit: false),
        ),
      ],
    );
  }

  /// High-Fidelity Educator Portrait matching the instructor in the screenshot
  Widget _buildEducatorPortrait({required bool isBlueSuit}) {
    return SizedBox(
      width: 74,
      height: 96,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // Soft radial glow behind tutor
          Positioned(
            top: 10,
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    (isBlueSuit ? const Color(0xFF38BDF8) : const Color(0xFF34D399)).withValues(alpha: 0.4),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Educator Stylized Vector Illustration / Avatar
          CustomPaint(
            size: const Size(70, 92),
            painter: _EducatorFigurePainter(isBlueSuit: isBlueSuit),
          ),
        ],
      ),
    );
  }

  // --- Course Data Generators for Screenshot Fidelity ---

  List<Map<String, dynamic>> _getNewCoursesData(bool isAmharic) {
    return [
      {
        'id': 'new_entrance_batch2',
        'title': '10 Month Entrance Prep\n(Batch 2)',
        'type': 'prep_green',
        'badge': '10 Month',
        'heading': isAmharic ? 'የኢንትራንስ ዝግጅት!' : 'Entrance Prep!',
        'checklist': ['Study Programs', 'Mock Exams', 'Mock Competets', 'Track & Stats'],
        'grade': 12,
        'subject': 'Mathematics',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'new_entrance_batch1',
        'title': '2019 Entrance Prep\n(Batch 1)',
        'type': 'prep_green',
        'badge': '10 Month',
        'heading': 'Entrance Prep!',
        'checklist': ['Study Programs', 'Mock Exams', 'Mock Competets', 'Traph & Stats'],
        'grade': 12,
        'subject': 'Physics',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'new_entrance_booster',
        'title': isAmharic ? 'የፈተና ማጠናከሪያ\n(Batch 3)' : 'Entrance Booster\n(Batch 3)',
        'type': 'prep_green',
        'badge': '10 Month 2019',
        'heading': 'National Prep!',
        'checklist': ['All Core Topics', 'Practice Papers', 'Short Notes', 'High Scores'],
        'grade': 12,
        'subject': 'Chemistry',
        'likes': 0,
        'comments': 0,
      },
    ];
  }

  List<Map<String, dynamic>> _getGrade9CoursesData(bool isAmharic) {
    return [
      {
        'id': 'g9_math_algebra',
        'title': 'Math - Algebra',
        'type': 'prep_green',
        'badge': '10 Month 2019',
        'heading': 'Entrance Prep!',
        'checklist': ['Study Programs', 'Mock Exams', 'Mock Competics', 'Traph Soncepts'],
        'grade': 9,
        'subject': 'Mathematics',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'g9_physics_mechanics',
        'title': 'Physics - Mechanics',
        'type': 'studio_blue',
        'badge': '2019',
        'grade': 9,
        'subject': 'Physics',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'g9_chem_concepts',
        'title': isAmharic ? 'ኬሚስትሪ - ኬሚስትሪ በህብረተሰብ' : 'Chemistry - Basics',
        'type': 'prep_green',
        'badge': '10 Month 2019',
        'heading': 'Curriculum Prep!',
        'checklist': ['Atomic Theory', 'Chemical Bonds', 'Formula Rules', 'Lab Methods'],
        'grade': 9,
        'subject': 'Chemistry',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'g9_bio_cells',
        'title': isAmharic ? 'ስነ-ህይወት - ሴልና ስነ-ምህዳር' : 'Biology - Cells & Ecology',
        'type': 'studio_blue',
        'badge': '2019',
        'grade': 9,
        'subject': 'Biology',
        'likes': 0,
        'comments': 0,
      },
    ];
  }

  List<Map<String, dynamic>> _getGrade10CoursesData(bool isAmharic) {
    return [
      {
        'id': 'g10_math_11programs',
        'title': 'Math - 11 Programs',
        'type': 'prep_green',
        'badge': '10 Month 2019',
        'heading': 'የኢንትራንስ ዝግጅት!',
        'checklist': ['Study Programs', 'Mock Exams', 'Mock Competics', 'Traph Soncepts'],
        'grade': 10,
        'subject': 'Mathematics',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'g10_physics_mechanics',
        'title': 'Physics - Mechanics',
        'type': 'studio_blue',
        'badge': '2019',
        'grade': 10,
        'subject': 'Physics',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'g10_chem_reactions',
        'title': isAmharic ? 'ኬሚስትሪ - ኬሚካላዊ ምላሾች' : 'Chemistry - Reactions',
        'type': 'prep_green',
        'badge': '10 Month 2019',
        'heading': 'Grade 10 Chem',
        'checklist': ['Equations', 'Stoichiometry', 'Acids & Bases', 'Review Tests'],
        'grade': 10,
        'subject': 'Chemistry',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'g10_bio_physiology',
        'title': isAmharic ? 'ስነ-ህይወት - የሰው ልጅ ፊዚዮሎጂ' : 'Biology - Human Systems',
        'type': 'studio_blue',
        'badge': '2019',
        'grade': 10,
        'subject': 'Biology',
        'likes': 0,
        'comments': 0,
      },
    ];
  }

  List<Map<String, dynamic>> _getGrade11CoursesData(bool isAmharic) {
    return [
      {
        'id': 'g11_math_vectors',
        'title': isAmharic ? 'ሂሳብ - ቬክተሮችና ማትሪክስ' : 'Math - Vectors & Matrices',
        'type': 'prep_green',
        'badge': '10 Month 2019',
        'heading': 'Grade 11 Prep!',
        'checklist': ['Vector Calculus', 'Matrices', 'Complex Numbers', 'Model Quizzes'],
        'grade': 11,
        'subject': 'Mathematics',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'g11_physics_waves',
        'title': 'Physics - Wave Motion',
        'type': 'studio_blue',
        'badge': '2019',
        'grade': 11,
        'subject': 'Physics',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'g11_chem_atomic',
        'title': 'Chemistry - Atomic Structure',
        'type': 'prep_green',
        'badge': '10 Month 2019',
        'heading': 'Grade 11 Chem',
        'checklist': ['Quantum Model', 'Periodic Law', 'Chemical Bonding', 'Fast Solvers'],
        'grade': 11,
        'subject': 'Chemistry',
        'likes': 0,
        'comments': 0,
      },
    ];
  }

  List<Map<String, dynamic>> _getGrade12CoursesData(bool isAmharic) {
    return [
      {
        'id': 'g12_math_calculus',
        'title': isAmharic ? '10 Month 2019 የኢንትራንስ ዝግጅት!' : '10 Month 2019 Entrance Prep!',
        'type': 'prep_green',
        'badge': '10 Month 2019',
        'heading': 'የኢንትራንስ ዝግጅት!',
        'checklist': ['Calculus Mastery', 'Probability', 'National Exams', 'Top Results'],
        'grade': 12,
        'subject': 'Mathematics',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'g12_physics_quantum',
        'title': 'Physics - Mechanics & Modern',
        'type': 'studio_blue',
        'badge': '2019',
        'grade': 12,
        'subject': 'Physics',
        'likes': 0,
        'comments': 0,
      },
      {
        'id': 'g12_chem_organic',
        'title': 'Chemistry - Organic Synthesis',
        'type': 'prep_green',
        'badge': '10 Month 2019',
        'heading': 'Grade 12 Chem',
        'checklist': ['Hydrocarbons', 'Polymers', 'Industrial Chem', 'Mock Exams'],
        'grade': 12,
        'subject': 'Chemistry',
        'likes': 0,
        'comments': 0,
      },
    ];
  }

  // --- Interactive Sheets ---

  /// Interactive Search & Explore Courses Modal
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
            final allCourses = [
              ..._getNewCoursesData(isAmharic),
              ..._getGrade9CoursesData(isAmharic),
              ..._getGrade10CoursesData(isAmharic),
              ..._getGrade11CoursesData(isAmharic),
              ..._getGrade12CoursesData(isAmharic),
            ];

            final filteredCourses = allCourses.where((c) {
              final title = (c['title'] as String).toLowerCase();
              final subject = (c['subject'] as String).toLowerCase();
              final grade = c['grade'] as int? ?? 0;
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
                  // Handle pill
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
                    child: filteredCourses.isEmpty
                        ? Center(
                            child: Text(
                              isAmharic ? 'ምንም ኮርስ አልተገኘም' : 'No courses found',
                              style: const TextStyle(color: Color(0xFF94A3B8), fontWeight: FontWeight.w700),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                            itemCount: filteredCourses.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final c = filteredCourses[idx];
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
                                  (c['title'] as String).replaceAll('\n', ' '),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: widget.isLight ? const Color(0xFF0F172A) : Colors.white,
                                  ),
                                ),
                                subtitle: Text(
                                  'Grade ${c['grade']} • ${c['subject']}',
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                ),
                                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Color(0xFF94A3B8)),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  widget.onOpenCourse(
                                    c['grade'] as int,
                                    c['subject'] as String,
                                    c['title'] as String,
                                  );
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

  /// Full New Courses Catalog Sheet
  void _showAllNewCoursesSheet(bool isAmharic) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final newCourses = _getNewCoursesData(isAmharic);
        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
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
                    Text(
                      isAmharic ? 'ሁሉም አዳዲስ ኮርሶች' : 'All New Courses',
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
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.78,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: newCourses.length,
                  itemBuilder: (context, idx) {
                    final course = newCourses[idx];
                    return _buildCourseCard(
                      course: course,
                      textColor: widget.isLight ? const Color(0xFF0F172A) : Colors.white,
                      subColor: const Color(0xFF64748B),
                      isAmharic: isAmharic,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Interactive Comments Dialog for Course Card
  void _showCourseCommentsDialog(Map<String, dynamic> course, bool isAmharic) {
    final String courseId = course['id'] as String;
    final String courseTitle = (course['title'] as String).replaceAll('\n', ' ');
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
}

/// Custom painter for fine chalkboard grid
class _ChalkboardGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 0.6
      ..style = PaintingStyle.stroke;

    const double spacing = 14.0;
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Stylized Educator Figure Painter matching the Ethiopian tutor in the screenshot
class _EducatorFigurePainter extends CustomPainter {
  final bool isBlueSuit;

  _EducatorFigurePainter({required this.isBlueSuit});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final headCenter = Offset(w * 0.5, h * 0.32);
    final headRadius = w * 0.23;

    // 1. Hair (Afro textured curve)
    final hairPaint = Paint()..color = const Color(0xFF1C1917);
    canvas.drawCircle(Offset(headCenter.dx, headCenter.dy - 3), headRadius * 1.08, hairPaint);

    // 2. Face & Neck (Warm Ethiopian skin tone)
    final skinPaint = Paint()..color = const Color(0xFF966347);
    // Neck
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(headCenter.dx, headCenter.dy + headRadius + 4), width: headRadius * 0.8, height: 16),
        const Radius.circular(4),
      ),
      skinPaint,
    );
    // Face
    canvas.drawOval(
      Rect.fromCenter(center: headCenter, width: headRadius * 1.7, height: headRadius * 2.0),
      skinPaint,
    );

    // 3. Hair front curl detail
    final hairTopPaint = Paint()..color = const Color(0xFF171311);
    canvas.drawArc(
      Rect.fromCenter(center: Offset(headCenter.dx, headCenter.dy - headRadius * 0.4), width: headRadius * 1.8, height: headRadius * 1.2),
      3.14,
      3.14,
      true,
      hairTopPaint,
    );

    // 4. Smile & Facial Features
    final smilePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(headCenter.dx, headCenter.dy + headRadius * 0.38), width: headRadius * 0.65, height: headRadius * 0.45),
      0.2,
      2.74,
      false,
      smilePaint,
    );

    // Eyes (Friendly warm curved lines)
    final eyePaint = Paint()
      ..color = const Color(0xFF1E1008)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(headCenter.dx - headRadius * 0.38, headCenter.dy - 1), width: 8, height: 6),
      3.14,
      3.14,
      false,
      eyePaint,
    );
    canvas.drawArc(
      Rect.fromCenter(center: Offset(headCenter.dx + headRadius * 0.38, headCenter.dy - 1), width: 8, height: 6),
      3.14,
      3.14,
      false,
      eyePaint,
    );

    // 5. Suit / Blazer (Teal/Emerald Green blazer or Light Blue suit)
    final suitColor = isBlueSuit ? const Color(0xFF93C5FD) : const Color(0xFF10B981);
    final suitDarkColor = isBlueSuit ? const Color(0xFF3B82F6) : const Color(0xFF047857);

    // White shirt underneath
    final shirtPaint = Paint()..color = Colors.white;
    final shirtPath = Path()
      ..moveTo(headCenter.dx - headRadius * 0.5, headCenter.dy + headRadius + 6)
      ..lineTo(headCenter.dx + headRadius * 0.5, headCenter.dy + headRadius + 6)
      ..lineTo(headCenter.dx, h)
      ..close();
    canvas.drawPath(shirtPath, shirtPaint);

    if (isBlueSuit) {
      // Dark navy tie
      final tiePaint = Paint()..color = const Color(0xFF1E3A8A);
      final tiePath = Path()
        ..moveTo(headCenter.dx - 2.5, headCenter.dy + headRadius + 7)
        ..lineTo(headCenter.dx + 2.5, headCenter.dy + headRadius + 7)
        ..lineTo(headCenter.dx + 3.5, h * 0.85)
        ..lineTo(headCenter.dx, h * 0.95)
        ..lineTo(headCenter.dx - 3.5, h * 0.85)
        ..close();
      canvas.drawPath(tiePath, tiePaint);
    }

    // Left Jacket Side
    final jacketLeftPaint = Paint()..color = suitColor;
    final leftJacket = Path()
      ..moveTo(0, h)
      ..lineTo(headCenter.dx - headRadius * 0.4, headCenter.dy + headRadius + 6)
      ..lineTo(headCenter.dx - 2, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(leftJacket, jacketLeftPaint);

    // Right Jacket Side
    final jacketRightPaint = Paint()..color = suitDarkColor;
    final rightJacket = Path()
      ..moveTo(w, h)
      ..lineTo(headCenter.dx + headRadius * 0.4, headCenter.dy + headRadius + 6)
      ..lineTo(headCenter.dx + 2, h)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(rightJacket, jacketRightPaint);

    // 6. Fist Clenched in celebration (for entrance prep)
    if (!isBlueSuit) {
      final fistPaint = Paint()..color = const Color(0xFF966347);
      // Left Fist
      canvas.drawCircle(Offset(w * 0.32, h * 0.88), 6.5, fistPaint);
      // Right Fist
      canvas.drawCircle(Offset(w * 0.68, h * 0.88), 6.5, fistPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
