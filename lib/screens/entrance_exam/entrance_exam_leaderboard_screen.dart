import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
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
  late String _selectedSubject;
  String _selectedStream = 'All';
  bool _isLoading = true;
  bool _isOffline = false;
  bool _hasError = false;
  bool _isCached = false;
  DateTime? _cachedAt;
  List<EntranceLeaderboardEntry> _entries = [];
  EntranceLeaderboardEntry? _currentUserEntry;
  int _totalParticipants = 0;

  static const List<String> _subjectFilters = [
    'All',
    'English',
    'Mathematics',
    'SAT-Aptitude',
    'Physics',
    'Chemistry',
    'Biology',
    'History',
    'Geography',
    'Economics',
  ];

  @override
  void initState() {
    super.initState();
    ScreenSecurityService.enable(); // block screenshots & screen recording
    _selectedSubject = widget.initialSubject;
    if (widget.streamFilter != null && widget.streamFilter!.isNotEmpty) {
      _selectedStream = widget.streamFilter!;
    }
    _loadLeaderboard();
  }

  int _loadToken = 0;

  Future<void> _loadLeaderboard({bool silent = false}) async {
    final int token = ++_loadToken;
    if (!silent) setState(() => _isLoading = true);
    final res = await EntranceExamService.fetchLiveLeaderboard(
      subject: _selectedSubject,
      streamFilter: _selectedStream,
    );
    // Ignore stale answers when the student switched filters quickly.
    if (!mounted || token != _loadToken) return;
    setState(() {
      _isLoading = false;
      _isOffline = res.isOffline;
      _hasError = res.hasError;
      _isCached = res.isCached;
      _cachedAt = res.cachedAt;
      _entries = res.entries;
      _currentUserEntry = res.currentUserEntry;
      _totalParticipants = res.totalParticipants;
    });
  }

  String _cachedAgo(bool isAm) {
    final at = _cachedAt;
    if (at == null) return '';
    final diff = DateTime.now().difference(at.toLocal());
    if (diff.inMinutes < 1) return isAm ? 'አሁን' : 'just now';
    if (diff.inMinutes < 60) {
      return isAm ? 'ከ${diff.inMinutes} ደቂቃ በፊት' : '${diff.inMinutes} min ago';
    }
    if (diff.inHours < 24) {
      return isAm ? 'ከ${diff.inHours} ሰዓት በፊት' : '${diff.inHours} h ago';
    }
    return isAm ? 'ከ${diff.inDays} ቀን በፊት' : '${diff.inDays} d ago';
  }

  @override
  void dispose() {
    ScreenSecurityService.disable();
    super.dispose();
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

    return Scaffold(
      backgroundColor: bg,
      appBar: widget.embedded
          ? null
          : AppBar(
              backgroundColor: cardBg,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              automaticallyImplyLeading: true,
              leading: IconButton(
                icon: Icon(Icons.arrow_back_ios_new_rounded, color: textColor, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAm ? 'የ12ኛ ክፍል ኢንትራንስ Leaderboard' : 'Entrance 12 Leaderboard',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  Text(
                    _totalParticipants > 0
                        ? '$_totalParticipants ${isAm ? "ተወዳዳሪዎች" : "Ranked Students"} · Top Score & Time'
                        : 'Ranked by highest score % · fastest time',
                    style: TextStyle(fontSize: 11, color: subColor, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, color: Color(0xFF0284C7)),
                  onPressed: () => _loadLeaderboard(),
                ),
              ],
            ),
      body: SafeArea(
        top: !widget.embedded,
        child: Column(
          children: [
            Container(
              color: cardBg,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Stream filter + refresh button when embedded
                  Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: ['All', 'Natural', 'Social'].map((s) {
                              final active = _selectedStream == s;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(s),
                                  selected: active,
                                  onSelected: (_) {
                                    setState(() => _selectedStream = s);
                                    _loadLeaderboard();
                                  },
                                  selectedColor: const Color(0xFF0284C7),
                                  labelStyle: TextStyle(
                                    color: active ? Colors.white : textColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                  backgroundColor: bg,
                                  side: BorderSide(color: border),
                                  showCheckmark: false,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      if (widget.embedded)
                        IconButton(
                          icon: const Icon(Icons.refresh_rounded, color: Color(0xFF0284C7), size: 22),
                          tooltip: isAm ? 'አድስ' : 'Refresh',
                          onPressed: () => _loadLeaderboard(),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Subject filter horizontal scroll
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _subjectFilters.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (ctx, idx) {
                        final subj = _subjectFilters[idx];
                        final active = _selectedSubject == subj;
                        return InkWell(
                          onTap: () {
                            setState(() => _selectedSubject = subj);
                            _loadLeaderboard();
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active ? const Color(0xFF0284C7) : bg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: active ? const Color(0xFF0284C7) : border,
                              ),
                            ),
                            child: Text(
                              subj,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : textColor,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: border),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _isOffline
                      ? _buildOfflineState(textColor, subColor)
                      : _hasError
                          ? _buildErrorState(textColor, subColor, isAm)
                          : (_entries.isEmpty && _currentUserEntry == null)
                              ? _buildEmptyState(textColor, subColor)
                              : RefreshIndicator(
                                  onRefresh: () => _loadLeaderboard(silent: true),
                                  child: ListView(
                                    padding: const EdgeInsets.all(16),
                                    physics: const AlwaysScrollableScrollPhysics(
                                      parent: BouncingScrollPhysics(),
                                    ),
                                    children: [
                                      if (_isCached) ...[
                                        _buildCachedBanner(isAm),
                                        const SizedBox(height: 12),
                                      ],
                                      _buildMyStandingCard(
                                        isDark: isDark,
                                        isAm: isAm,
                                        cardBg: cardBg,
                                        border: border,
                                        textColor: textColor,
                                        subColor: subColor,
                                      ),
                                      const SizedBox(height: 14),
                                      if (_entries.isNotEmpty) ...[
                                        Row(
                                          children: [
                                            Text(
                                              isAm
                                                  ? 'የሁሉም ተማሪዎች ደረጃ'
                                                  : 'All Participants Ranking',
                                              style: GoogleFonts.plusJakartaSans(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: textColor,
                                              ),
                                            ),
                                            const Spacer(),
                                            Text(
                                              '$_totalParticipants ${isAm ? "ተማሪዎች" : "students"}',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: subColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (_selectedSubject == 'All') ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            isAm
                                                ? 'ደረጃው የሁሉም የተፈተኑ የትምህርት ዓይነቶች ድምር ነጥብ ነው።'
                                                : 'Ranked by the combined best score of every subject taken.',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: subColor,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 10),
                                        ...List.generate(_entries.length, (idx) {
                                          final entry = _entries[idx];
                                          return Padding(
                                            padding: const EdgeInsets.only(bottom: 10),
                                            child: _buildRankRow(
                                              entry,
                                              cardBg: cardBg,
                                              border: border,
                                              textColor: textColor,
                                              subColor: subColor,
                                            ),
                                          );
                                        }),
                                        if (_totalParticipants > _entries.length)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 4),
                                            child: Center(
                                              child: Text(
                                                isAm
                                                    ? 'የመጀመሪያዎቹ ${_entries.length} ተማሪዎች ብቻ ይታያሉ'
                                                    : 'Showing the top ${_entries.length} students',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: subColor,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ],
                                  ),
                                ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCachedBanner(bool isAm) {
    final ago = _cachedAgo(isAm);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 16, color: Color(0xFFF59E0B)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isAm
                  ? 'የተቀመጠ ደረጃ እያዩ ነው${ago.isEmpty ? '' : ' ($ago)'}። ለአዲስ ደረጃ ኢንተርኔት ያብሩ።'
                  : 'Showing saved ranking${ago.isEmpty ? '' : ' ($ago)'}. Go online for live results.',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFFF59E0B),
              ),
            ),
          ),
          TextButton(
            onPressed: () => _loadLeaderboard(),
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 30),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(isAm ? 'አድስ' : 'Retry',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(Color textColor, Color subColor, bool isAm) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_sync_rounded, size: 52, color: Color(0xFFF59E0B)),
            const SizedBox(height: 14),
            Text(
              isAm ? 'ደረጃውን መጫን አልተቻለም' : 'Could not load the leaderboard',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isAm
                  ? 'አገልጋዩ ጊዜያዊ ችግር አጋጥሞታል። እባክዎ ትንሽ ቆይተው እንደገና ይሞክሩ።'
                  : 'The server had a temporary problem. Please try again in a moment.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: subColor, height: 1.45),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () => _loadLeaderboard(),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(isAm ? 'እንደገና ሞክር' : 'Try again',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
                minimumSize: const Size(170, 46),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMyStandingCard({
    required bool isDark,
    required bool isAm,
    required Color cardBg,
    required Color border,
    required Color textColor,
    required Color subColor,
  }) {
    final me = _currentUserEntry;
    if (me == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF131C31) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF0284C7).withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.person_search_rounded,
                  color: Color(0xFF0284C7), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAm ? 'የእርስዎ ደረጃ ገና አልተመዘገበም' : 'Your Rank Not Recorded Yet',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isAm
                        ? 'የ $_selectedSubject ፈተናን ሲጨርሱ እዚህ ስንተኛ እንደሆኑ እና ውጤትዎ ይታያል።'
                        : 'Finish a $_selectedSubject Entrance Exam to see your exact # rank here.',
                    style: TextStyle(fontSize: 11.5, color: subColor, height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final String totalLabel =
        _totalParticipants > 0 ? ' / $_totalParticipants' : '';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0284C7), Color(0xFF4F46E5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0284C7).withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isAm ? 'ደረጃዎ' : 'YOUR RANK',
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFE0F2FE),
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '#${me.rank}$totalLabel',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        me.studentName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: me.isPendingLocal
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFF10B981),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        me.isPendingLocal ? 'LOCAL' : 'LIVE',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  me.subjectsCount > 1
                      ? '${me.subjectsCount} subjects · ${me.stream} · Time ${me.formattedTime}'
                      : '${me.subject} · ${me.stream} · Time ${me.formattedTime}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFE0F2FE),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${me.scorePercent}%',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (me.totalQuestions > 0)
                Text(
                  '${me.correctCount}/${me.totalQuestions} Qs',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFBAE6FD),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOfflineState(Color textColor, Color subColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.wifi_off_rounded,
                  color: Color(0xFFEF4444), size: 36),
            ),
            const SizedBox(height: 16),
            Text(
              'Internet Connection Required',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Viewing the live Grade 12 Leaderboard requires an online sync. Turn on Mobile Data or Wi-Fi to load live rankings.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: subColor, height: 1.45),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _loadLeaderboard(),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text(
                'Retry Connection',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
                minimumSize: const Size(180, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(Color textColor, Color subColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.emoji_events_outlined, size: 52, color: subColor),
            const SizedBox(height: 14),
            Text(
              'No Ranked Scores Yet',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Complete a $_selectedSubject Entrance Exam while online to claim Rank #1.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: subColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRankRow(
    EntranceLeaderboardEntry entry, {
    required Color cardBg,
    required Color border,
    required Color textColor,
    required Color subColor,
  }) {
    Color rankColor = subColor;
    if (entry.rank == 1) rankColor = const Color(0xFFF59E0B);
    if (entry.rank == 2) rankColor = const Color(0xFF94A3B8);
    if (entry.rank == 3) rankColor = const Color(0xFFD97706);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: entry.isCurrentUser
            ? const Color(0xFF0284C7).withValues(alpha: 0.12)
            : cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: entry.isCurrentUser ? const Color(0xFF0284C7) : border,
          width: entry.isCurrentUser ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: rankColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '#${entry.rank}',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: entry.rank <= 3 ? rankColor : textColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.isCurrentUser ? '${entry.studentName} (You)' : entry.studentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.subjectsCount > 1
                      ? '${entry.subjectsCount} subjects · ${entry.stream} · Time ${entry.formattedTime}'
                      : '${entry.subject} · ${entry.stream} · Time ${entry.formattedTime}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: subColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${entry.scorePercent}%',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF10B981),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (entry.totalQuestions > 0)
                Text(
                  '${entry.correctCount}/${entry.totalQuestions}',
                  style: TextStyle(
                    fontSize: 11,
                    color: subColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
