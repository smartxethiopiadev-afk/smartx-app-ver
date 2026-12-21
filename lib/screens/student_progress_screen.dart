import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/student_progress_service.dart';
import 'unit_selection_screen.dart';

class StudentProgressScreen extends StatefulWidget {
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
  State<StudentProgressScreen> createState() => _StudentProgressScreenState();
}

class _StudentProgressScreenState extends State<StudentProgressScreen> {
  late int _grade = widget.initialGrade;
  Map<String, dynamic> _data = {};
  List<SubjectProgressModel> _subjects = [];
  bool _loading = true;

  static const _blue = Color(0xFF5B8DEF);
  static const _green = Color(0xFF4DBA8B);
  static const _amber = Color(0xFFE9A94F);
  static const _purple = Color(0xFF9B87E0);

  bool get _dark => widget.isDarkMode;
  String _t(String en, String am) => widget.languageCode == 'am' ? am : en;
  Color get _text => _dark ? Colors.white : const Color(0xFF1E293B);
  Color get _sub => _dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  Color get _card => _dark ? const Color(0xFF1E293B) : Colors.white;
  Color get _track => _dark ? const Color(0xFF334155) : const Color(0xFFEDF1F7);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final grade = _grade;
    setState(() => _loading = true);
    try {
      final data = await StudentProgressService.loadFullStudentProgress(grade);
      if (!mounted || grade != _grade) return;
      setState(() {
        _data = data;
        _subjects =
            data['subjectProgressList'] as List<SubjectProgressModel>? ?? [];
      });
    } catch (e) {
      debugPrint('[StudentProgressScreen] load error: $e');
    }
    if (mounted && grade == _grade) setState(() => _loading = false);
  }

  int _n(String key) => (_data[key] as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          _dark ? const Color(0xFF0F172A) : const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: BackButton(color: _text),
        title: Text(
          _t('My Progress', 'የእኔ እድገት'),
          style: GoogleFonts.plusJakartaSans(
              fontSize: 17, fontWeight: FontWeight.w800, color: _text),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            Row(children: [for (final g in [9, 10, 11, 12]) _gradeChip(g)]),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(60),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              _overview(),
              _panel(_t('Mastery by subject', 'ብቃት በትምህርት'), _barChart()),
              _panel(
                _t('Practice vs Exam', 'ልምምድ እና ፈተና'),
                _compareChart(),
              ),
              _panel(_t('Subjects', 'ትምህርቶች'), _subjectList()),
            ],
          ],
        ),
      ),
    );
  }

  Widget _gradeChip(int g) {
    final selected = g == _grade;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (selected) return;
          _grade = g;
          _load();
        },
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? _blue : _card,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text('G$g',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : _sub)),
        ),
      ),
    );
  }

  Widget _panel(String title, Widget child) => Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: _card, borderRadius: BorderRadius.circular(20)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: _text)),
            const SizedBox(height: 14),
            child,
          ],
        ),
      );

  Widget _overview() {
    final mastery = _n('overallMastery');
    return _panel(
      _t('Overview', 'አጠቃላይ'),
      Row(
        children: [
          SizedBox(
            width: 112,
            height: 112,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: mastery / 100,
                  strokeWidth: 11,
                  strokeCap: StrokeCap.round,
                  color: _blue,
                  backgroundColor: _track,
                ),
                Center(
                  child: Text('$mastery%',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: _text)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              children: [
                _stat(_amber, _t('Day streak', 'ተከታታይ ቀን'),
                    '${_n('studyStreakDays')}'),
                _stat(_blue, _t('Questions', 'ጥያቄዎች'),
                    '${_n('totalQuestionsSolved')}'),
                _stat(_green, _t('Exam average', 'የፈተና አማካይ'),
                    '${_n('overallExamAvg')}%'),
                _stat(_purple, _t('Saved notes', 'የወረዱ ኖቶች'),
                    '${_n('totalNotesDownloaded')}'),
                _stat(_sub, _t('Saved videos', 'የወረዱ ቪዲዮዎች'),
                    '${_n('totalVideosOffline')}'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(Color color, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            CircleAvatar(radius: 4, backgroundColor: color),
            const SizedBox(width: 8),
            Expanded(
                child: Text(label,
                    style: TextStyle(fontSize: 12, color: _sub))),
            Text(value,
                style: TextStyle(fontWeight: FontWeight.w800, color: _text)),
          ],
        ),
      );

  String _short(String s) => s.length > 4 ? s.substring(0, 4) : s;

  Widget _bar(int percent, Color color, double width) => Container(
        width: width,
        height: 4 + percent.clamp(0, 100) * 1.1,
        decoration: BoxDecoration(
          color: percent > 0 ? color : _track,
          borderRadius: BorderRadius.circular(6),
        ),
      );

  Widget _columns(Widget Function(SubjectProgressModel) bars) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final s in _subjects)
              SizedBox(
                width: 46,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    bars(s),
                    const SizedBox(height: 6),
                    Text(_short(s.subject),
                        style: TextStyle(fontSize: 10.5, color: _sub)),
                  ],
                ),
              ),
          ],
        ),
      );

  Widget _barChart() => _columns((s) => Column(
        children: [
          Text('${s.compositeMastery}',
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: _text)),
          const SizedBox(height: 4),
          _bar(s.compositeMastery, _blue, 18),
        ],
      ));

  Widget _compareChart() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _columns((s) => Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _bar(s.practiceAccuracy, _green, 10),
                  const SizedBox(width: 3),
                  _bar(s.examAverageScore, _amber, 10),
                ],
              )),
          const SizedBox(height: 12),
          Wrap(spacing: 16, children: [
            _legend(_green, _t('Practice %', 'ልምምድ %')),
            _legend(_amber, _t('Exam %', 'ፈተና %')),
          ]),
        ],
      );

  Widget _legend(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(radius: 4, backgroundColor: color),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 11.5, color: _sub)),
        ],
      );

  Widget _subjectList() => Column(
        children: [
          for (final s in _subjects)
            InkWell(
              onTap: () => _openSubject(s.subject),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(s.subject,
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, color: _text)),
                        ),
                        Text('${s.compositeMastery}%',
                            style: TextStyle(fontSize: 12, color: _sub)),
                        Icon(Icons.chevron_right_rounded, color: _sub),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: s.compositeMastery / 100,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(6),
                      color: _blue,
                      backgroundColor: _track,
                    ),
                  ],
                ),
              ),
            ),
        ],
      );

  void _openSubject(String subject) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UnitSelectionScreen(
          grade: _grade,
          subjectId: subject.toLowerCase(),
          enTitle: subject,
          amTitle: subject,
          color: _blue,
          icon: const Icon(Icons.menu_book_rounded,
              color: Colors.white, size: 24),
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          onToggleTheme: () {},
          onToggleLanguage: () {},
        ),
      ),
    ).then((_) {
      if (mounted) _load();
    });
  }
}
