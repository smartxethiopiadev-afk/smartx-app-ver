import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/entrance_exam_models.dart';
import '../../services/entrance_exam_db.dart';
import '../../services/entrance_exam_service.dart';
import '../../services/screen_security_service.dart';
import '../../services/offline_manager.dart';
import '../../services/subscription_service.dart';
import '../price_plans_screen.dart';
import 'entrance_exam_leaderboard_screen.dart';
import 'entrance_exam_screen.dart';

class EntranceSubjectSelectionScreen extends StatefulWidget {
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
  Map<String, OfflineExamSubjectStatus> _statuses = {};
  final Set<String> _downloadingSubjects = {};
  bool _isLoadingStatus = true;
  bool _isSyncingScores = false;
  bool _hasGrade12Pass = false;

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
    final updatedAccess = EntranceExamService.hasGrade12AccessSync(
      stream: widget.stream,
    );
    if (updatedAccess != _hasGrade12Pass) {
      setState(() => _hasGrade12Pass = updatedAccess);
    }
  }

  Future<void> _loadStatuses() async {
    final access = await EntranceExamService.hasGrade12Access(stream: widget.stream);
    final map = await EntranceExamDb.getStreamStatuses(widget.stream);
    if (!mounted) return;
    setState(() {
      _hasGrade12Pass = access;
      _statuses = map;
      _isLoadingStatus = false;
    });
  }

  Future<void> _downloadSubject(EntranceSubjectMeta meta) async {
    setState(() => _downloadingSubjects.add(meta.name));
    try {
      final count = await EntranceExamService.downloadSubjectForOffline(
        subjectMeta: meta,
        stream: widget.stream,
      );
      if (!mounted) return;
      await _loadStatuses();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count > 0
                ? '${meta.name}: $count questions saved for offline practice'
                : 'No Grade 12 Entrance questions found yet for ${meta.name}.',
          ),
          backgroundColor:
              count > 0 ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().contains('Internet')
                ? 'Online connection required to download questions.'
                : 'Download failed for ${meta.name}. Please try again.',
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _downloadingSubjects.remove(meta.name));
      }
    }
  }

  Future<void> _deleteOfflineSubject(EntranceSubjectMeta meta) async {
    await EntranceExamDb.deleteOfflineSubject(
      meta.name,
      stream: widget.stream.key,
    );
    await _loadStatuses();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${meta.name} (${widget.stream.key}) offline cache cleared.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _syncPendingScores() async {
    final online = await OfflineManager.isNetworkAvailable();
    if (!online) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Turn on Mobile Data or Wi-Fi to sync scores online.'),
          backgroundColor: Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSyncingScores = true);
    final syncedCount = await EntranceExamService.syncPendingScoresOnline();
    await _loadStatuses();
    if (!mounted) return;
    setState(() => _isSyncingScores = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(syncedCount > 0
            ? 'Synced $syncedCount exam score(s) to Leaderboard!'
            : 'All completed scores are already synced.'),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _startExam(EntranceSubjectMeta meta) async {
    final bool? competition = await _chooseExamMode(meta);
    if (competition == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EntranceExamScreen(
          stream: widget.stream,
          subjectMeta: meta,
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          isCompetition: competition,
        ),
      ),
    );
    if (mounted) {
      _loadStatuses();
    }
  }

  /// Returns true = Competition, false = Practice, null = cancelled.
  Future<bool?> _chooseExamMode(EntranceSubjectMeta meta) {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';
    final Color sheetBg = isDark ? const Color(0xFF111827) : Colors.white;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    Widget option({
      required bool value,
      required IconData icon,
      required Color color,
      required String title,
      required String desc,
    }) {
      return Builder(
        builder: (ctx) => InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(ctx).pop(value),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: color.withValues(alpha: 0.6), width: 1.4),
              color: color.withValues(alpha: isDark ? 0.12 : 0.06),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color, size: 25),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        desc,
                        style: TextStyle(
                            fontSize: 12, color: subColor, height: 1.35),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: color),
              ],
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: subColor.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                meta.name,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                isAm ? 'የፈተና አይነት ይምረጡ' : 'Choose how you want to take this exam',
                style: TextStyle(fontSize: 12.5, color: subColor),
              ),
              const SizedBox(height: 14),
              option(
                value: true,
                icon: Icons.emoji_events_rounded,
                color: const Color(0xFFF59E0B),
                title: isAm ? 'ለውድድር' : 'Competition',
                desc: isAm
                    ? 'ውጤትዎ ይመዘገባል እና በደረጃ ሰንጠረዥ ላይ ይወዳደራል።'
                    : 'Your score is saved online and ranked on the leaderboard.',
              ),
              const SizedBox(height: 10),
              option(
                value: false,
                icon: Icons.school_rounded,
                color: const Color(0xFF0284C7),
                title: isAm ? 'ለልምምድ (Practice)' : 'Practice',
                desc: isAm
                    ? 'ውጤት አይመዘገብም። ያለ ጫና ይለማመዱ።'
                    : 'Nothing is saved. Train freely without any pressure.',
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openLeaderboard(String subjectName) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EntranceExamLeaderboardScreen(
          initialSubject: subjectName,
          streamFilter: widget.stream.key,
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
      isLight: !widget.isDarkMode,
      languageCode: widget.languageCode,
    );
    if (mounted) _loadStatuses();
  }

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';
    final Color bg = isDark ? const Color(0xFF080D1A) : const Color(0xFFF3F6FB);
    final Color cardBg = isDark ? const Color(0xFF111A2E) : Colors.white;
    final Color border =
        isDark ? const Color(0xFF22304D) : const Color(0xFFE2E8F0);
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor =
        isDark ? const Color(0xFF9FB0C8) : const Color(0xFF64748B);

    final subjects = EntranceSubjectMeta.subjectsForStream(widget.stream);
    final hasAnyPendingSync = _statuses.values.any((s) => s.hasPendingSync);

    return Scaffold(
      backgroundColor: bg,
      body: _isLoadingStatus
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.zero,
              physics: const BouncingScrollPhysics(),
              children: [
                _hero(subjects, isAm),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hasAnyPendingSync) ...[
                        _syncBanner(textColor),
                        const SizedBox(height: 14),
                      ],
                      if (!_hasGrade12Pass) ...[
                        _upgradeCard(isDark, isAm, textColor, subColor),
                        const SizedBox(height: 14),
                      ],
                      _modeCards(isDark, isAm, cardBg, border, textColor, subColor),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          Container(
                            width: 5,
                            height: 22,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: widget.stream.accentColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              isAm ? 'ትምህርቶች' : 'Subjects',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                              ),
                            ),
                          ),
                          Text(
                            isAm
                                ? '${subjects.length} ትምህርቶች'
                                : '${subjects.length} subjects',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (int i = 0; i < subjects.length; i++) ...[
                        _subjectCard(i, subjects[i], isDark, isAm, cardBg,
                            border, textColor, subColor),
                        const SizedBox(height: 14),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _hero(List<EntranceSubjectMeta> subjects, bool isAm) {
    final accent = widget.stream.accentColor;
    final secondary = widget.stream.secondaryColor;
    final int offlineReady =
        _statuses.values.where((s) => s.isDownloaded).length;

    Widget chip(IconData icon, String label, {Color? color}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14.5, color: color ?? Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
          8, MediaQuery.of(context).padding.top + 6, 16, 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [secondary, accent, accent.withValues(alpha: 0.85)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -30,
            top: 10,
            child: Icon(widget.stream.icon,
                size: 150, color: Colors.white.withValues(alpha: 0.10)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: isAm ? 'ተመለስ' : 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        color: Colors.white, size: 20),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _openLeaderboard(subjects.first.name),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 13, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.leaderboard_rounded,
                              color: Colors.white, size: 17),
                          const SizedBox(width: 6),
                          Text(
                            isAm ? 'ደረጃ' : 'Leaderboard',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 0, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAm ? 'የ12ኛ ክፍል መግቢያ ፈተና' : 'Grade 12 Entrance Exam',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAm
                          ? widget.stream.amharicName
                          : widget.stream.displayName,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.stream.subtitle,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        chip(
                          _hasGrade12Pass
                              ? Icons.verified_rounded
                              : Icons.lock_open_rounded,
                          _hasGrade12Pass
                              ? (isAm ? 'ሙሉ አገልግሎት' : 'Full access')
                              : (isAm ? 'ነፃ ቅድመ እይታ' : 'Free preview'),
                          color: _hasGrade12Pass
                              ? const Color(0xFF86EFAC)
                              : const Color(0xFFFDE68A),
                        ),
                        chip(Icons.timer_outlined,
                            isAm ? '1 ደቂቃ / ጥያቄ' : '1 min / question'),
                        chip(Icons.download_done_rounded,
                            isAm
                                ? '$offlineReady/${subjects.length} ያለ ኢንተርኔት'
                                : '$offlineReady/${subjects.length} offline'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _syncBanner(Color textColor) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_upload_rounded,
              color: Color(0xFFF59E0B), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.languageCode == 'am'
                  ? 'ወደ ኦንላይን ያልተላኩ የፈተና ውጤቶች አሉ።'
                  : 'You have offline exam scores waiting to sync online.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: _isSyncingScores ? null : _syncPendingScores,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 36),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              _isSyncingScores
                  ? (widget.languageCode == 'am' ? 'በመላክ ላይ...' : 'Syncing...')
                  : (widget.languageCode == 'am' ? 'አሁን ላክ' : 'Sync Now'),
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _upgradeCard(
      bool isDark, bool isAm, Color textColor, Color subColor) {
    const gold = Color(0xFFF59E0B);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            gold.withValues(alpha: isDark ? 0.22 : 0.16),
            gold.withValues(alpha: isDark ? 0.08 : 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: gold.withValues(alpha: 0.5), width: 1.3),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: gold.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.workspace_premium_rounded,
                color: gold, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAm ? 'ነፃ ቅድመ እይታ' : 'Free preview',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isAm
                      ? 'በእያንዳንዱ ትምህርት የመጀመሪያዎቹ 10 ጥያቄዎች ብቻ። ውጤትና ከ11ኛ ጥያቄ በኋላ ለማየት ፓኬጅ ይግዙ።'
                      : 'First 10 questions per subject. Get a plan to see your score and Q11+.',
                  style: TextStyle(fontSize: 12, height: 1.4, color: subColor),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: _openPlans,
            style: ElevatedButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: const Color(0xFF3B2300),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(
              isAm ? 'ፓኬጆች' : 'Plans',
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeCards(bool isDark, bool isAm, Color cardBg, Color border,
      Color textColor, Color subColor) {
    Widget card(IconData icon, Color color, String title, String desc) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(height: 9),
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                desc,
                style: TextStyle(fontSize: 11.5, height: 1.35, color: subColor),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card(
          Icons.emoji_events_rounded,
          const Color(0xFFF59E0B),
          isAm ? 'ውድድር' : 'Competition',
          isAm
              ? 'ውጤት ይመዘገባል፤ በደረጃ ሰንጠረዥ ይወዳደራል።'
              : 'Score is saved and ranked on the leaderboard.',
        ),
        const SizedBox(width: 12),
        card(
          Icons.school_rounded,
          const Color(0xFF0284C7),
          isAm ? 'ልምምድ' : 'Practice',
          isAm
              ? 'ውጤት አይመዘገብም፤ ያለ ጫና ይለማመዱ።'
              : 'Nothing is saved. Train without pressure.',
        ),
      ],
    );
  }

  Widget _statusPill(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _subjectCard(
    int index,
    EntranceSubjectMeta meta,
    bool isDark,
    bool isAm,
    Color cardBg,
    Color border,
    Color textColor,
    Color subColor,
  ) {
    final status = _statuses[meta.name] ??
        OfflineExamSubjectStatus(
          subject: meta.name,
          stream: widget.stream.key,
        );
    final bool isDownloading = _downloadingSubjects.contains(meta.name);
    final Color c = meta.accentColor;
    final int? best = status.bestLocalScore;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.withValues(alpha: isDark ? 0.4 : 0.22)),
        boxShadow: [
          BoxShadow(
            color: c.withValues(alpha: isDark ? 0.16 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            height: 5,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [c, c.withValues(alpha: 0.4)],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [c, c.withValues(alpha: 0.75)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(17),
                            boxShadow: [
                              BoxShadow(
                                color: c.withValues(alpha: 0.35),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(meta.icon, color: Colors.white, size: 27),
                        ),
                        Positioned(
                          right: -6,
                          top: -6,
                          child: Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: cardBg,
                              shape: BoxShape.circle,
                              border: Border.all(color: c, width: 1.6),
                            ),
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: c,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAm ? meta.amharicName : meta.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            meta.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.8,
                              height: 1.35,
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (best != null) ...[
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 46,
                        height: 46,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 46,
                              height: 46,
                              child: CircularProgressIndicator(
                                value: (best / 100).clamp(0.0, 1.0),
                                strokeWidth: 4.5,
                                color: c,
                                backgroundColor: c.withValues(alpha: 0.15),
                              ),
                            ),
                            Text(
                              '$best%',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    if (status.isDownloaded)
                      _statusPill(
                        Icons.offline_pin_rounded,
                        isAm
                            ? 'ያለ ኢንተርኔት (${status.questionCount} ጥያቄ)'
                            : 'Offline ready · ${status.questionCount} Qs',
                        const Color(0xFF10B981),
                      )
                    else
                      _statusPill(
                        Icons.cloud_queue_rounded,
                        isAm ? 'ከኢንተርኔት' : 'Online',
                        subColor,
                      ),
                    if (status.hasPendingSync)
                      _statusPill(
                        Icons.sync_problem_rounded,
                        isAm ? 'ለመላክ ይጠብቃል' : 'Pending sync',
                        const Color(0xFFF59E0B),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [c, c.withValues(alpha: 0.78)],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: c.withValues(alpha: 0.35),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _startExam(meta),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.play_arrow_rounded,
                                      color: Colors.white, size: 24),
                                  const SizedBox(width: 6),
                                  Text(
                                    isAm ? 'ፈተና ጀምር' : 'Start Exam',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _squareAction(
                      tooltip: status.isDownloaded
                          ? (isAm ? 'ከስልክ አጥፋ' : 'Remove offline copy')
                          : (isAm ? 'አውርድ' : 'Download for offline'),
                      color: status.isDownloaded
                          ? const Color(0xFF10B981)
                          : textColor,
                      border: status.isDownloaded
                          ? const Color(0xFF10B981)
                          : border,
                      onTap: isDownloading
                          ? null
                          : () => status.isDownloaded
                              ? _deleteOfflineSubject(meta)
                              : _downloadSubject(meta),
                      child: isDownloading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              status.isDownloaded
                                  ? Icons.offline_pin_rounded
                                  : Icons.download_rounded,
                              size: 21,
                              color: status.isDownloaded
                                  ? const Color(0xFF10B981)
                                  : textColor,
                            ),
                    ),
                    const SizedBox(width: 8),
                    _squareAction(
                      tooltip: isAm ? 'የትምህርቱ ደረጃ' : 'Subject leaderboard',
                      color: c,
                      border: border,
                      onTap: () => _openLeaderboard(meta.name),
                      child: Icon(Icons.emoji_events_outlined, size: 21, color: c),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _squareAction({
    required String tooltip,
    required Color color,
    required Color border,
    required VoidCallback? onTap,
    required Widget child,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 1.4),
          ),
          child: child,
        ),
      ),
    );
  }
}
