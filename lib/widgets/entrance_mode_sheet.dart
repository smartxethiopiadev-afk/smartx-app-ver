import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../models/entrance_exam_models.dart';

/// Asks how the exam should be taken. Returns null when dismissed.
Future<EntranceExamConfig?> showEntranceModeSheet(
  BuildContext context, {
  required EntranceSubjectMeta subject,
  required bool isDarkMode,
  required String languageCode,
  required bool hasFullAccess,
}) {
  return showModalBottomSheet<EntranceExamConfig>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDarkMode ? const Color(0xFF0F172A) : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (_) => _ModeSheet(
      subject: subject,
      isDark: isDarkMode,
      isAm: languageCode == 'am',
      hasFullAccess: hasFullAccess,
    ),
  );
}

class _ModeSheet extends StatefulWidget {
  final EntranceSubjectMeta subject;
  final bool isDark;
  final bool isAm;
  final bool hasFullAccess;

  const _ModeSheet({
    required this.subject,
    required this.isDark,
    required this.isAm,
    required this.hasFullAccess,
  });

  @override
  State<_ModeSheet> createState() => _ModeSheetState();
}

class _ModeSheetState extends State<_ModeSheet> {
  static const Color _gold = Color(0xFFF59E0B);
  static const Color _blue = Color(0xFF2563EB);

  bool? _competition;
  int? _limit;
  bool _shuffle = false;
  bool _feedback = true;
  bool _timed = false;

  String _t(String en, String am) => widget.isAm ? am : en;

  Color get _text => widget.isDark ? Colors.white : const Color(0xFF0F172A);
  Color get _sub =>
      widget.isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  void _start() {
    Navigator.of(context).pop(
      _competition == true
          ? const EntranceExamConfig.competition()
          : EntranceExamConfig.practice(
              questionLimit: _limit,
              shuffle: _shuffle,
              instantFeedback: _feedback,
              timed: _timed,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _sub.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.isAm
                    ? widget.subject.amharicName
                    : widget.subject.name,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  color: _text,
                ),
              ),
              Text(
                _t('How do you want to take this exam?',
                    'ፈተናውን እንዴት መውሰድ ይፈልጋሉ?'),
                style: TextStyle(fontSize: 13, color: _sub),
              ),
              const SizedBox(height: 16),
              _modeCard(
                selected: _competition == true,
                color: _gold,
                icon: Icons.emoji_events_rounded,
                title: _t('For Competition', 'ለውድድር'),
                desc: _t('Ranked on the leaderboard', 'በደረጃ ሰንጠረዥ ይወዳደራሉ'),
                onTap: () => setState(() => _competition = true),
              ),
              const SizedBox(height: 10),
              _modeCard(
                selected: _competition == false,
                color: _blue,
                icon: Icons.school_rounded,
                title: _t('For Practice', 'ለልምምድ'),
                desc: _t('Breaks, instant answers, your pace',
                    'እረፍት፣ ወዲያው መልስ፣ በራስዎ ፍጥነት'),
                onTap: () => setState(() => _competition = false),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                alignment: Alignment.topCenter,
                child: _competition == null
                    ? const SizedBox(width: double.infinity)
                    : _competition!
                        ? _competitionRules()
                        : _practiceOptions(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _competition == null ? null : _start,
                  icon: const Icon(Icons.play_arrow_rounded, size: 26),
                  label: Text(
                    _t('Start Exam', 'ፈተና ጀምር'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _competition == true ? _gold : _blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeCard({
    required bool selected,
    required Color color,
    required IconData icon,
    required String title,
    required String desc,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color.withValues(alpha: selected ? 0.16 : 0.06),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: color.withValues(alpha: selected ? 1 : 0.3),
              width: selected ? 2 : 1.2,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, color.withValues(alpha: 0.7)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: _text,
                      ),
                    ),
                    Text(desc, style: TextStyle(fontSize: 12, color: _sub)),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: color,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _competitionRules() {
    Widget rule(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 9),
          child: Row(
            children: [
              Icon(icon, size: 17, color: _gold),
              const SizedBox(width: 9),
              Expanded(
                child:
                    Text(text, style: TextStyle(fontSize: 12.5, color: _text)),
              ),
            ],
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        children: [
          rule(Icons.timer_rounded,
              _t('1 minute per question, no pause', 'ለአንድ ጥያቄ 1 ደቂቃ፤ እረፍት የለም')),
          rule(Icons.cloud_upload_rounded,
              _t('Your best score is saved online', 'ምርጥ ውጤትዎ ኦንላይን ይቀመጣል')),
          rule(Icons.wifi_off_rounded,
              _t('Offline results sync later', 'ያለ ኢንተርኔት የሠሩት በኋላ ይላካል')),
        ],
      ),
    );
  }

  Widget _practiceOptions() {
    Widget toggle(String title, bool value, ValueChanged<bool> onChanged) =>
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _text,
            ),
          ),
          value: value,
          onChanged: onChanged,
        );

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The free preview is fixed to the first questions of the set.
          if (widget.hasFullAccess) ...[
            Text(
              _t('Number of questions', 'የጥያቄ ብዛት'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: _sub,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final n in const <int?>[10, 25, 50, null])
                  ChoiceChip(
                    label: Text(n?.toString() ?? _t('All', 'ሁሉም')),
                    selected: _limit == n,
                    onSelected: (_) => setState(() => _limit = n),
                  ),
              ],
            ),
            toggle(_t('Shuffle questions', 'ጥያቄዎቹን ቀላቅል'), _shuffle,
                (v) => setState(() => _shuffle = v)),
          ],
          toggle(
              _t('Show answer and explanation instantly',
                  'መልስና ማብራሪያ ወዲያው አሳይ'),
              _feedback,
              (v) => setState(() => _feedback = v)),
          toggle(_t('Countdown timer', 'የሰዓት ቆጠራ'), _timed,
              (v) => setState(() => _timed = v)),
        ],
      ),
    );
  }
}
