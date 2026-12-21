import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../models/entrance_exam_models.dart';
import '../screens/entrance_exam/entrance_exam_leaderboard_screen.dart';
import '../services/entrance_exam_service.dart';

/// Account-tab card: shows the student's own Grade 12 entrance result,
/// the current top 3, and opens the full leaderboard.
class AccountLeaderboardCard extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;

  const AccountLeaderboardCard({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  State<AccountLeaderboardCard> createState() => _AccountLeaderboardCardState();
}

class _AccountLeaderboardCardState extends State<AccountLeaderboardCard> {
  bool _loading = true;
  bool _offline = false;
  bool _failed = false;
  List<EntranceLeaderboardEntry> _top = [];
  EntranceLeaderboardEntry? _me;
  int _total = 0;

  static const Color _gold = Color(0xFFF59E0B);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final res = await EntranceExamService.fetchLiveLeaderboard(
        subject: 'All',
        limit: 50,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _offline = res.isOffline;
        _failed = res.hasError;
        _top = res.entries.take(3).toList();
        _me = res.currentUserEntry;
        _total = res.totalParticipants;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _openFull() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EntranceExamLeaderboardScreen(
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
        ),
      ),
    );
  }

  Color _medal(int rank) {
    switch (rank) {
      case 1:
        return const Color(0xFFF59E0B);
      case 2:
        return const Color(0xFF94A3B8);
      default:
        return const Color(0xFFB45309);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';
    final Color cardBg = dark ? const Color(0xFF1E293B) : Colors.white;
    final Color border = dark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color text = dark ? Colors.white : const Color(0xFF0F172A);
    final Color sub = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.2 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _header(isAm),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: _body(isAm, dark, text, sub, border),
          ),
        ],
      ),
    );
  }

  Widget _header(bool isAm) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 6, 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF59E0B), Color(0xFFB45309)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.emoji_events_rounded,
                color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Leaderboard',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                Text(
                  isAm ? 'የ12ኛ ክፍል ውጤት' : 'Grade 12 results',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isAm ? 'አድስ' : 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _body(bool isAm, bool dark, Color text, Color sub, Color border) {
    if (_loading) {
      return const SizedBox(
        height: 90,
        child: Center(
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 3, color: _gold),
          ),
        ),
      );
    }

    if (_offline || _failed) {
      return Column(
        children: [
          Text(
            _offline
                ? (isAm
                    ? 'ደረጃዎችን ለማየት ኢንተርኔት ያብሩ።'
                    : 'Turn on internet to see live rankings.')
                : (isAm
                    ? 'ደረጃዎችን ማምጣት አልተቻለም። እንደገና ይሞክሩ።'
                    : 'Could not load rankings. Try again.'),
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13, fontWeight: FontWeight.w600, color: sub),
          ),
          const SizedBox(height: 10),
          _actionButton(isAm ? 'እንደገና ሞክር' : 'Retry', _load),
        ],
      );
    }

    final me = _me;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _myResult(me, isAm, dark, text, sub),
        if (_top.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            isAm ? 'ምርጥ 3' : 'Top 3',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13, fontWeight: FontWeight.w900, color: text),
          ),
          const SizedBox(height: 8),
          for (final e in _top) _topRow(e, dark, text, sub, border),
        ],
        const SizedBox(height: 12),
        _actionButton(
          isAm ? 'ሙሉ Leaderboard ይመልከቱ' : 'View full leaderboard',
          _openFull,
        ),
      ],
    );
  }

  Widget _myResult(EntranceLeaderboardEntry? me, bool isAm, bool dark,
      Color text, Color sub) {
    if (me == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _gold.withValues(alpha: dark ? 0.14 : 0.10),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          isAm
              ? 'ገና ውጤት የለዎትም። የ12ኛ ክፍል መግቢያ ፈተና ወስደው በደረጃው ይግቡ።'
              : 'No result yet. Take the Grade 12 entrance exam to join the ranking.',
          style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: text,
              height: 1.4),
        ),
      );
    }

    Widget stat(String value, String label) => Expanded(
          child: Column(
            children: [
              Text(
                value,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 21, fontWeight: FontWeight.w900, color: text),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11, fontWeight: FontWeight.w600, color: sub),
              ),
            ],
          ),
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: _gold.withValues(alpha: dark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _gold.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          stat('#${me.rank}', isAm ? 'ደረጃዎ' : 'Your rank'),
          stat('${me.points}', isAm ? 'ነጥብ' : 'Points'),
          stat('${me.correctCount}/${me.totalQuestions}',
              isAm ? 'ትክክል' : 'Correct'),
          if (_total > 0) stat('$_total', isAm ? 'ተፈታኞች' : 'Students'),
        ],
      ),
    );
  }

  Widget _topRow(EntranceLeaderboardEntry e, bool dark, Color text, Color sub,
      Color border) {
    final Color c = _medal(e.rank);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: e.isCurrentUser
            ? _gold.withValues(alpha: dark ? 0.16 : 0.12)
            : (dark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: e.isCurrentUser ? _gold : border),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
            child: Center(
              child: Text(
                '${e.rank}',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Colors.white),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              e.studentName.isEmpty ? 'Student' : e.studentName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, fontWeight: FontWeight.w800, color: text),
            ),
          ),
          Text(
            '${e.points} ${widget.languageCode == 'am' ? 'ነጥብ' : 'pts'}',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 14, fontWeight: FontWeight.w900, color: c),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(String label, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      height: 44,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: _gold,
          foregroundColor: Colors.white,
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 13, fontWeight: FontWeight.w900),
        ),
      ),
    );
  }
}
