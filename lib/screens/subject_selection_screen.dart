import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../main.dart';
import 'unit_selection_screen.dart';
import 'ai_chat_coming_soon_screen.dart';
import '../widgets/subject_vector_widgets.dart';
import '../widgets/home_widgets.dart';
import '../services/analytics_service.dart';

class SubjectSelectionScreen extends StatefulWidget {
  final int grade;
  final bool isDarkMode;
  final String languageCode;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleLanguage;
  final bool isFromHome;
  final bool isShortNotesMode;

  const SubjectSelectionScreen({
    super.key,
    required this.grade,
    required this.isDarkMode,
    required this.languageCode,
    required this.onToggleTheme,
    required this.onToggleLanguage,
    this.isFromHome = false,
    this.isShortNotesMode = false,
  });

  @override
  State<SubjectSelectionScreen> createState() => _SubjectSelectionScreenState();
}

class _SubjectSelectionScreenState extends State<SubjectSelectionScreen> {
  late int _selectedGrade;
  late String _libraryMode; // 'qa' or 'notes'
  String _selectedStream = 'all'; // 'all', 'natural', 'social' for Grades 11 and 12

  @override
  void initState() {
    super.initState();
    _selectedGrade = widget.grade;
    _libraryMode = widget.isShortNotesMode ? 'notes' : 'qa';
    logScreen('SubjectListScreen');
  }

  Color _getGradeColor() {
    switch (_selectedGrade) {
      case 9:
        return const Color(0xFF0084FF);
      case 10:
        return const Color(0xFF10B981);
      case 11:
        return const Color(0xFFEA580C);
      case 12:
        return const Color(0xFF8B5CF6);
      default:
        return const Color(0xFF0084FF);
    }
  }

  List<Map<String, dynamic>> _getSubjects() {
    final List<Map<String, dynamic>> subjects = [
      {
        'id': 'Mathematics',
        'amTitle': 'ሂሳብ',
        'enTitle': 'Mathematics',
        'stream': 'common',
        'color': const Color(0xFF3B82F6),
        'illustration': const DraftingGeometryWidget(),
      },
      {
        'id': 'Physics',
        'amTitle': 'ፊዚክስ',
        'enTitle': 'Physics',
        'stream': 'natural',
        'color': const Color(0xFFDC2626),
        'illustration': const AtomPhysicsWidget(),
      },
      {
        'id': 'Chemistry',
        'amTitle': 'ኬሚስትሪ',
        'enTitle': 'Chemistry',
        'stream': 'natural',
        'color': const Color(0xFFEA580C),
        'illustration': const ChemistryFlaskWidget(),
      },
      {
        'id': 'Biology',
        'amTitle': 'ስነ-ህይወት',
        'enTitle': 'Biology',
        'stream': 'natural',
        'color': const Color(0xFF10B981),
        'illustration': const CellBiologyWidget(),
      },
      {
        'id': 'English',
        'amTitle': 'እንግሊዝኛ',
        'enTitle': 'English',
        'stream': 'common',
        'color': const Color(0xFF7C3AED),
        'illustration': const EnglishBookWidget(),
      },
    ];

    if (_selectedGrade == 9 || _selectedGrade == 10) {
      subjects.add({
        'id': 'Civics',
        'amTitle': 'የዜግነት ትምህርት',
        'enTitle': 'Civics',
        'stream': 'common',
        'color': const Color(0xFF1E88E5),
        'illustration': const CivicsGavelWidget(),
      });
    }

    if (_selectedGrade == 11 || _selectedGrade == 12) {
      subjects.add({
        'id': 'Agriculture',
        'amTitle': 'ግብርና',
        'enTitle': 'Agriculture',
        'stream': 'natural',
        'color': const Color(0xFF16A34A),
        'illustration': const AgricultureSproutWidget(),
      });
    }

    subjects.addAll([
      {
        'id': 'Geography',
        'amTitle': 'ጂኦግራፊ',
        'enTitle': 'Geography',
        'stream': 'social',
        'color': const Color(0xFF8E24AA),
        'illustration': const WorldMapGeographyWidget(),
      },
      {
        'id': 'History',
        'amTitle': 'ታሪክ',
        'enTitle': 'History',
        'stream': 'social',
        'color': const Color(0xFFD97706),
        'illustration': const AksumObeliskWidget(),
      },
      {
        'id': 'Economics',
        'amTitle': 'ኢኮኖሚክስ',
        'enTitle': 'Economics',
        'stream': 'social',
        'color': const Color(0xFF0F766E),
        'illustration': const EconomicsChartWidget(),
      },
      {
        'id': 'ICT',
        'amTitle': 'ኢንፎርሜሽን ቴክኖሎጂ (ICT)',
        'enTitle': 'ICT',
        'stream': 'common',
        'color': const Color(0xFF0284C7),
        'illustration': const IctComputerWidget(),
      },
    ]);

    if (_selectedGrade == 11 || _selectedGrade == 12) {
      if (_selectedStream == 'natural') {
        return subjects.where((s) => s['stream'] == 'natural' || s['stream'] == 'common').toList();
      } else if (_selectedStream == 'social') {
        return subjects.where((s) => s['stream'] == 'social' || s['stream'] == 'common').toList();
      }
    }

    return subjects;
  }

