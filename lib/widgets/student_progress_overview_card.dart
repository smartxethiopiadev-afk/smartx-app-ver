import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/student_progress_service.dart';
import '../screens/student_progress_screen.dart';

/// Clean, lightweight Student Progress Overview Card for the Account tab.
/// Opens the full-page `StudentProgressScreen` on tap.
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
  List<SubjectProgressModel> _subjectList = [];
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
          _subjectList =
              (data['subjectProgressList'] as List<SubjectProgressModel>?) ??
                  [];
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
                ? 'የተማሪው የጥናት ውጤት ታድሷል'
                : 'Student progress refreshed',
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _openFullProgressPage() {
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
  }

  Color _getSubjectColor(String sub) {
    final s = sub.toLowerCase();
    if (s.contains('math')) return const Color(0xFF2563EB);
    if (s.contains('phys')) return const Color(0xFFEF4444);
    if (s.contains('chem')) return const Color(0xFFEA580C);
    if (s.contains('bio')) return const Color(0xFF16A34A);
    if (s.contains('eng')) return const Color(0xFF7C3AED);
    if (s.contains('civ')) return const Color(0xFF0284C7);
    if (s.contains('econ')) return const Color(0xFFD97706);
    if (s.contains('agri')) return const Color(0xFF059669);
    if (s.contains('geo')) return const Color(0xFF0D9488);
    if (s.contains('hist')) return const Color(0xFF9333EA);
    if (s.contains('ict')) return const Color(0xFF4F46E5);
    return const Color(0xFF2563EB);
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

    return InkWell(
      onTap: _openFullProgressPage,
      borderRadius: BorderRadius.circular(20.0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16.0),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20.0),
          border: Border.all(
            color: borderColor,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.22),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row (no truncation, full-page action affordance)
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2563EB), Color(0xFF0EA5E9)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.auto_graph_rounded,
                      color: Colors.white, size: 20),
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
                          fontWeight: FontWeight.w900,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAm
                            ? 'ልምምድ፣ ማስታወሻዎችና ቪዲዮዎች'
                            : 'Practice, Notes & Videos Summary',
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
                  icon: _isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Color(0xFF2563EB)),
                        )
                      : const Icon(Icons.refresh_rounded,
                          color: Color(0xFF2563EB), size: 20),
                  tooltip: isAm ? 'አድስ' : 'Refresh',
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Compact Grade Pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [9, 10, 11, 12].map((g) {
                  final isSelected = _activeGrade == g;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      onTap: () {
                        if (_activeGrade != g) {
                          setState(() => _activeGrade = g);
                          _loadProgress();
                        }
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF2563EB)
                              : (isLight
                                  ? const Color(0xFFF1F5F9)
                                  : const Color(0xFF0F172A)),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF2563EB)
                                : borderColor,
                          ),
                        ),
                        child: Text(
                          isAm ? '$gኛ ክፍል' : 'Grade $g',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected ? Colors.white : textColor,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 14),

            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: CircularProgressIndicator(
                      strokeWidth: 2.2, color: Color(0xFF2563EB)),
                ),
              )
            else ...[
              // Clean Mastery Progress Bar + Streak
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isLight
                      ? const Color(0xFFF8FAFC)
                      : const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.local_fire_department_rounded,
                                color: Color(0xFFF59E0B), size: 17),
                            const SizedBox(width: 6),
                            Text(
                              isAm
                                  ? 'አጠቃላይ እድገት • $streak ቀን'
                                  : 'Overall Mastery • $streak-Day Streak',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '$overallMastery%',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (overallMastery / 100.0).clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: isLight
                            ? const Color(0xFFE2E8F0)
                            : const Color(0xFF334155),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF2563EB)),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // Balanced 3-Column Metrics: Practice Qs | Notes | Videos
              Row(
                children: [
                  _buildCompactStat(
                    icon: Icons.track_changes_rounded,
                    color: const Color(0xFF10B981),
                    value: '$totalQs',
                    label: isAm ? 'ልምምድ' : 'Practice Qs',
                    isLight: isLight,
                    textColor: textColor,
                    subColor: subColor,
                    borderColor: borderColor,
                  ),
                  const SizedBox(width: 8),
                  _buildCompactStat(
                    icon: Icons.picture_as_pdf_rounded,
                    color: const Color(0xFF2563EB),
                    value: '$totalNotes',
                    label: isAm ? 'ማስታወሻ' : 'Notes',
                    isLight: isLight,
                    textColor: textColor,
                    subColor: subColor,
                    borderColor: borderColor,
                  ),
                  const SizedBox(width: 8),
                  _buildCompactStat(
                    icon: Icons.smart_display_rounded,
                    color: const Color(0xFF8B5CF6),
                    value: '$videos',
                    label: isAm ? 'ቪዲዮዎች' : 'Videos',
                    isLight: isLight,
                    textColor: textColor,
                    subColor: subColor,
                    borderColor: borderColor,
                  ),
                ],
              ),

              if (_subjectList.isNotEmpty) ...[
                const SizedBox(height: 12),
                ..._subjectList.take(3).map((sub) {
                  final color = _getSubjectColor(sub.subject);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 90,
                          child: Text(
                            sub.subject,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (sub.compositeMastery / 100.0)
                                  .clamp(0.0, 1.0),
                              minHeight: 6,
                              backgroundColor: isLight
                                  ? const Color(0xFFE2E8F0)
                                  : const Color(0xFF334155),
                              valueColor: AlwaysStoppedAnimation<Color>(color),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${sub.compositeMastery}%',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],

              const SizedBox(height: 12),

              // Dedicated Full-Page Access Button
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: _openFullProgressPage,
                  icon: const Icon(Icons.open_in_full_rounded,
                      size: 16, color: Colors.white),
                  label: Text(
                    isAm ? 'ሙሉ የትምህርት ሂደት ክፈት' : 'Open Full Progress Page',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCompactStat({
    required IconData icon,
    required Color color,
    required String value,
    required String label,
    required bool isLight,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 17),
            const SizedBox(height: 3),
            Text(
              value,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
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
