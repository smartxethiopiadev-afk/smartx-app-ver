import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../screens/student_progress_screen.dart';
import '../services/student_progress_service.dart';

/// Compact Student Progress Summary Card for the Account Tab.
/// Matches [AccountPaymentStatusCard] compactness and opens
/// [StudentProgressScreen] full-screen on "View Full Progress".
class StudentProgressSummaryCard extends StatefulWidget {
  final int initialGrade;
  final bool isDarkMode;
  final String languageCode;

  const StudentProgressSummaryCard({
    super.key,
    this.initialGrade = 12,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  State<StudentProgressSummaryCard> createState() =>
      _StudentProgressSummaryCardState();
}

class _StudentProgressSummaryCardState
    extends State<StudentProgressSummaryCard> {
  late int _grade;
  bool _isLoading = true;
  int _overallMastery = 0;
  int _notesDownloaded = 0;
  int _questionsSolved = 0;
  int _streakDays = 1;

  @override
  void initState() {
    super.initState();
    _grade = [9, 10, 11, 12].contains(widget.initialGrade)
        ? widget.initialGrade
        : 12;
    _loadSummary();
  }

  @override
  void didUpdateWidget(covariant StudentProgressSummaryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialGrade != widget.initialGrade &&
        [9, 10, 11, 12].contains(widget.initialGrade)) {
      _grade = widget.initialGrade;
      _loadSummary();
    }
  }

  Future<void> _loadSummary() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final data = await StudentProgressService.loadFullStudentProgress(_grade);
      if (mounted) {
        setState(() {
          _overallMastery = (data['overallMastery'] as num?)?.toInt() ?? 0;
          _notesDownloaded =
              (data['totalNotesDownloaded'] as num?)?.toInt() ?? 0;
          _questionsSolved =
              (data['totalQuestionsSolved'] as num?)?.toInt() ?? 0;
          _streakDays = (data['studyStreakDays'] as num?)?.toInt() ?? 1;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openFullProgress() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StudentProgressScreen(
          initialGrade: _grade,
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
        ),
      ),
    );
    await _loadSummary();
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20.0),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.2),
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
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF059669), Color(0xFF0D9488)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAm ? 'የተማሪ የትምህርት እድገት' : 'Student Progress',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAm
                          ? 'ክፍል $_grade • ዝግጁነት $_overallMastery%'
                          : 'Grade $_grade • $_overallMastery% Readiness',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _loadSummary,
                icon: const Icon(Icons.refresh_rounded, size: 20),
                color: subColor,
                tooltip: isAm ? 'አድስ' : 'Refresh',
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF059669),
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                _buildStatTile(
                  label: isAm ? 'ዝግጁነት' : 'Readiness',
                  value: '$_overallMastery%',
                  color: const Color(0xFF059669),
                  isLight: isLight,
                ),
                const SizedBox(width: 8),
                _buildStatTile(
                  label: isAm ? 'ማስታወሻ' : 'Notes',
                  value: '$_notesDownloaded',
                  color: const Color(0xFF2563EB),
                  isLight: isLight,
                ),
                const SizedBox(width: 8),
                _buildStatTile(
                  label: isAm ? 'ጥያቄዎች' : 'Practice',
                  value: '$_questionsSolved',
                  color: const Color(0xFF7C3AED),
                  isLight: isLight,
                ),
                const SizedBox(width: 8),
                _buildStatTile(
                  label: isAm ? 'ተከታታይ' : 'Streak',
                  value: '${_streakDays}d',
                  color: const Color(0xFFD97706),
                  isLight: isLight,
                ),
              ],
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _openFullProgress,
              icon: const Icon(Icons.open_in_full_rounded, size: 17),
              label: Text(
                isAm ? 'ሙሉ እድገት እና ሰንጠረዥ እይ' : 'View Full Progress',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatTile({
    required String label,
    required String value,
    required Color color,
    required bool isLight,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isLight ? 0.08 : 0.16),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isLight
                    ? const Color(0xFF475569)
                    : const Color(0xFFCBD5E1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
