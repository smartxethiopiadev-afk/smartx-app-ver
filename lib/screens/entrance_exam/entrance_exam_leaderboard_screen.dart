import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/entrance_exam_models.dart';
import '../../services/entrance_exam_service.dart';
import '../../services/screen_security_service.dart';

class EntranceExamLeaderboardScreen extends StatefulWidget {
  final String initialSubject;
  final String? streamFilter;
  final bool isDarkMode;
  final String languageCode;
  final bool embedded;

  const EntranceExamLeaderboardScreen({
    super.key,
    this.initialSubject = 'All',
    this.streamFilter,
    required this.isDarkMode,
    required this.languageCode,
    this.embedded = false,
  });

  @override
  State<EntranceExamLeaderboardScreen> createState() =>
      _EntranceExamLeaderboardScreenState();
}

class _EntranceExamLeaderboardScreenState
    extends State<EntranceExamLeaderboardScreen> {
  late String _subject = widget.initialSubject;
  /// 'All', 'Natural' or 'Social'.
  late String _stream = widget.streamFilter ?? 'All';
  EntranceLeaderboardResult _result = const EntranceLeaderboardResult();
  bool _isLoading = true;
  int _request = 0;

  static const Color _gold = Color(0xFFF59E0B);
  static const Color _silver = Color(0xFF94A3B8);
  static const Color _bronze = Color(0xFFC2763A);

  bool get _isDark => widget.isDarkMode;
  bool get _isAm => widget.languageCode == 'am';
  bool get _combined => _subject == 'All';
  String _t(String en, String am) => _isAm ? am : en;

  Color get _text => _isDark ? Colors.white : const Color(0xFF0F172A);
  Color get _sub =>
      _isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  Color get _card => _isDark ? const Color(0xFF111827) : Colors.white;

  @override
  void initState() {
    super.initState();
    ScreenSecurityService.enable(); // block screenshots & screen recording
    _load();
  }

  @override
  void dispose() {
    ScreenSecurityService.disable();
    super.dispose();
  }

  Future<void> _load() async {
    // Only the answer to the newest filter choice is shown.
    final request = ++_request;
    setState(() => _isLoading = true);
    final result = await EntranceExamService.fetchLiveLeaderboard(
      subject: _subject,
      streamFilter: _stream,
    );
    if (!mounted || request != _request) return;
    setState(() {
      _result = result;
      _isLoading = false;
    });
  }

  String _score(EntranceLeaderboardEntry e) =>
      _combined ? '${e.points}' : '${e.scorePercent}%';

  String _detail(EntranceLeaderboardEntry e) => _combined
      ? _t('${e.subjectsCount} subject(s) · ${e.formattedTime}',
          '${e.subjectsCount} ትምህርት · ${e.formattedTime}')
      : '${e.correctCount}/${e.totalQuestions} · ${e.formattedTime}';

  @override
  Widget build(BuildContext context) {
    final me = _result.currentUserEntry;
    return Scaffold(
      backgroundColor:
          _isDark ? const Color(0xFF090E1A) : const Color(0xFFF3F6FB),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            _header(),
            _subjectChips(),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(onRefresh: _load, child: _content()),
            ),
            if (!_isLoading && me != null) _myBar(me),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: EdgeInsets.fromLTRB(
        12,
        widget.embedded ? 12 : MediaQuery.of(context).padding.top + 6,
        12,
        14,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF312E81), Color(0xFF4F46E5), Color(0xFF0284C7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (!widget.embedded)
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white, size: 20),
                ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t('Leaderboard', 'የደረጃ ሰንጠረዥ'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      _combined
                          ? _t('Total points · ties go to the faster time',
                              'ጠቅላላ ነጥብ · እኩል ከሆነ ፈጣኑ ይቀድማል')
                          : _t('Best score · ties go to the faster time',
                              'ምርጥ ውጤት · እኩል ከሆነ ፈጣኑ ይቀድማል'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.white.withValues(alpha: 0.82),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: _t('Refresh', 'አድስ'),
                onPressed: _isLoading ? null : _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final s in const ['All', 'Natural', 'Social'])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: GestureDetector(
                      onTap: () {
                        if (s == _stream) return;
                        _stream = s;
                        _subject = 'All';
                        _load();
                      },
                      child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: s == _stream
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          s == 'All'
                              ? _t('All', 'ሁሉም')
                              : s == 'Natural'
                                  ? _t('Natural', 'ተፈጥሮ')
                                  : _t('Social', 'ማህበራዊ'),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: s == _stream
                                ? const Color(0xFF312E81)
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _subjectChips() {
    final names = <String>{
      'All',
      for (final stream in EntranceStream.values)
        if (_stream == 'All' || stream.key == _stream)
          ...EntranceSubjectMeta.subjectsForStream(stream).map((s) => s.name),
    }.toList();
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        itemCount: names.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => ChoiceChip(
          showCheckmark: false,
          label: Text(names[i] == 'All' ? _t('All', 'ሁሉም') : names[i]),
          selected: _subject == names[i],
          selectedColor: const Color(0xFF4F46E5),
          backgroundColor: _card,
          labelStyle: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: _subject == names[i] ? Colors.white : _text,
          ),
          onSelected: (_) {
            _subject = names[i];
            _load();
          },
        ),
      ),
    );
  }

  Widget _content() {
    if (_result.isOffline) {
      return _message(
        Icons.wifi_off_rounded,
        _t('No internet', 'ኢንተርኔት የለም'),
        _t('Turn on data or Wi-Fi to see the rankings.',
            'ደረጃውን ለማየት ኢንተርኔት ያብሩ።'),
      );
    }
    if (_result.hasError) {
      return _message(
        Icons.cloud_off_rounded,
        _t('Could not load rankings', 'ደረጃውን ማምጣት አልተቻለም'),
        _t('Please try again in a moment.', 'ትንሽ ቆይተው ይሞክሩ።'),
      );
    }
    final entries = _result.entries;
    if (entries.isEmpty) {
      return _message(
        Icons.emoji_events_outlined,
        _t('No scores yet', 'ገና ውጤት የለም'),
        _t('Take an exam "For Competition" and be the first.',
            '"ለውድድር" ፈተና ወስደው የመጀመሪያ ይሁኑ።'),
      );
    }

    final rest = entries.skip(3).toList();
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
      itemCount: rest.length + 2,
      itemBuilder: (_, i) {
        if (i == 0) return _podium(entries.take(3).toList());
        if (i == 1) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
            child: Text(
              _t('${_result.totalParticipants} students ranked',
                  '${_result.totalParticipants} ተማሪዎች'),
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w800, color: _sub),
            ),
          );
        }
        return _row(rest[i - 2]);
      },
    );
  }

  Widget _podium(List<EntranceLeaderboardEntry> top) {
    Widget step(int place, double height, Color color) {
      if (place >= top.length) return const Expanded(child: SizedBox());
      final e = top[place];
      final name = e.studentName.trim();
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: place == 0 ? 30 : 24,
                backgroundColor: color,
                child: Text(
                  name.isEmpty
                      ? '?'
                      : String.fromCharCode(name.runes.first).toUpperCase(),
                  style: TextStyle(
                    fontSize: place == 0 ? 24 : 19,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                e.isCurrentUser ? _t('You', 'እርስዎ') : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: _text),
              ),
              Text(
                _detail(e),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: _sub),
              ),
              const SizedBox(height: 6),
              Container(
                height: height,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, color.withValues(alpha: 0.25)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      children: [
                        Text(
                          '#${e.rank}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              color: Colors.white),
                        ),
                        Text(
                          _score(e),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        step(1, 84, _silver),
        step(0, 112, _gold),
        step(2, 66, _bronze),
      ],
    );
  }

  Widget _row(EntranceLeaderboardEntry e) {
    const blue = Color(0xFF4F46E5);
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: e.isCurrentUser ? blue.withValues(alpha: 0.14) : _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: e.isCurrentUser ? blue : _sub.withValues(alpha: 0.16),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 42,
            child: Text(
              '#${e.rank}',
              style: TextStyle(fontWeight: FontWeight.w900, color: _sub),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.isCurrentUser
                      ? '${e.studentName} (${_t('You', 'እርስዎ')})'
                      : e.studentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: _text,
                  ),
                ),
                Text(_detail(e), style: TextStyle(fontSize: 11.5, color: _sub)),
              ],
            ),
          ),
          Text(
            _score(e),
            style: GoogleFonts.plusJakartaSans(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: const Color(0xFF10B981),
            ),
          ),
        ],
      ),
    );
  }

  Widget _myBar(EntranceLeaderboardEntry me) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        18,
        12,
        18,
        12 + (widget.embedded ? 0 : MediaQuery.of(context).padding.bottom),
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF4F46E5), Color(0xFF0284C7)],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Row(
        children: [
          Text(
            '#${me.rank}',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  me.isPendingLocal
                      ? _t('Your rank (not sent yet)', 'የእርስዎ ደረጃ (ገና አልተላከም)')
                      : _t('Your rank', 'የእርስዎ ደረጃ'),
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, color: Colors.white),
                ),
                Text(
                  _detail(me),
                  style: const TextStyle(
                      fontSize: 11.5, color: Color(0xFFE0F2FE)),
                ),
              ],
            ),
          ),
          Text(
            _score(me),
            style: GoogleFonts.plusJakartaSans(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  /// Scrollable so that pull-to-refresh also works on empty and error states.
  Widget _message(IconData icon, String title, String body) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 30),
        Icon(icon, size: 60, color: _sub),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 18, fontWeight: FontWeight.w900, color: _text),
        ),
        const SizedBox(height: 8),
        Text(body,
            textAlign: TextAlign.center, style: TextStyle(color: _sub)),
        const SizedBox(height: 18),
        Center(
          child: ElevatedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(_t('Try again', 'እንደገና ሞክር')),
          ),
        ),
      ],
    );
  }
}
