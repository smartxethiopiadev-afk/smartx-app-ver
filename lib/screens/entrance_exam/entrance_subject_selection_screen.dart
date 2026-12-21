import 'package:flutter/foundation.dart' show debugPrint;
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/entrance_exam_models.dart';
import '../../services/entrance_exam_db.dart';
import '../../services/entrance_exam_service.dart';
import '../../services/offline_manager.dart';
import '../../services/screen_security_service.dart';
import '../../services/subscription_service.dart';
import '../../widgets/entrance_mode_sheet.dart';
import 'entrance_exam_leaderboard_screen.dart';
import 'entrance_exam_screen.dart';

/// Entrance exam subject picker for the Natural and Social streams.
class EntranceSubjectSelectionScreen extends StatefulWidget {
  /// The stream that is open first.
  final EntranceStream stream;
  final bool isDarkMode;
  final String languageCode;

  const EntranceSubjectSelectionScreen({
    super.key,
    required this.stream,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  State<EntranceSubjectSelectionScreen> createState() =>
      _EntranceSubjectSelectionScreenState();
}

class _EntranceSubjectSelectionScreenState
    extends State<EntranceSubjectSelectionScreen> {
  late EntranceStream _stream = widget.stream;
  EntranceSubjectMeta? _selected;
  Map<String, OfflineExamSubjectStatus> _statuses = {};
  final Set<String> _downloading = {};
  bool _hasPass = false;
  bool _isSyncing = false;

  bool get _isDark => widget.isDarkMode;
  bool get _isAm => widget.languageCode == 'am';
  String _t(String en, String am) => _isAm ? am : en;

  Color get _text => _isDark ? Colors.white : const Color(0xFF0F172A);
  Color get _sub =>
      _isDark ? const Color(0xFF9FB0C8) : const Color(0xFF64748B);
  Color get _card => _isDark ? const Color(0xFF111A2E) : Colors.white;

  @override
  void initState() {
    super.initState();
    ScreenSecurityService.enable(); // block screenshots & screen recording
    SubscriptionService.addListener(_onSubscriptionUpdated);
    _loadStatuses();
  }

  @override
  void dispose() {
    ScreenSecurityService.disable();
    SubscriptionService.removeListener(_onSubscriptionUpdated);
    super.dispose();
  }

  void _onSubscriptionUpdated() {
    if (!mounted) return;
    setState(() => _hasPass =
        EntranceExamService.hasGrade12AccessSync(stream: _stream));
  }

  /// The subject list never waits on this: badges fill in when it finishes.
  Future<void> _loadStatuses() async {
    final stream = _stream;
    try {
      final statuses = await EntranceExamDb.getStreamStatuses(stream);
      if (!mounted || stream != _stream) return;
      setState(() => _statuses = statuses);
      final access =
          await EntranceExamService.hasGrade12Access(stream: stream);
      if (!mounted || stream != _stream) return;
      setState(() => _hasPass = access);
    } catch (e) {
      debugPrint('[EntranceSubjects] status load notice: $e');
    }
  }

  void _switchStream(EntranceStream stream) {
    if (stream == _stream) return;
    setState(() {
      _stream = stream;
      _selected = null;
      _statuses = {};
      _hasPass = EntranceExamService.hasGrade12AccessSync(stream: stream);
    });
    _loadStatuses();
  }

  void _snack(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _startExam(EntranceSubjectMeta meta) async {
    final stream = _stream;
    final config = await showEntranceModeSheet(
      context,
      subject: meta,
      isDarkMode: _isDark,
      languageCode: widget.languageCode,
      hasFullAccess: _hasPass,
    );
    if (config == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EntranceExamScreen(
          stream: stream,
          subjectMeta: meta,
          isDarkMode: _isDark,
          languageCode: widget.languageCode,
          config: config,
        ),
      ),
    );
    if (mounted) _loadStatuses();
  }

  Future<void> _toggleDownload(EntranceSubjectMeta meta) async {
    final stream = _stream;
    if (_statuses[meta.name]?.isDownloaded ?? false) {
      await EntranceExamDb.deleteOfflineSubject(meta.name,
          stream: stream.key);
      if (!mounted) return;
      await _loadStatuses();
      if (!mounted) return;
      _snack(_t('Offline copy removed.', 'ያለ ኢንተርኔት ቅጂው ጠፍቷል።'),
          const Color(0xFF64748B));
      return;
    }

    final busyKey = '${stream.key}_${meta.name}';
    setState(() => _downloading.add(busyKey));
    try {
      final count = await EntranceExamService.downloadSubjectForOffline(
        subjectMeta: meta,
        stream: stream,
      );
      if (!mounted) return;
      await _loadStatuses();
      if (!mounted) return;
      _snack(
        count > 0
            ? _t('$count questions saved for offline use.',
                '$count ጥያቄዎች ወርደዋል።')
            : _t('No questions found yet for ${meta.name}.',
                'ለ${meta.amharicName} ገና ጥያቄ የለም።'),
        count > 0 ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
      );
    } catch (e) {
      if (!mounted) return;
      _snack(
        _t('Download failed. Check your internet and try again.',
            'ማውረድ አልተቻለም። ኢንተርኔትዎን ያረጋግጡ።'),
        const Color(0xFFEF4444),
      );
    } finally {
      if (mounted) setState(() => _downloading.remove(busyKey));
    }
  }

  Future<void> _syncPendingScores() async {
    final online = await OfflineManager.isNetworkAvailable();
    if (!mounted) return;
    if (!online) {
      _snack(_t('Turn on internet to send your scores.', 'ኢንተርኔት ያብሩ።'),
          const Color(0xFFEF4444));
      return;
    }
    setState(() => _isSyncing = true);
    final count = await EntranceExamService.syncPendingScoresOnline();
    if (!mounted) return;
    await _loadStatuses();
    if (!mounted) return;
    setState(() => _isSyncing = false);
    _snack(
      count > 0
          ? _t('$count score(s) sent to the leaderboard.', '$count ውጤት ተልኳል።')
          : _t('Could not send yet. Try again later.',
              'አሁን መላክ አልተቻለም። በኋላ ይሞክሩ።'),
      count > 0 ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
    );
  }

  void _openLeaderboard([String subject = 'All']) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EntranceExamLeaderboardScreen(
          initialSubject: subject,
          streamFilter: _stream.key,
          isDarkMode: _isDark,
          languageCode: widget.languageCode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final subjects = EntranceSubjectMeta.subjectsForStream(_stream);
    final hasPending = _statuses.values.any((s) => s.hasPendingSync);

    return Scaffold(
      backgroundColor:
          _isDark ? const Color(0xFF080D1A) : const Color(0xFFF3F6FB),
      body: ListView(
        padding: EdgeInsets.zero,
        physics: const BouncingScrollPhysics(),
        children: [
          _hero(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hasPending) ...[
                  _banner(
                    icon: Icons.cloud_upload_rounded,
                    title: _t('Scores waiting to be sent', 'ያልተላኩ ውጤቶች አሉ'),
                    action: _isSyncing ? '...' : _t('Send', 'ላክ'),
                    onTap: _isSyncing ? null : _syncPendingScores,
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Container(
                      width: 5,
                      height: 22,
                      decoration: BoxDecoration(
                        color: _stream.accentColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _t('Choose a subject', 'ትምህርት ይምረጡ'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: _text,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (int i = 0; i < subjects.length; i += 2)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: _subjectCard(subjects[i])),
                          const SizedBox(width: 12),
                          Expanded(
                            child: i + 1 < subjects.length
                                ? _subjectCard(subjects[i + 1])
                                : const SizedBox(),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        child: _selected == null
            ? const SizedBox(width: double.infinity)
            : _startBar(_selected!),
      ),
    );
  }

  Widget _hero() {
    final accent = _stream.accentColor;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.of(context).padding.top + 8, 16, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [const Color(0xFF0F172A), _stream.secondaryColor, accent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: _t('Back', 'ተመለስ'),
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: Colors.white, size: 20),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _openLeaderboard,
                icon: const Icon(Icons.emoji_events_rounded,
                    color: Color(0xFFFDE68A), size: 19),
                label: Text(
                  _t('Leaderboard', 'ደረጃ'),
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w900),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _t('Grade 12 Entrance Exam', 'የ12ኛ ክፍል መግቢያ ፈተና'),
            style: GoogleFonts.plusJakartaSans(
              fontSize: 23,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                for (final s in EntranceStream.values)
                  Expanded(child: _streamTab(s)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _streamTab(EntranceStream stream) {
    final active = stream == _stream;
    final color = active ? stream.accentColor : Colors.white;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _switchStream(stream),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(stream.icon, size: 18, color: color),
            const SizedBox(width: 7),
            Text(
              stream == EntranceStream.natural
                  ? _t('Natural', 'ተፈጥሮ')
                  : _t('Social', 'ማህበራዊ'),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _banner({
    required IconData icon,
    required String title,
    required String action,
    required VoidCallback? onTap,
  }) {
    const gold = Color(0xFFF59E0B);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: gold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gold.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, color: gold, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w700, color: _text),
            ),
          ),
          TextButton(
            onPressed: onTap,
            child: Text(action,
                style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  Widget _subjectCard(EntranceSubjectMeta meta) {
    final status = _statuses[meta.name];
    final selected = _selected?.name == meta.name;
    final c = meta.accentColor;
    final dark = Color.lerp(c, Colors.black, 0.32)!;
    final fg = selected ? Colors.white : _text;

    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: () => setState(() => _selected = selected ? null : meta),
        child: AnimatedScale(
          scale: selected ? 1.03 : 1,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            constraints: const BoxConstraints(minHeight: 166),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: selected
                    ? [c, dark]
                    : [_card, Color.alphaBlend(c.withValues(alpha: 0.13), _card)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: selected
                    ? Colors.white.withValues(alpha: 0.5)
                    : c.withValues(alpha: 0.22),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: c.withValues(alpha: selected ? 0.45 : 0.14),
                  blurRadius: selected ? 22 : 14,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -18,
                  bottom: -18,
                  child: Icon(
                    meta.icon,
                    size: 96,
                    color: (selected ? Colors.white : c)
                        .withValues(alpha: selected ? 0.16 : 0.09),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: selected ? Colors.white : null,
                              gradient: selected
                                  ? null
                                  : LinearGradient(colors: [c, dark]),
                              borderRadius: BorderRadius.circular(17),
                            ),
                            child: Icon(meta.icon,
                                color: selected ? c : Colors.white, size: 27),
                          ),
                          const Spacer(),
                          if (selected)
                            const Icon(Icons.check_circle_rounded,
                                color: Colors.white, size: 28)
                          else if (status?.bestLocalScore != null)
                            Text(
                              '${status!.bestLocalScore}%',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: c,
                              ),
                            )
                          else
                            Icon(Icons.arrow_forward_rounded,
                                color: c, size: 21),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _isAm ? meta.amharicName : meta.name,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: fg,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        meta.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.3,
                          color: selected
                              ? Colors.white.withValues(alpha: 0.85)
                              : _sub,
                        ),
                      ),
                      if (status?.isDownloaded ?? false) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(Icons.offline_pin_rounded,
                                size: 13,
                                color: selected
                                    ? Colors.white
                                    : const Color(0xFF10B981)),
                            const SizedBox(width: 4),
                            Text(
                              _t('${status!.questionCount} Qs offline',
                                  '${status.questionCount} ጥያቄ ወርዷል'),
                              style: TextStyle(fontSize: 10.5, color: fg),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _startBar(EntranceSubjectMeta meta) {
    final downloaded = _statuses[meta.name]?.isDownloaded ?? false;
    final busy = _downloading.contains('${_stream.key}_${meta.name}');

    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 20,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            children: [
              IconButton.outlined(
                tooltip: downloaded
                    ? _t('Remove offline copy', 'ከስልክ አጥፋ')
                    : _t('Download', 'አውርድ'),
                onPressed: busy ? null : () => _toggleDownload(meta),
                icon: busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        downloaded
                            ? Icons.delete_outline_rounded
                            : Icons.download_rounded,
                        color: _text,
                      ),
              ),
              const SizedBox(width: 6),
              IconButton.outlined(
                tooltip: _t('Subject leaderboard', 'የትምህርቱ ደረጃ'),
                onPressed: () => _openLeaderboard(meta.name),
                icon: const Icon(Icons.emoji_events_outlined,
                    color: Color(0xFFF59E0B)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: ElevatedButton.icon(
                    onPressed: () => _startExam(meta),
                    icon: const Icon(Icons.play_arrow_rounded, size: 26),
                    label: Text(
                      _t('Start Exam', 'ፈተና ጀምር'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: meta.accentColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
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
}
