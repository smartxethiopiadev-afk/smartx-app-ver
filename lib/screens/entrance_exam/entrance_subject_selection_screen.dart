import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/entrance_exam_models.dart';
import '../../services/entrance_exam_db.dart';
import '../../services/entrance_exam_service.dart';
import '../../services/screen_security_service.dart';
import '../../services/offline_manager.dart';
import '../../services/subscription_service.dart';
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

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';
    final Color bg = isDark ? const Color(0xFF090E1A) : const Color(0xFFF8FAFC);
    final Color cardBg = isDark ? const Color(0xFF111827) : Colors.white;
    final Color border = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    final subjects = EntranceSubjectMeta.subjectsForStream(widget.stream);
    final hasAnyPendingSync = _statuses.values.any((s) => s.hasPendingSync);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: textColor, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.stream.key} Stream',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            Text(
              isAm ? 'ሙሉ የትምህርት ፈተና (ያለ ዩኒት)' : 'Full Subject · No Units',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: widget.stream.accentColor,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Leaderboard',
            icon: const Icon(Icons.leaderboard_rounded, color: Color(0xFF0284C7)),
            onPressed: () => _openLeaderboard(subjects.first.name),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoadingStatus
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                physics: const BouncingScrollPhysics(),
                children: [
                  if (hasAnyPendingSync)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.cloud_upload_rounded,
                              color: Color(0xFFF59E0B), size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'You have offline exam scores waiting to sync online.',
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
                            ),
                            child: Text(
                              _isSyncingScores ? 'Syncing...' : 'Sync Now',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),

                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _hasGrade12Pass
                          ? 'Full Grade 12 Entrance Exam access unlocked · 1 min/question'
                          : 'Free Preview: First 10 questions per subject · Upgrade to view score & Q11+',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: subColor,
                      ),
                    ),
                  ),

                  // Mode explainer (replaces the old "Download All" card)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          widget.stream.accentColor
                              .withValues(alpha: isDark ? 0.22 : 0.12),
                          const Color(0xFF10B981)
                              .withValues(alpha: isDark ? 0.14 : 0.08),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: widget.stream.accentColor
                            .withValues(alpha: isDark ? 0.45 : 0.28),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.timer_outlined,
                                size: 18, color: widget.stream.accentColor),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isAm
                                    ? 'በፈተና መሃል እረፍት መውሰድ ይችላሉ'
                                    : 'You can take a break in the middle of an exam',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.emoji_events_rounded,
                                size: 16, color: Color(0xFFF59E0B)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isAm
                                    ? 'ውድድር፦ ውጤትዎ ይመዘገባል እና በደረጃ ሰንጠረዥ ላይ ይታያል።'
                                    : 'Competition: your score is saved and ranked on the leaderboard.',
                                style: TextStyle(
                                    fontSize: 12, color: subColor, height: 1.35),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.school_rounded,
                                size: 16, color: Color(0xFF0284C7)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isAm
                                    ? 'ልምምድ፦ ውጤት አይመዘገብም፤ ያለ ጫና ይለማመዱ።'
                                    : 'Practice: nothing is saved, train without pressure.',
                                style: TextStyle(
                                    fontSize: 12, color: subColor, height: 1.35),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  ...subjects.map((meta) {
                    final status = _statuses[meta.name] ??
                        OfflineExamSubjectStatus(
                          subject: meta.name,
                          stream: widget.stream.key,
                        );
                    final isDownloading = _downloadingSubjects.contains(meta.name);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: meta.accentColor.withValues(alpha: isDark ? 0.45 : 0.28),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: meta.accentColor.withValues(alpha: isDark ? 0.18 : 0.07),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      meta.accentColor,
                                      meta.accentColor.withValues(alpha: 0.78),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: meta.accentColor.withValues(alpha: 0.30),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Icon(meta.icon, color: Colors.white, size: 23),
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
                                            meta.name,
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900,
                                              color: textColor,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: widget.stream.accentColor
                                                .withValues(alpha: isDark ? 0.24 : 0.12),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            widget.stream.key.toUpperCase(),
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w900,
                                              color: widget.stream.accentColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      meta.subtitle,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: subColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Subject Leaderboard',
                                onPressed: () => _openLeaderboard(meta.name),
                                icon: Icon(
                                  Icons.emoji_events_outlined,
                                  color: meta.accentColor,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            [
                              if (status.isDownloaded)
                                'Offline ready (${status.questionCount} Qs)'
                              else
                                'Online fetch',
                              if (status.bestLocalScore != null)
                                'Best: ${status.bestLocalScore}%',
                              if (status.hasPendingSync) 'Pending online sync',
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: status.isDownloaded
                                  ? const Color(0xFF10B981)
                                  : subColor,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 44,
                                  child: OutlinedButton.icon(
                                    onPressed: () => _startExam(meta),
                                    icon: Icon(Icons.play_arrow_rounded,
                                        size: 19, color: meta.accentColor),
                                    label: Text(
                                      isAm ? 'ፈተና ጀምር' : 'Start Exam',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13,
                                        color: meta.accentColor,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor:
                                          isDark ? const Color(0xFF0F172A) : Colors.white,
                                      side: BorderSide(
                                        color: meta.accentColor,
                                        width: 1.6,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      elevation: 0,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                height: 44,
                                child: OutlinedButton.icon(
                                  onPressed: isDownloading
                                      ? null
                                      : () => status.isDownloaded
                                          ? _deleteOfflineSubject(meta)
                                          : _downloadSubject(meta),
                                  icon: isDownloading
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2),
                                        )
                                      : Icon(
                                          status.isDownloaded
                                              ? Icons.offline_pin_rounded
                                              : Icons.download_rounded,
                                          size: 18,
                                          color: status.isDownloaded
                                              ? const Color(0xFF10B981)
                                              : textColor,
                                        ),
                                  label: Text(
                                    isDownloading
                                        ? 'Saving...'
                                        : (status.isDownloaded ? 'Offline' : 'Download'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                      color: status.isDownloaded
                                          ? const Color(0xFF10B981)
                                          : textColor,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(
                                      color: status.isDownloaded
                                          ? const Color(0xFF10B981)
                                          : border,
                                      width: 1.4,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
      ),
    );
  }
}