  void _navigateToUnitSelectionScreen(Map<String, dynamic> subject, AppStateProvider appState) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => UnitSelectionScreen(
          grade: _selectedGrade,
          subjectId: subject['id'],
          enTitle: subject['enTitle'],
          amTitle: subject['amTitle'],
          color: subject['color'],
          icon: subject['illustration'],
          isDarkMode: appState.isDarkMode,
          languageCode: appState.languageCode,
          onToggleTheme: appState.onToggleTheme,
          onToggleLanguage: appState.onToggleLanguage,
          isShortNotesMode: _libraryMode == 'notes',
        ),
      ),
    );
  }

  Widget _buildGradeHeroCard(bool isLight, bool isAmharic, Color gradeColor) {
    final Color titleColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: gradeColor,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: gradeColor.withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Center(
            child: Icon(
              Icons.menu_book_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAmharic ? 'ክፍል $_selectedGrade ትምህርቶች' : 'Grade $_selectedGrade Curriculum',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: titleColor,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _libraryMode == 'notes'
                    ? (isAmharic
                        ? 'የስርዓተ-ትምህርት አጫጭር ማስታወሻዎች'
                        : 'Curriculum short notes & revision summaries')
                    : (isAmharic
                        ? 'ለምዕራፍ ልምምድ እና ለፈተና ትምህርት ይምረጡ'
                        : 'Select subject for unit practice quizzes & exams'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: subColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUnifiedSegmentedGradeSelector(bool isLight, String languageCode) {
    final List<int> grades = [9, 10, 11, 12];
    final Color activeColor = _getGradeColor();

    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFEFF3F8) : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(24.0),
        border: Border.all(
          color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          width: 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Row(
          children: grades.map((gradeNum) {
            final bool isSelected = _selectedGrade == gradeNum;
            final String title = languageCode == 'en' ? 'G-$gradeNum' : 'ክ-$gradeNum';

            return Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedGrade = gradeNum;
                    if (gradeNum < 11) {
                      _selectedStream = 'all';
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: isSelected ? activeColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(20.0),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: activeColor.withValues(alpha: 0.25),
                              blurRadius: 12.0,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.0,
                        fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                        color: isSelected
                            ? Colors.white
                            : (isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8)),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildModeSelector(bool isLight, bool isAmharic, Color subColor) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFEFF3F8) : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _libraryMode = 'qa'),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _libraryMode == 'qa'
                      ? (isLight ? Colors.white : const Color(0xFF0284C7))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _libraryMode == 'qa'
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.quiz_rounded,
                      size: 16,
                      color: _libraryMode == 'qa'
                          ? (isLight ? const Color(0xFF0284C7) : Colors.white)
                          : subColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isAmharic ? 'ጥያቄ እና መልስ' : 'Q&A Quizzes',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _libraryMode == 'qa'
                            ? (isLight ? const Color(0xFF0F172A) : Colors.white)
                            : subColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _libraryMode = 'notes'),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _libraryMode == 'notes'
                      ? (isLight ? Colors.white : const Color(0xFF10B981))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _libraryMode == 'notes'
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      size: 16,
                      color: _libraryMode == 'notes'
                          ? (isLight ? const Color(0xFF10B981) : Colors.white)
                          : subColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isAmharic ? 'አጭር ማስታወሻ' : 'Short Notes',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _libraryMode == 'notes'
                            ? (isLight ? const Color(0xFF0F172A) : Colors.white)
                            : subColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Prominent Natural Science / Social Science stream selector for Grades 11 & 12
  Widget _buildStreamSelector(bool isLight, bool isAmharic, Color subColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFEFF3F8) : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedStream = 'all'),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: _selectedStream == 'all'
                      ? (isLight ? Colors.white : const Color(0xFF0284C7))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _selectedStream == 'all'
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    isAmharic ? 'ሁሉም (All)' : 'All Subjects',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: _selectedStream == 'all' ? FontWeight.w900 : FontWeight.w600,
                      color: _selectedStream == 'all'
                          ? (isLight ? const Color(0xFF8B5CF6) : Colors.white)
                          : subColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedStream = 'natural'),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: _selectedStream == 'natural'
                      ? (isLight ? Colors.white : const Color(0xFF10B981))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _selectedStream == 'natural'
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    isAmharic ? 'የተፈጥሮ ሳይንስ' : 'Natural Science',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: _selectedStream == 'natural' ? FontWeight.w900 : FontWeight.w600,
                      color: _selectedStream == 'natural'
                          ? (isLight ? const Color(0xFF10B981) : Colors.white)
                          : subColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedStream = 'social'),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: _selectedStream == 'social'
                      ? (isLight ? Colors.white : const Color(0xFFEA580C))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _selectedStream == 'social'
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    isAmharic ? 'የማህበራዊ ሳይንስ' : 'Social Science',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: _selectedStream == 'social' ? FontWeight.w900 : FontWeight.w600,
                      color: _selectedStream == 'social'
                          ? (isLight ? const Color(0xFFEA580C) : Colors.white)
                          : subColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateProvider.of(context);
    final bool isDark = appState.isDarkMode;
    final bool isLight = !isDark;
    final String currentLang = appState.languageCode;
    final bool isAmharic = currentLang == 'am';
    final subjects = _getSubjects();
    final Color gradeColor = _getGradeColor();

    final Color bgColor = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color headerTextColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        elevation: 0.0,
        scrolledUnderElevation: 0.0,
        backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: headerTextColor, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isAmharic ? 'ክፍል $_selectedGrade: የትምህርት ምድቦች' : 'Grade $_selectedGrade: Subjects',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 17.5,
            fontWeight: FontWeight.w900,
            color: headerTextColor,
            letterSpacing: -0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              isDark ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
              color: headerTextColor,
              size: 22,
            ),
            onPressed: appState.onToggleTheme,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          color: bgColor,
          image: DecorationImage(
            image: const AssetImage('assets/images/education_bg_pattern.png'),
            repeat: ImageRepeat.repeat,
            opacity: isLight ? 0.08 : 0.03,
            colorFilter: isLight ? null : const ColorFilter.mode(Colors.white54, BlendMode.modulate),
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGradeHeroCard(isLight, isAmharic, gradeColor),
                const SizedBox(height: 14.0),
                _buildUnifiedSegmentedGradeSelector(isLight, currentLang),
                const SizedBox(height: 12.0),
                _buildModeSelector(isLight, isAmharic, subColor),
                const SizedBox(height: 12.0),

                // Natural Science / Social Science stream selector for Grades 11 and 12
                if (_selectedGrade >= 11) _buildStreamSelector(isLight, isAmharic, subColor),
                const SizedBox(height: 4.0),

                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16.0,
                    mainAxisSpacing: 16.0,
                    childAspectRatio: 0.92,
                  ),
                  itemCount: subjects.length,
                  itemBuilder: (context, index) {
                    final subject = subjects[index];
                    return InteractiveSubjectCard(
                      amTitle: subject['amTitle'],
                      enTitle: subject['enTitle'],
                      color: subject['color'],
                      illustration: subject['illustration'],
                      isLight: isLight,
                      gradeColor: gradeColor,
                      languageCode: currentLang,
                      grade: _selectedGrade,
                      btnText: _libraryMode == 'notes'
                          ? (isAmharic ? 'ማስታወሻ አንብብ' : 'SHORT NOTES')
                          : (isAmharic ? 'ፈተና ጀምር' : 'START QUIZ'),
                      onTap: () => _navigateToUnitSelectionScreen(subject, appState),
                    );
                  },
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: Tooltip(
        message: isAmharic ? 'ስማርት AI አስተማሪ (Coming Soon)' : 'Smart AI Tutor (Coming Soon)',
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          elevation: 6,
          shadowColor: const Color(0xFF7C3AED).withValues(alpha: 0.5),
          child: InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => AiChatComingSoonScreen(
                    isDarkMode: isDark,
                    languageCode: currentLang,
                  ),
                ),
              );
            },
            customBorder: const CircleBorder(),
            child: Ink(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFFEC4899)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF7C3AED).withValues(alpha: 0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.smart_toy_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
