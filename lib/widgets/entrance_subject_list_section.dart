import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/entrance_exam_models.dart';
import '../screens/entrance_exam/entrance_exam_leaderboard_screen.dart';
import '../screens/entrance_exam/entrance_exam_screen.dart';
import '../screens/price_plans_screen.dart';
import '../services/entrance_exam_db.dart';
import '../services/entrance_exam_service.dart';
import '../services/offline_manager.dart';
import '../services/subscription_service.dart';

/// Grade 12 Entrance Exam — plain SUBJECT LIST (no Natural / Social cards).
///
/// Organised in two modes:
///   * For Competition  -> score is ranked on the leaderboard
///   * For Practice     -> nothing is saved, subjects can be downloaded offline
///
/// Subjects are grouped as:
///   1. Common            (Aptitude, English, Mathematics when "General")
///   2. Natural Science   (stream-only subjects)
///   3. Social Science    (stream-only subjects)
/// See [EntranceCatalog] to switch Aptitude / English / Mathematics between
/// "General" (shared) and "Separate" (one stream only).
class EntranceSubjectListSection extends StatefulWidget {
  final bool isLight;
  final bool isDarkMode;
  final String languageCode;

  const EntranceSubjectListSection({
    super.key,
    required this.isLight,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  State<EntranceSubjectListSection> createState() =>
      _EntranceSubjectListSectionState();
}

class _EntranceSubjectListSectionState
    extends State<EntranceSubjectListSection> {
  bool _competition = true;
  final Map<String, OfflineExamSubjectStatus> _statuses = {};
  final Set<String> _busy = {};

  bool get _isAm => widget.languageCode == 'am';

  @override
  void initState() {
    super.initState();
    SubscriptionService.addListener(_onSubscriptionChanged);
    _loadStatuses();
  }

  @override
  void dispose() {
    SubscriptionService.removeListener(_onSubscriptionChanged);
    super.dispose();
  }

  void _onSubscriptionChanged() {
    if (mounted) setState(() {});
  }

  String _k(EntranceStream stream, EntranceSubjectMeta meta) =>
      '${stream.key}|${meta.name}';

  /// Shared (common) subjects are served from the stream the student owns
  /// access to (falls back to Natural).
  EntranceStream _streamFor(EntranceSubjectMeta meta) {
    if (meta.stream != null) return meta.stream!;
    final bool nat =
        SubscriptionService.hasExamMode12AccessSync(stream: 'Natural');
    final bool soc =
        SubscriptionService.hasExamMode12AccessSync(stream: 'Social');
    if (!nat && soc) return EntranceStream.social;
    return EntranceStream.natural;
  }

  bool _hasAccess(EntranceSubjectMeta meta) {
    if (meta.stream == null) {
      return SubscriptionService.hasAnyExamMode12AccessSync();
    }
    return SubscriptionService.hasExamMode12AccessSync(
        stream: meta.stream!.key);
  }

  Future<void> _loadStatuses() async {
    try {
      final nat = await EntranceExamDb.getStreamStatuses(EntranceStream.natural);
      final soc = await EntranceExamDb.getStreamStatuses(EntranceStream.social);
      if (!mounted) return;
      setState(() {
        _statuses.clear();
        nat.forEach((name, st) => _statuses['Natural|$name'] = st);
        soc.forEach((name, st) => _statuses['Social|$name'] = st);
      });
    } catch (_) {
      // Status is a decoration only – never block the list.
    }
  }

  Future<void> _open(EntranceSubjectMeta meta) async {
    final stream = _streamFor(meta);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EntranceExamScreen(
          stream: stream,
          subjectMeta: meta,
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          isCompetition: _competition,
        ),
      ),
    );
    if (mounted) _loadStatuses();
  }

