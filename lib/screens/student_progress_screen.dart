import '../widgets/modern_app_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/student_progress_service.dart';
import 'unit_selection_screen.dart';

const Color _kBlue = Color(0xFF2563EB);
const Color _kGreen = Color(0xFF10B981);
const Color _kAmber = Color(0xFFF59E0B);
const Color _kOrange = Color(0xFFEA580C);
const Color _kPurple = Color(0xFF8B5CF6);

/// Theme + language helper shared by every widget in this file.
class _Palette {
  final bool isAm;
  final bool isLight;

  const _Palette({required this.isAm, required this.isLight});

  Color get cardBg => isLight ? Colors.white : const Color(0xFF1E293B);
  Color get surface =>
      isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
  Color get text => isLight ? const Color(0xFF0F172A) : Colors.white;
  Color get sub => isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
  Color get border =>
      isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

  String t(String am, String en) => isAm ? am : en;
}

class _TabSpec {
  final IconData icon;
  final String label;
  const _TabSpec(this.icon, this.label);
}

Color _subjectColor(String sub) {
  final s = sub.toLowerCase();
  if (s.contains('math')) return const Color(0xFF2563EB);
  if (s.contains('phys')) return const Color(0xFFEF4444);
  if (s.contains('chem')) return const Color(0xFFEA580C);
  if (s.contains('bio')) return const Color(0xFF16A34A);
  if (s.contains('eng')) return const Color(0xFF7C3AED);
  if (s.contains('civ')) return const Color(0xFF0284C7);
  if (s.contains('econ')) return const Color(0xFFD97706);
  if (s.contains('agri')) return const Color(0xFF059669);
  if (s.contains('geo')) return const Color(0xFF0D9488);
  if (s.contains('hist')) return const Color(0xFF9333EA);
  if (s.contains('ict')) return const Color(0xFF4F46E5);
  return const Color(0xFF2563EB);
}

IconData _subjectIcon(String sub) {
  final s = sub.toLowerCase();
  if (s.contains('math')) return Icons.functions_rounded;
  if (s.contains('phys')) return Icons.bolt_rounded;
  if (s.contains('chem')) return Icons.science_rounded;
  if (s.contains('bio')) return Icons.biotech_rounded;
  if (s.contains('eng')) return Icons.translate_rounded;
  if (s.contains('civ')) return Icons.gavel_rounded;
  if (s.contains('econ')) return Icons.trending_up_rounded;
  if (s.contains('agri')) return Icons.agriculture_rounded;
  if (s.contains('geo')) return Icons.public_rounded;
  if (s.contains('hist')) return Icons.history_edu_rounded;
  if (s.contains('ict')) return Icons.terminal_rounded;
  return Icons.menu_book_rounded;
}

int _pct(int v) => v < 0 ? 0 : (v > 100 ? 100 : v);

Color _masteryColor(int m) {
  if (m >= 75) return _kGreen;
  if (m >= 40) return _kBlue;
  return _kAmber;
}

String _masteryLabel(_Palette pal, int m) {
  if (m >= 75) return pal.t('በጣም ጥሩ', 'Excellent');
  if (m >= 40) return pal.t('ጥሩ እድገት', 'Good progress');
  if (m > 0) return pal.t('መጀመሪያ ላይ ነዎት', 'Just getting started');
  return pal.t('ጥናት ይጀምሩ', 'Start studying');
}

String _letterGrade(int m) {
  if (m >= 85) return 'A';
  if (m >= 70) return 'B';
  if (m >= 50) return 'C';
  return 'D';
}

/// Embeddable & Standalone Student Learning Progress Dashboard.
/// Grade 9-12 switcher + 3 tabs (Progress, By Subject, Goals & Tips).
/// Safely renders inside ScrollViews (e.g. Account Tab) without nested
/// unbounded TabBarView errors.
class StudentProgressDashboard extends StatefulWidget {
  final int initialGrade;
  final bool isDarkMode;
  final String languageCode;
  final bool embedded;

