import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/student_progress_service.dart';
import '../screens/student_progress_screen.dart';

/// Clean, lightweight Student Progress Overview Card for the Account tab.
/// Displays overall mastery, grade filter, practice-mode stats, and
/// a direct button to open the full StudentProgressScreen.
class StudentProgressOverviewCard extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int currentGrade;

  const StudentProgressOverviewCard({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    required this.currentGrade,
  });

  @override
  State<StudentProgressOverviewCard> createState() =>
      _StudentProgressOverviewCardState();
}

class _StudentProgressOverviewCardState
    extends State<StudentProgressOverviewCard> {
  bool _isLoading = true;
  bool _isSyncing = false;
  Map<String, dynamic> _progressData = {};
  late int _activeGrade;

  @override
  void initState() {
    super.initState();
    _activeGrade = widget.currentGrade > 0 ? widget.currentGrade : 9;
    _loadProgress();
  }

  @override
  void didUpdateWidget(covariant StudentProgressOverviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentGrade != widget.currentGrade &&
        widget.currentGrade > 0) {
      _activeGrade = widget.currentGrade;
      _loadProgress();
    }
  }

  Future<void> _loadProgress() async {
    setState(() => _isLoading = true);
    try {
      final data =
          await StudentProgressService.loadFullStudentProgress(_activeGrade);
      if (mounted) {
        setState(() {
          _progressData = data;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _syncWithDatabase() async {
    setState(() => _isSyncing = true);
    await _loadProgress();
    if (mounted) {
      setState(() => _isSyncing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.languageCode == 'am'
                ? 'የተማሪው የጥናት ውጤት ታድሷል!'
                : 'Student progress updated!',
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color innerBg =
        isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    final int overallMastery =
        (_progressData['overallMastery'] as num?)?.toInt() ?? 0;
    final int streak =
        (_progressData['studyStreakDays'] as num?)?.toInt() ?? 1;
    final int totalNotes =
        (_progressData['totalNotesDownloaded'] as num?)?.toInt() ?? 0;
    final int totalQs =
        (_progressData['totalQuestionsSolved'] as num?)?.toInt() ?? 0;
    final int videos =
        (_progressData['totalVideosOffline'] as num?)?.toInt() ?? 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20.0),
        border: Border.all(color: borderColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.035 : 0.18),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.trending_up_rounded,
                  color: Color(0xFF2563EB),
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAm ? 'የተማሪ የጥናት እድገት' : 'Student Progress',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      isAm
                          ? 'የልምምድ ጥያቄዎች፣ ኖቶች እና ቪዲዮዎች'
                          : 'Practice quizzes, notes & videos',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: subColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _isSyncing ? null : _syncWithDatabase,
                visualDensity: VisualDensity.compact,
                icon: _isSyncing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF2563EB),
                        ),
                      )
                    : Icon(
                        Icons.refresh_rounded,
                        color: subColor,
                        size: 20,
                      ),
                tooltip: isAm ? 'አድስ' : 'Refresh',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [9, 10, 11, 12].map((g) {
              final isSelected = _activeGrade == g;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: g == 12 ? 0 : 6),
                  child: InkWell(
                    onTap: () {
                      if (_activeGrade != g) {
                        setState(() => _activeGrade = g);
                        _loadProgress();
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF2563EB) : innerBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF2563EB)
                              : borderColor,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        isAm ? '$gኛ' : 'Grade $g',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected ? Colors.white : textColor,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ),
            )
          else ...[
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: innerBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isAm ? 'አጠቃላይ የጥናት ብቃት' : 'Learning Mastery',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            color: Color(0xFFF59E0B),
                            size: 14,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            isAm ? '$streak ቀን' : '${streak}d streak',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFD97706),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '$overallMastery%',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF2563EB),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (overallMastery / 100.0).clamp(0.0, 1.0),
                      minHeight: 7,
                      backgroundColor: isLight
                          ? const Color(0xFFE2E8F0)
                          : const Color(0xFF334155),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF2563EB),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _buildCompactStat(
                  icon: Icons.check_circle_outline_rounded,
                  iconColor: const Color(0xFF10B981),
                  value: '$totalQs',
                  label: isAm ? 'ልምምድ ጥያቄ' : 'Practice Qs',
                  innerBg: innerBg,
                  borderColor: borderColor,
                  textColor: textColor,
                  subColor: subColor,
                ),
                const SizedBox(width: 8),
                _buildCompactStat(
                  icon: Icons.description_outlined,
                  iconColor: const Color(0xFF2563EB),
                  value: '$totalNotes',
                  label: isAm ? 'ማስታወሻ' : 'Notes',
                  innerBg: innerBg,
                  borderColor: borderColor,
                  textColor: textColor,
                  subColor: subColor,
                ),
                const SizedBox(width: 8),
                _buildCompactStat(
                  icon: Icons.play_circle_outline_rounded,
                  iconColor: const Color(0xFF8B5CF6),
                  value: '$videos',
                  label: isAm ? 'ቪዲዮዎች' : 'Videos',
                  innerBg: innerBg,
                  borderColor: borderColor,
                  textColor: textColor,
                  subColor: subColor,
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StudentProgressScreen(
                        initialGrade: _activeGrade,
                        isDarkMode: widget.isDarkMode,
                        languageCode: widget.languageCode,
                      ),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.bar_chart_rounded,
                  size: 18,
                  color: Colors.white,
                ),
                label: Text(
                  isAm ? 'ሙሉ የጥናት ሪፖርት እይ' : 'View Progress Report',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompactStat({
    required IconData icon,
    required Color iconColor,
    required String value,
    required String label,
    required Color innerBg,
    required Color borderColor,
    required Color textColor,
    required Color subColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: innerBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          children: [
            Icon(icon, color: iconColor, size: 17),
            const SizedBox(height: 4),
            Text(
              value,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14.5,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: subColor,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
