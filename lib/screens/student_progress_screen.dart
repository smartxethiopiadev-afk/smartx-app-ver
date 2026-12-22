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
    final overall = _subjects.isEmpty ? 0 : _subjects.fold<int>(0, (a, s) => a + s.compositeMastery.toInt()) ~/ _subjects.length;
    return Scaffold(
      backgroundColor: _dark ? const Color(0xFF0F172A) : const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: BackButton(color: _text),
        title: Text(_t('My Progress', 'የእኔ እድገት'), style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w800, color: _text)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            Row(children: [
              for (final g in [9, 10, 11, 12])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip(
                      label: Center(child: Text('G$g')),
                      showCheckmark: false,
                      selected: g == _grade,
                      selectedColor: _blue,
                      backgroundColor: _card,
                      labelStyle: TextStyle(fontWeight: FontWeight.w800, color: g == _grade ? Colors.white : _sub),
                      onSelected: (_) {
                        if (g == _grade) return;
                        _grade = g;
                        _load();
                      },
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(padding: EdgeInsets.all(60), child: Center(child: CircularProgressIndicator()))
            else ...[
              _box(Row(children: [
                SizedBox(
                  width: 84,
                  height: 84,
                  child: Stack(fit: StackFit.expand, children: [
                    CircularProgressIndicator(value: overall / 100, strokeWidth: 9, color: _green, backgroundColor: _track),
                    Center(child: Text('$overall%', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _text))),
                  ]),
                ),
                const SizedBox(width: 18),
                Expanded(child: Text(_t('Overall mastery, Grade $_grade', 'አጠቃላይ ብቃት፣ $_grade ክፍል'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _text))),
              ])),
              if (_subjects.isEmpty)
                _box(Text(_t('No progress yet. Start studying!', 'ገና ምንም እድገት የለም። ማጥናት ጀምር!'), style: TextStyle(color: _sub))),
              for (final s in _subjects)
                _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(s.subject, style: TextStyle(fontWeight: FontWeight.w800, color: _text))),
                    Text('${s.compositeMastery}%', style: const TextStyle(fontWeight: FontWeight.w900, color: _blue)),
                  ]),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(value: s.compositeMastery / 100, minHeight: 7, borderRadius: BorderRadius.circular(8), color: _blue, backgroundColor: _track),
                  const SizedBox(height: 10),
                  Text('${_t('Practice', 'ልምምድ')} ${s.practiceAccuracy}%   •   ${_t('Exam', 'ፈተና')} ${s.examAverageScore}%', style: TextStyle(fontSize: 12.5, color: _sub)),
                ])),
            ],
          ],
        ),
      ),
    );
  }

  Widget _box(Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(18)),
        child: child,
      );
}
