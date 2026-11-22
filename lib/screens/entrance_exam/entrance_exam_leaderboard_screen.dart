import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/entrance_exam_models.dart';
import '../../services/entrance_exam_service.dart';

class EntranceExamLeaderboardScreen extends StatefulWidget {
  final String initialSubject;
  final String? streamFilter;
  final bool isDarkMode;
  final String languageCode;

  const EntranceExamLeaderboardScreen({
    super.key,
    this.initialSubject = 'All',
    this.streamFilter,
    required this.isDarkMode,
    required this.languageCode,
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
  List<EntranceLeaderboardEntry> _entries = [];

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
    _selectedSubject = widget.initialSubject;
    if (widget.streamFilter != null && widget.streamFilter!.isNotEmpty) {
      _selectedStream = widget.streamFilter!;
    }
    _loadLeaderboard();
  }

  Future<void> _loadLeaderboard() async {
    setState(() => _isLoading = true);
    final res = await EntranceExamService.fetchLiveLeaderboard(
      subject: _selectedSubject,
      streamFilter: _selectedStream,
    );
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _isOffline = res.isOffline;
      _entries = res.entries;
    });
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
              isAm ? 'የ12ኛ ክፍል ኢንትራንስ Leaderboard' : 'Entrance 12 Leaderboard',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            Text(
              'Ranked by highest score % · fastest time',
              style: TextStyle(fontSize: 11, color: subColor, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF0284C7)),
            onPressed: _loadLeaderboard,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: cardBg,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Stream filter
                  Row(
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
                      : _entries.isEmpty
                          ? _buildEmptyState(textColor, subColor)
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              physics: const BouncingScrollPhysics(),
                              itemCount: _entries.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (ctx, idx) {
                                final entry = _entries[idx];
                                return _buildRankRow(
                                  entry,
                                  cardBg: cardBg,
                                  border: border,
                                  textColor: textColor,
                                  subColor: subColor,
                                );
                              },
                            ),
            ),
          ],
        ),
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
              onPressed: _loadLeaderboard,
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
                  '${entry.subject} · ${entry.stream} · Time ${entry.formattedTime}',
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
