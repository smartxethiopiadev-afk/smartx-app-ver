import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/entrance_exam_models.dart';
import '../../services/entrance_exam_service.dart';
import 'entrance_exam_leaderboard_screen.dart';
import 'entrance_subject_selection_screen.dart';

class EntranceStreamSelectionScreen extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;

  const EntranceStreamSelectionScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
  });

  static Future<void> open(
    BuildContext context, {
    required bool isDarkMode,
    required String languageCode,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EntranceStreamSelectionScreen(
          isDarkMode: isDarkMode,
          languageCode: languageCode,
        ),
      ),
    );
  }

  @override
  State<EntranceStreamSelectionScreen> createState() =>
      _EntranceStreamSelectionScreenState();
}

class _EntranceStreamSelectionScreenState
    extends State<EntranceStreamSelectionScreen> {
  bool _hasPass = false;

  @override
  void initState() {
    super.initState();
    _checkPass();
  }

  Future<void> _checkPass() async {
    final access = await EntranceExamService.hasGrade12Access();
    if (mounted) {
      setState(() => _hasPass = access);
    }
  }

  void _openStream(EntranceStream stream) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EntranceSubjectSelectionScreen(
          stream: stream,
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
        ),
      ),
    );
    if (mounted) _checkPass();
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
        title: Text(
          'Entrance Exam 12',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EntranceExamLeaderboardScreen(
                    initialSubject: 'All',
                    isDarkMode: widget.isDarkMode,
                    languageCode: widget.languageCode,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.leaderboard_rounded,
                size: 19, color: Color(0xFF0284C7)),
            label: Text(
              isAm ? 'ደረጃዎች' : 'Leaderboard',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: Color(0xFF0284C7),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          physics: const BouncingScrollPhysics(),
          children: [
            Text(
              isAm ? 'የትምህርት ዘርፍዎን ይምረጡ' : 'Choose Your Stream',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: textColor,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isAm
                  ? 'Grade 12 የብሔራዊ ፈተና (Entrance Exam) — ሙሉ ትምህርት ያለ ምዕራፍ ገደብ (1 ደቂቃ ለእያንዳንዱ ጥያቄ)።'
                  : 'Full-subject Grade 12 National Entrance Exam simulation · 1 min per question · ${_hasPass ? 'Full Pass Active' : 'First 10 questions free'}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: subColor,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),

            _StreamCard(
              stream: EntranceStream.natural,
              subjects: EntranceSubjectMeta.subjectsForStream(EntranceStream.natural),
              isDark: isDark,
              isAm: isAm,
              onTap: () => _openStream(EntranceStream.natural),
            ),
            const SizedBox(height: 16),
            _StreamCard(
              stream: EntranceStream.social,
              subjects: EntranceSubjectMeta.subjectsForStream(EntranceStream.social),
              isDark: isDark,
              isAm: isAm,
              onTap: () => _openStream(EntranceStream.social),
            ),

            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.offline_pin_rounded,
                          color: Color(0xFF10B981), size: 20),
                      const SizedBox(width: 8),
                      Text(
                        isAm ? 'ኦፍላይን እና የቀጥታ ውድድር' : 'Offline Practice & Online Sync',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isAm
                        ? '• ትምህርቶችን በስልክዎ ላይ አውርደው (Offline) መለማመድ ይችላሉ።\n• ውጤት ለመላክ፣ የጥያቄ ስህተት ሪፖርት ለማድረግ እና የቀጥታ Leaderboard ለማየት ኢንተርኔት ያስፈልጋል።'
                        : '• Download any full subject for offline practice.\n• Online connection is required to submit scores, report question errors, and view the live Leaderboard.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: subColor,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StreamCard extends StatelessWidget {
  final EntranceStream stream;
  final List<EntranceSubjectMeta> subjects;
  final bool isDark;
  final bool isAm;
  final VoidCallback onTap;

  const _StreamCard({
    required this.stream,
    required this.subjects,
    required this.isDark,
    required this.isAm,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color cardBg = isDark ? const Color(0xFF111827) : Colors.white;
    final Color border = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
    final Color accent = stream.accentColor;

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(stream.icon, color: accent, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAm ? stream.amharicName : stream.displayName,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${subjects.length} Full Subjects · Grade 12',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded, size: 18, color: subColor),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                subjects.map((s) => s.name).join(' · '),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: subColor,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isAm ? 'ትምህርቶችን ክፈት' : 'Select ${stream.key} Subjects',
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward_rounded,
                        color: Colors.white, size: 18),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