  const StudentProgressDashboard({
    super.key,
    this.initialGrade = 12,
    required this.isDarkMode,
    required this.languageCode,
    this.embedded = true,
  });

  @override
  State<StudentProgressDashboard> createState() =>
      _StudentProgressDashboardState();
}

class _StudentProgressDashboardState extends State<StudentProgressDashboard> {
  late int _selectedGrade;
  int _activeTabIndex = 0; // 0 = Progress, 1 = By Subject, 2 = Goals & Tips
  bool _isLoading = true;
  int _loadToken = 0;
  Map<String, dynamic> _progressData = {};
  List<SubjectProgressModel> _subjectList = [];

  @override
  void initState() {
    super.initState();
    _selectedGrade =
        [9, 10, 11, 12].contains(widget.initialGrade) ? widget.initialGrade : 12;
    _loadProgress();
  }

  @override
  void didUpdateWidget(covariant StudentProgressDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialGrade != widget.initialGrade &&
        [9, 10, 11, 12].contains(widget.initialGrade) &&
        _selectedGrade == oldWidget.initialGrade) {
      _selectedGrade = widget.initialGrade;
      _loadProgress();
    }
  }

  Future<void> _loadProgress() async {
    final int token = ++_loadToken;
    if (mounted) setState(() => _isLoading = true);
    Map<String, dynamic> data;
    try {
      data = await StudentProgressService.loadFullStudentProgress(_selectedGrade);
    } catch (_) {
      data = <String, dynamic>{};
    }
    // Ignore stale answers (user switched grade while this was loading).
    if (!mounted || token != _loadToken) return;
    setState(() {
      _progressData = data;
      _subjectList =
          (data['subjectProgressList'] as List<SubjectProgressModel>?) ?? [];
      _isLoading = false;
    });
  }

  void _switchGrade(int grade) {
    if (_selectedGrade != grade) {
      setState(() => _selectedGrade = grade);
      _loadProgress();
    }
  }

  int _int(String key, [int fallback = 0]) {
    final v = _progressData[key];
    return v is num ? v.round() : fallback;
  }

  void _openSubject(SubjectProgressModel item) {
    final color = _subjectColor(item.subject);
    final icon = _subjectIcon(item.subject);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UnitSelectionScreen(
          grade: _selectedGrade,
          subjectId: item.subject.toLowerCase(),
          enTitle: item.subject,
          amTitle: item.subject,
          color: color,
          icon: Icon(icon, color: Colors.white, size: 24),
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          onToggleTheme: () {},
          onToggleLanguage: () {},
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final pal = _Palette(
      isAm: widget.languageCode == 'am',
      isLight: !widget.isDarkMode,
    );

    return Container(
      decoration: widget.embedded
          ? BoxDecoration(
              color: pal.cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: pal.border, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withValues(alpha: pal.isLight ? 0.04 : 0.22),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            )
          : null,
      clipBehavior: widget.embedded ? Clip.antiAlias : Clip.none,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.embedded) _buildEmbeddedHeader(pal),
          _buildGradeSelector(pal),
          _buildTabs(pal),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
            child: _buildBody(pal),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(_Palette pal) {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 44),
        child: Center(
          child: CircularProgressIndicator(strokeWidth: 2.5, color: _kBlue),
        ),
      );
    }
    switch (_activeTabIndex) {
      case 0:
        return _buildTableView(pal);
      case 1:
        return _buildSubjectCardsView(pal);
      default:
        return _buildGoalsAndTipsView(pal);
    }
  }

  Widget _buildEmbeddedHeader(_Palette pal) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pal.t('የተማሪ የትምህርት እድገት እና ብቃት', 'Student Learning Progress'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: pal.text,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: _kGreen,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      pal.t('ዳታቤዝ ተገናኝቷል • Live Sync',
                          'Database Connected • Live Sync'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: pal.sub,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: pal.t('አድስ', 'Refresh'),
            icon: Icon(Icons.refresh_rounded, color: pal.text, size: 21),
            onPressed: _loadProgress,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // GRADE SELECTOR + TABS
  // ---------------------------------------------------------------------------
  Widget _buildGradeSelector(_Palette pal) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Row(
        children: [
          Text(
            pal.t('ክፍል', 'Grade'),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: pal.sub,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [9, 10, 11, 12].map((g) {
                final bool isSel = _selectedGrade == g;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: g == 12 ? 0 : 6),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _switchGrade(g),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSel
                              ? _kBlue.withValues(alpha: 0.12)
                              : pal.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSel ? _kBlue : Colors.transparent,
                            width: 1.4,
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            pal.isAm ? '$gኛ' : 'G$g',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight:
                                  isSel ? FontWeight.w900 : FontWeight.w600,
                              color: isSel ? _kBlue : pal.sub,
                            ),
                          ),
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

  Widget _buildTabs(_Palette pal) {
    final List<_TabSpec> tabs = [
      _TabSpec(Icons.dashboard_rounded, pal.t('እድገት', 'Progress')),
      _TabSpec(Icons.menu_book_rounded, pal.t('በትምህርት', 'By Subject')),
      _TabSpec(Icons.flag_rounded, pal.t('ግቦችና ምክር', 'Goals & Tips')),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: pal.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: List.generate(tabs.length, (i) {
            final bool sel = _activeTabIndex == i;
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _activeTabIndex = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding:
                      const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  decoration: BoxDecoration(
                    color: sel ? _kBlue : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: sel
                        ? [
                            BoxShadow(
                              color: _kBlue.withValues(alpha: 0.30),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          tabs[i].icon,
                          size: 15,
                          color: sel ? Colors.white : pal.sub,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          tabs[i].label,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                            color: sel ? Colors.white : pal.sub,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 1: PROGRESS
  // ---------------------------------------------------------------------------
  Widget _buildTableView(_Palette pal) {
    final int mastery = _pct(_int('overallMastery'));
    final int streak = _int('studyStreakDays', 1);
    final int totalNotes = _int('totalNotesDownloaded');
    final int totalQs = _int('totalQuestionsSolved');
    final int examAvg = _int('overallExamAvg');
    final int videos = _int('totalVideosOffline');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildHeroCard(pal, mastery, streak),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                pal,
                icon: Icons.picture_as_pdf_rounded,
                color: _kBlue,
                label: pal.t('ማስታወሻዎች', 'Short Notes'),
                value: pal.isAm ? '$totalNotes የወረዱ' : '$totalNotes saved',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMetricCard(
                pal,
                icon: Icons.track_changes_rounded,
                color: _kGreen,
                label: pal.t('የተሰሩ ጥያቄዎች', 'Practice Qs'),
                value: pal.isAm ? '$totalQs ጥያቄ' : '$totalQs solved',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                pal,
                icon: Icons.timer_rounded,
                color: _kOrange,
                label: pal.t('የፈተና አማካይ', 'Exam Average'),
                value: examAvg > 0
                    ? '$examAvg%'
                    : pal.t('ያልተሞከረ', 'No tests yet'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMetricCard(
                pal,
                icon: Icons.smart_display_rounded,
                color: _kPurple,
                label: pal.t('የወረዱ ቪዲዮዎች', 'Offline Videos'),
                value: pal.isAm ? '$videos ቪዲዮ' : '$videos saved',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                pal.t('የትምህርት አይነቶች ብቃት', 'Subject Mastery'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: pal.text,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _kBlue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                pal.isAm ? '$_selectedGradeኛ ክፍል' : 'Grade $_selectedGrade',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: _kBlue,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_subjectList.isEmpty)
          _buildEmptyState(pal)
        else
          Container(
            decoration: BoxDecoration(
              color: pal.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: pal.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (int i = 0; i < _subjectList.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: pal.border),
                  _buildSubjectRow(pal, _subjectList[i]),
                ],
              ],
            ),
          ),
        const SizedBox(height: 14),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: _kBlue,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 0,
          ),
          icon: const Icon(Icons.badge_rounded, size: 18),
          label: Text(
            pal.t('የውጤት ካርድ ይመልከቱ', 'View Report Card'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          onPressed: () => _showReportCardDialog(pal),
        ),
      ],
    );
  }

  Widget _buildHeroCard(_Palette pal, int mastery, int streak) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF0284C7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _kBlue.withValues(alpha: 0.30),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.local_fire_department_rounded,
                              size: 14, color: Color(0xFFFBBF24)),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              pal.isAm
                                  ? '$streak ቀን ተከታታይ'
                                  : '$streak-Day Streak',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      pal.t('አጠቃላይ የፈተና ዝግጁነት', 'Overall Exam Readiness'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$mastery%',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -1,
                      ),
                    ),
                    Text(
                      _masteryLabel(pal, mastery),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFA7F3D0),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 80,
                    height: 80,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: mastery / 100.0),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => CircularProgressIndicator(
                        value: v < 0.02 ? 0.02 : v,
                        strokeWidth: 8,
                        backgroundColor: Colors.white24,
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                  ),
                  Icon(
                    mastery >= 75
                        ? Icons.emoji_events_rounded
                        : (mastery >= 40
                            ? Icons.trending_up_rounded
                            : Icons.menu_book_rounded),
                    color: Colors.white,
                    size: 30,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(
    _Palette pal, {
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: pal.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: pal.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: pal.sub,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: pal.text,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(_Palette pal) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(Icons.auto_stories_rounded, size: 34, color: pal.sub),
          const SizedBox(height: 10),
          Text(
            pal.t('ለዚህ ክፍል እስካሁን ምንም መረጃ የለም',
                'No progress data for this grade yet'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: pal.sub,
            ),
          ),
        ],
      ),
    );
  }

  /// One subject: name, mastery badge, progress bar and 3 mini stats.
  Widget _buildSubjectRow(_Palette pal, SubjectProgressModel item) {
    final Color color = _subjectColor(item.subject);
    final int mastery = _pct(item.compositeMastery.round());
    final Color mColor = _masteryColor(mastery);

    return InkWell(
      onTap: () => _showSubjectDetailBottomSheet(pal, item),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(_subjectIcon(item.subject),
                      size: 17, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: pal.text,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: mColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$mastery%',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: mColor,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 20, color: pal.sub),
              ],
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: _buildBar(mastery / 100.0, color, 6),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _miniStat(
                    Icons.picture_as_pdf_outlined,
                    '${item.notesDownloaded}/${item.totalUnits}',
                    item.notesDownloaded > 0 ? _kGreen : pal.sub,
                  ),
                  _miniStat(
                    Icons.track_changes_outlined,
                    item.practiceQuestionsAttempted > 0
                        ? '${item.practiceAccuracy}%'
                        : '—',
                    item.practiceQuestionsAttempted > 0 ? _kBlue : pal.sub,
                  ),
                  _miniStat(
                    Icons.timer_outlined,
                    item.examAttempts > 0 ? '${item.examAverageScore}%' : '—',
                    item.examAttempts > 0 ? _kOrange : pal.sub,
                  ),
                  _miniStat(
                    Icons.smart_display_outlined,
                    '${item.videosWatched}',
                    item.videosWatched > 0 ? _kPurple : pal.sub,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBar(double value, Color color, double height) {
    final double v = value < 0 ? 0 : (value > 1 ? 1 : value);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: v),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (_, val, __) => LinearProgressIndicator(
          value: val,
          minHeight: height,
          backgroundColor: color.withValues(alpha: 0.14),
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      ),
    );
  }

  Widget _miniStat(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 2: BY SUBJECT
  // ---------------------------------------------------------------------------
  Widget _buildSubjectCardsView(_Palette pal) {
    if (_subjectList.isEmpty) return _buildEmptyState(pal);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: _subjectList.map((item) {
        final Color color = _subjectColor(item.subject);
        final int mastery = _pct(item.compositeMastery.round());

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: pal.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: pal.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _showSubjectDetailBottomSheet(pal, item),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(_subjectIcon(item.subject),
                            color: color, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.subject,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: pal.text,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              pal.isAm
                                  ? '${item.grade}ኛ ክፍል ሥርዓተ ትምህርት'
                                  : 'Grade ${item.grade} Curriculum',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: pal.sub,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '$mastery%',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildBar(mastery / 100.0, color, 7),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _statTile(
                          pal,
                          pal.t('ማስታወሻ', 'Notes'),
                          '${item.notesDownloaded}/${item.totalUnits}',
                          Icons.picture_as_pdf_outlined,
                          item.notesDownloaded > 0 ? _kGreen : pal.sub,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _statTile(
                          pal,
                          pal.t('ልምምድ', 'Practice'),
                          item.practiceQuestionsAttempted > 0
                              ? '${item.practiceAccuracy}%'
                              : '—',
                          Icons.track_changes_outlined,
                          item.practiceQuestionsAttempted > 0
                              ? _kBlue
                              : pal.sub,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _statTile(
                          pal,
                          pal.t('ፈተና', 'Exams'),
                          item.examAttempts > 0
                              ? '${item.examAverageScore}%'
                              : '—',
                          Icons.timer_outlined,
                          item.examAttempts > 0 ? _kOrange : pal.sub,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _statTile(
                          pal,
                          pal.t('ቪዲዮ', 'Videos'),
                          '${item.videosWatched}',
                          Icons.smart_display_outlined,
                          item.videosWatched > 0 ? _kPurple : pal.sub,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _statTile(
    _Palette pal,
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 10,
                color: pal.sub,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 3: GOALS & TIPS
  // ---------------------------------------------------------------------------
  Widget _buildGoalsAndTipsView(_Palette pal) {
    SubjectProgressModel? weakest;
    for (final s in _subjectList) {
      if (weakest == null || s.compositeMastery < weakest.compositeMastery) {
        weakest = s;
      }
    }

    final Color tipBg = pal.isLight
        ? const Color(0xFFEFF6FF)
        : _kBlue.withValues(alpha: 0.14);
    final Color tipBorder =
        pal.isLight ? const Color(0xFFBFDBFE) : _kBlue.withValues(alpha: 0.35);
    final Color tipTitle = pal.isLight ? const Color(0xFF1E3A8A) : Colors.white;
    final Color tipBody =
        pal.isLight ? const Color(0xFF1E40AF) : const Color(0xFFBFDBFE);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (weakest != null) _buildFocusCard(pal, weakest),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tipBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tipBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.psychology_rounded, color: _kBlue, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pal.t('የብቃት ማሻሻያ ምክር', 'Personalized Exam Strategy'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: tipTitle,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pal.t(
                        'በብሄራዊ ፈተና ከፍተኛ ውጤት ለማስመዝገብ በመጀመሪያ የማጠቃለያ ማስታወሻዎችን ያንብቡ፤ በመቀጠል በምዕራፍ ደረጃ የልምምድ ጥያቄዎችን ሰርተው በፈተና ሞድ ራስዎን ይፈትሹ።',
                        'To achieve distinction in national exams: first download chapter short notes, practice questions in study mode, and complete timed exam mode tests.',
                      ),
                      style: TextStyle(fontSize: 12, color: tipBody, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildActionStepTile(
          pal,
          step: '1',
          title: pal.t('የምዕራፍ ማጠቃለያ ማስታወሻዎችን ያውርዱ',
              'Download Chapter Short Notes'),
          desc: pal.t('ያለ ኢንተርኔት ከመስመር ውጭ ሆነው በማንኛውም ሰዓት ያንብቡ።',
              'Read curriculum notes offline 100% without data.'),
          color: _kBlue,
        ),
        const SizedBox(height: 10),
        _buildActionStepTile(
          pal,
          step: '2',
          title: pal.t('የልምምድ ጥያቄዎችን በየቀኑ ይስሩ',
              'Practice Chapter Quizzes Daily'),
          desc: pal.t('መልሶችን ከዝርዝር ማብራሪያና ቀመሮች ጋር ይመልከቱ።',
              'Instant explanations and step-by-step math formulas.'),
          color: _kGreen,
        ),
        const SizedBox(height: 10),
        _buildActionStepTile(
          pal,
          step: '3',
          title: pal.t('በፈተና ሞድ ፍጥነትዎን ይለኩ', 'Test Under Timed Exam Mode'),
          desc: pal.t('ትክክለኛውን የብሄራዊ ፈተና ሰዓት በመጠበቅ ራስዎን ያዘጋጁ።',
              'Strict time limits to simulate real Ethiopian national exams.'),
          color: _kOrange,
        ),
      ],
    );
  }

  /// "Focus on your weakest subject" call-to-action.
  Widget _buildFocusCard(_Palette pal, SubjectProgressModel weakest) {
    final Color color = _subjectColor(weakest.subject);
    final int mastery = _pct(weakest.compositeMastery.round());

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(_subjectIcon(weakest.subject), color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pal.t('ዛሬ ትኩረት ይስጡ', 'Focus on today'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: pal.sub,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${weakest.subject} • $mastery%',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: pal.text,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: color,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            onPressed: () => _openSubject(weakest),
            child: Text(
              pal.t('ጀምር', 'Start'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionStepTile(
    _Palette pal, {
    required String step,
    required String title,
    required String desc,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: pal.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              step,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: pal.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: TextStyle(fontSize: 11.5, color: pal.sub, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SUBJECT DETAIL SHEET
  // ---------------------------------------------------------------------------
  void _showSubjectDetailBottomSheet(_Palette pal, SubjectProgressModel item) {
    final Color color = _subjectColor(item.subject);
    final IconData icon = _subjectIcon(item.subject);
    final int mastery = _pct(item.compositeMastery.round());

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          decoration: BoxDecoration(
            color: pal.cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: pal.sub.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(icon, color: color, size: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.subject,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                color: pal.text,
                              ),
                            ),
                            Text(
                              pal.isAm
                                  ? '$_selectedGradeኛ ክፍል'
                                  : 'Grade $_selectedGrade',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: pal.sub,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '$mastery%',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _buildBar(mastery / 100.0, color, 8),
                  const SizedBox(height: 4),
                  Text(
                    pal.t('አጠቃላይ ብቃት', 'Overall mastery') +
                        ' • ' +
                        _masteryLabel(pal, mastery),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: pal.sub,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: pal.surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        _buildModalMetricRow(
                          pal,
                          icon: Icons.picture_as_pdf_rounded,
                          color: _kBlue,
                          label: pal.t('የወረዱ ማጠቃለያዎች', 'Short Notes Downloaded'),
                          value:
                              '${item.notesDownloaded} / ${item.totalUnits} ${pal.t('ምዕራፍ', 'Units')}',
                        ),
                        Divider(height: 16, color: pal.border),
                        _buildModalMetricRow(
                          pal,
                          icon: Icons.assignment_turned_in_rounded,
                          color: _kGreen,
                          label: pal.t('የልምምድ ጥያቄዎች', 'Practice Questions'),
                          value: item.practiceQuestionsAttempted > 0
                              ? '${item.practiceQuestionsAttempted} (${item.practiceAccuracy}%)'
                              : pal.t('ያልተሞከረ', 'Not started'),
                        ),
                        Divider(height: 16, color: pal.border),
                        _buildModalMetricRow(
                          pal,
                          icon: Icons.timer_rounded,
                          color: _kOrange,
                          label: pal.t('የሞዴልና ብሔራዊ ፈተናዎች', 'Mock & National Exams'),
                          value: item.examAttempts > 0
                              ? '${item.examAttempts} • ${item.examAverageScore}%'
                              : pal.t('ያልተሞከረ', 'Not started'),
                        ),
                        Divider(height: 16, color: pal.border),
                        _buildModalMetricRow(
                          pal,
                          icon: Icons.smart_display_rounded,
                          color: _kPurple,
                          label: pal.t('የታዩ ቪዲዮዎች', 'Video Lessons Watched'),
                          value: '${item.videosWatched}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: Text(
                      pal.t('ማስታወሻና ጥያቄዎች', 'Study Notes & Questions'),
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13.5),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openSubject(item);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildModalMetricRow(
    _Palette pal, {
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: pal.sub,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: pal.text,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT CARD DIALOG
  // ---------------------------------------------------------------------------
  Future<void> _showReportCardDialog(_Palette pal) async {
    final prefs = await SharedPreferences.getInstance();
    final String name = prefs.getString('user_fullName') ??
        prefs.getString('user_name') ??
        pal.t('ተማሪ', 'Student');
    final int overall = _pct(_int('overallMastery'));
    final int totalNotes = _int('totalNotesDownloaded');
    final int totalQs = _int('totalQuestionsSolved');
    final int streak = _int('studyStreakDays', 1);

    if (!mounted) return;

    Widget summary(String value, String label, Color color) {
      return Expanded(
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: pal.sub,
              ),
            ),
          ],
        ),
      );
    }

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: pal.cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          contentPadding: const EdgeInsets.all(20),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: _kBlue,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.school_rounded,
                        color: Colors.white, size: 32),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    pal.t('የተማሪ ትምህርት ሪፖርት', 'STUDENT PROGRESS REPORT'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      color: _kBlue,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: pal.text,
                    ),
                  ),
                  Text(
                    pal.isAm ? '$_selectedGradeኛ ክፍል' : 'Grade $_selectedGrade',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: pal.sub,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    decoration: BoxDecoration(
                      color: _kGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _kGreen),
                    ),
                    child: Row(
                      children: [
                        summary('$overall%', pal.t('ብቃት', 'Mastery'),
                            const Color(0xFF059669)),
                        summary('$totalNotes', pal.t('ማስታወሻ', 'Notes'), _kBlue),
                        summary('$totalQs', pal.t('ጥያቄ', 'Qs'), _kOrange),
                        summary(pal.isAm ? '$streak ቀን' : '$streak d',
                            pal.t('ተከታታይ', 'Streak'), _kPurple),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ..._subjectList.map((s) {
                    final int m = _pct(s.compositeMastery.round());
                    final String letter = _letterGrade(m);
                    final Color lc = m >= 70 ? _kGreen : _kAmber;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.subject,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: pal.text,
                              ),
                            ),
                          ),
                          Text(
                            '$m%',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: pal.sub,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 26,
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: lc.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              letter,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: lc,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        pal.t('ዝጋ', 'Close'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Standalone route wrapper (for drawer navigation if opened directly)
class StudentProgressScreen extends StatelessWidget {
  final int initialGrade;
  final bool isDarkMode;
  final String languageCode;

  const StudentProgressScreen({
    super.key,
    this.initialGrade = 12,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  Widget build(BuildContext context) {
    final bool isAm = languageCode == 'am';
    final bool isLight = !isDarkMode;
    final Color bgColor =
        isLight ? const Color(0xFFF4F7FB) : const Color(0xFF0F172A);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: buildModernAppBar(
        context,
        isLight: isLight,
        title: isAm ? 'የትምህርት እድገት እና ብቃት' : 'Student Learning Progress',
        subtitle: isAm ? 'ዳታቤዝ ተገናኝቷል • Live Sync' : 'Database Connected • Live Sync',
        showLiveDot: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(14),
          child: StudentProgressDashboard(
            initialGrade: initialGrade,
            isDarkMode: isDarkMode,
            languageCode: languageCode,
            embedded: false,
          ),
        ),
      ),
    );
  }
}