  void _openLeaderboard(EntranceSubjectMeta meta) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EntranceExamLeaderboardScreen(
          initialSubject: meta.name,
          streamFilter: meta.stream?.key ?? 'All',
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
        ),
      ),
    );
  }

  Future<void> _openPlans() async {
    await PricePlansScreen.open(
      context,
      grade: 12,
      isLight: widget.isLight,
      languageCode: widget.languageCode,
    );
    if (mounted) setState(() {});
  }

  void _toast(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _toggleOffline(EntranceSubjectMeta meta) async {
    final stream = _streamFor(meta);
    final key = _k(stream, meta);
    if (_busy.contains(key)) return;
    final bool downloaded = _statuses[key]?.isDownloaded ?? false;

    setState(() => _busy.add(key));
    try {
      if (downloaded) {
        await EntranceExamDb.deleteOfflineSubject(meta.name,
            stream: stream.key);
        _toast(
          _isAm
              ? '${meta.name} ከኦፍላይን ተሰርዟል'
              : '${meta.name} removed from offline',
          const Color(0xFF475569),
        );
      } else {
        final online = await OfflineManager.isNetworkAvailable();
        if (!online) {
          _toast(
            _isAm
                ? 'ለማውረድ ኢንተርኔት ያስፈልጋል።'
                : 'Online connection required to download questions.',
            const Color(0xFFEF4444),
          );
          return;
        }
        final count = await EntranceExamService.downloadSubjectForOffline(
          subjectMeta: meta,
          stream: stream,
        );
        _toast(
          count > 0
              ? (_isAm
                  ? '${meta.name}: $count ጥያቄዎች ለኦፍላይን ተቀምጠዋል'
                  : '${meta.name}: $count questions saved for offline practice')
              : (_isAm
                  ? 'ለ${meta.name} ገና ጥያቄ አልተጫነም።'
                  : 'No questions found yet for ${meta.name}.'),
          count > 0 ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
        );
      }
      await _loadStatuses();
    } catch (_) {
      _toast(
        _isAm ? 'ማውረድ አልተሳካም። እንደገና ይሞክሩ።' : 'Download failed. Please retry.',
        const Color(0xFFEF4444),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    final bool isLight = widget.isLight;
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    final common = EntranceCatalog.common;
    final natural = EntranceCatalog.streamOnly(EntranceStream.natural);
    final social = EntranceCatalog.streamOnly(EntranceStream.social);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _modeSwitch(isLight),
        const SizedBox(height: 10),
        _modeHint(isLight, subColor),
        const SizedBox(height: 16),
        if (common.isNotEmpty)
          _group(
            title: _isAm ? 'የጋራ ትምህርቶች' : 'Common Subjects',
            caption: _isAm ? 'ለተፈጥሮ እና ለማህበራዊ' : 'Natural & Social',
            color: const Color(0xFF2563EB),
            icon: Icons.groups_rounded,
            subjects: common,
            isLight: isLight,
            textColor: textColor,
            subColor: subColor,
          ),
        if (natural.isNotEmpty)
          _group(
            title: _isAm ? 'የተፈጥሮ ሳይንስ' : 'Natural Science',
            caption: _isAm ? 'ለተፈጥሮ ብቻ' : 'Natural only',
            color: EntranceStream.natural.accentColor,
            icon: Icons.biotech_rounded,
            subjects: natural,
            isLight: isLight,
            textColor: textColor,
            subColor: subColor,
          ),
        if (social.isNotEmpty)
          _group(
            title: _isAm ? 'የማህበራዊ ሳይንስ' : 'Social Science',
            caption: _isAm ? 'ለማህበራዊ ብቻ' : 'Social only',
            color: EntranceStream.social.accentColor,
            icon: Icons.public_rounded,
            subjects: social,
            isLight: isLight,
            textColor: textColor,
            subColor: subColor,
          ),
      ],
    );
  }

  Widget _modeSwitch(bool isLight) {
    Widget pill({
      required bool selected,
      required IconData icon,
      required String label,
      required List<Color> colors,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: 46,
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      colors: colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              borderRadius: BorderRadius.circular(18),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: colors.last.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: selected
                      ? Colors.white
                      : (isLight
                          ? const Color(0xFF64748B)
                          : const Color(0xFF94A3B8)),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: selected
                          ? Colors.white
                          : (isLight
                              ? const Color(0xFF475569)
                              : const Color(0xFFCBD5E1)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFE9EEF6) : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          pill(
            selected: _competition,
            icon: Icons.emoji_events_rounded,
            label: _isAm ? 'ለውድድር' : 'For Competition',
            colors: const [Color(0xFFF59E0B), Color(0xFFD97706)],
            onTap: () => setState(() => _competition = true),
          ),
          pill(
            selected: !_competition,
            icon: Icons.school_rounded,
            label: _isAm ? 'ለልምምድ' : 'For Practice',
            colors: const [Color(0xFF0EA5E9), Color(0xFF0369A1)],
            onTap: () => setState(() => _competition = false),
          ),
        ],
      ),
    );
  }

  Widget _modeHint(bool isLight, Color subColor) {
    final Color c =
        _competition ? const Color(0xFFD97706) : const Color(0xFF0284C7);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: Container(
        key: ValueKey<bool>(_competition),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: c.withValues(alpha: isLight ? 0.08 : 0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Icon(
              _competition
                  ? Icons.leaderboard_rounded
                  : Icons.cloud_download_rounded,
              size: 18,
              color: c,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                _competition
                    ? (_isAm
                        ? 'ውጤትዎ ይመዘገባል እና በደረጃ ሰንጠረዥ ላይ ይወዳደራል።'
                        : 'Your score is saved online and ranked on the leaderboard.')
                    : (_isAm
                        ? 'ውጤት አይመዘገብም። ያለ ጫና ይለማመዱ፤ ለኦፍላይን ማውረድም ይችላሉ።'
                        : 'Nothing is saved. Train freely and download subjects for offline use.'),
                style: TextStyle(
                  fontSize: 11.8,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: subColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _group({
    required String title,
    required String caption,
    required Color color,
    required IconData icon,
    required List<EntranceSubjectMeta> subjects,
    required bool isLight,
    required Color textColor,
    required Color subColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  caption,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final meta in subjects) ...[
            _tile(meta, isLight, textColor, subColor),
            const SizedBox(height: 9),
          ],
        ],
      ),
    );
  }

  Widget _tile(
    EntranceSubjectMeta meta,
    bool isLight,
    Color textColor,
    Color subColor,
  ) {
    final Color c = meta.accentColor;
    final stream = _streamFor(meta);
    final key = _k(stream, meta);
    final status = _statuses[key];
    final bool downloaded = status?.isDownloaded ?? false;
    final bool busy = _busy.contains(key);
    final bool unlocked = _hasAccess(meta);
    final int? best = status?.bestLocalScore;

    // Plain display name (the stream is already given by the group heading).
    final String name = _isAm
        ? meta.amharicName
            .replaceAll(' (Natural SAT)', '')
            .replaceAll(' (Social SAT)', '')
            .replaceAll(' (Natural)', '')
            .replaceAll(' (Social)', '')
        : meta.name;

    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _open(meta),
        child: Ink(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.withValues(alpha: isLight ? 0.22 : 0.35)),
            boxShadow: [
              BoxShadow(
                color: c.withValues(alpha: isLight ? 0.07 : 0.12),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [c, c.withValues(alpha: 0.72)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(meta.icon, color: Colors.white, size: 25),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                            ),
                          ),
                        ),
                        if (!unlocked) ...[
                          const SizedBox(width: 6),
                          const Icon(Icons.lock_rounded,
                              size: 14, color: Color(0xFFF59E0B)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      meta.subtitle
                          .replaceFirst('Natural Stream · ', '')
                          .replaceFirst('Social Stream · ', ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w500,
                        color: subColor,
                      ),
                    ),
                    if (downloaded || best != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (downloaded)
                            _chip(Icons.download_done_rounded,
                                _isAm ? 'ኦፍላይን ዝግጁ' : 'Offline ready',
                                const Color(0xFF10B981)),
                          if (best != null)
                            _chip(Icons.star_rounded,
                                '${_isAm ? 'ምርጥ' : 'Best'} $best%',
                                const Color(0xFFF59E0B)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (_competition)
                _roundAction(
                  icon: Icons.leaderboard_rounded,
                  color: const Color(0xFFF59E0B),
                  onTap: () => unlocked ? _openLeaderboard(meta) : _openPlans(),
                )
              else
                _roundAction(
                  icon: busy
                      ? null
                      : (downloaded
                          ? Icons.delete_outline_rounded
                          : Icons.download_rounded),
                  color: downloaded
                      ? const Color(0xFFEF4444)
                      : const Color(0xFF0284C7),
                  onTap: busy
                      ? null
                      : () => unlocked ? _toggleOffline(meta) : _openPlans(),
                ),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, color: subColor, size: 22),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// Small circular action; a null [icon] shows a spinner (busy).
  Widget _roundAction({
    required IconData? icon,
    required Color color,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: icon == null
            ? Padding(
                padding: const EdgeInsets.all(10),
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              )
            : Icon(icon, size: 20, color: color),
      ),
    );
  }
}
