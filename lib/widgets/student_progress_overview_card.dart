import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/student_progress_service.dart';
import '../screens/student_progress_screen.dart';
import '../screens/feedback_report_screen.dart';

/// Prominently featured Student Progress & Report Overview Card
/// Connects to Supabase `student_learning_progress` database,
/// aggregates multi-dimensional student analytics, and provides direct
/// 1-tap access to Full Progress Matrix and Feedback/Report Center.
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
  State<StudentProgressOverviewCard> createState() => _StudentProgressOverviewCardState();
}

class _StudentProgressOverviewCardState extends State<StudentProgressOverviewCard> {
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
    if (oldWidget.currentGrade != widget.currentGrade && widget.currentGrade > 0) {
      _activeGrade = widget.currentGrade;
      _loadProgress();
    }
  }

  Future<void> _loadProgress() async {
    setState(() => _isLoading = true);
    try {
      final data = await StudentProgressService.loadFullStudentProgress(_activeGrade);
      if (mounted) {
        setState(() {
          _progressData = data;
          _subjectList = (data['subjectProgressList'] as List<SubjectProgressModel>?) ?? [];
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
                ? 'የተማሪው የጥናት ውጤት ከዳታቤዝ ጋር በተሳካ ሁኔታ ተገናኝቷል! 🟢'
                : 'Student progress synchronized with database! 🟢',
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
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
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    final int overallMastery = (_progressData['overallMastery'] as num?)?.toInt() ?? 0;
    final int streak = (_progressData['studyStreakDays'] as num?)?.toInt() ?? 1;
    final int totalNotes = (_progressData['totalNotesDownloaded'] as num?)?.toInt() ?? 0;
    final int totalQs = (_progressData['totalQuestionsSolved'] as num?)?.toInt() ?? 0;
    final int examAvg = (_progressData['overallExamAvg'] as num?)?.toInt() ?? 0;
    final int videos = (_progressData['totalVideosOffline'] as num?)?.toInt() ?? 0;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22.0),
        border: Border.all(
          color: const Color(0xFF2563EB).withValues(alpha: isLight ? 0.35 : 0.6),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2563EB).withValues(alpha: isLight ? 0.08 : 0.25),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Glowing Header with Title & Supabase Sync Button
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isLight
                    ? [const Color(0xFFEFF6FF), const Color(0xFFDBEAFE)]
                    : [const Color(0xFF1E293B), const Color(0xFF0F172A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(21)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.auto_graph_rounded, color: Colors.white, size: 22),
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
                              isAm ? 'የተማሪ ውጤትና ሪፖርት' : 'Student Progress & Report',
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
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.cloud_done_rounded, color: Color(0xFF10B981), size: 11),
                                SizedBox(width: 3),
                                Text(
                                  'DB Live',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAm
                            ? 'የፈተና፣ የጥያቄ፣ የቪዲዮና ማጠቃለያዎች ብቃት'
                            : 'Exams, Quizzes, Videos & Notes Analytics',
                        style: TextStyle(fontSize: 11.5, color: subColor, fontWeight: FontWeight.w500),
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
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF2563EB)),
                        )
                      : const Icon(Icons.sync_rounded, color: Color(0xFF2563EB), size: 21),
                  tooltip: isAm ? 'ከዳታቤዝ አድስ' : 'Sync with Database',
                ),
              ],
            ),
          ),

          // 2. Grade Filter Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SingleChildScrollView(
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
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF2563EB)
                              : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A)),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? const Color(0xFF2563EB) : borderColor,
                          ),
                        ),
                        child: Text(
                          isAm ? '$gኛ ክፍል' : 'Grade $g',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                            color: isSelected ? Colors.white : textColor,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // 3. Main Metrics Grid & Progress Gauge
          Padding(
            padding: const EdgeInsets.all(16),
            child: _isLoading
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF2563EB)),
                    ),
                  )
                : Column(
                    children: [
                      // Mastery Bar Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF2563EB).withValues(alpha: 0.15),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.military_tech_rounded, color: Color(0xFF2563EB), size: 18),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      isAm ? 'አጠቃላይ የትምህርት ብቃት ደረጃ' : 'Overall Learning Mastery',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: textColor,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '$overallMastery%',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: const Color(0xFF2563EB),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: (overallMastery / 100.0).clamp(0.0, 1.0),
                                minHeight: 8,
                                backgroundColor: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2563EB)),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.local_fire_department_rounded, color: Color(0xFFF59E0B), size: 15),
                                    const SizedBox(width: 4),
                                    Text(
                                      isAm ? '$streak ተከታታይ ቀናት ጥናት' : '$streak Day Study Streak',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFD97706)),
                                    ),
                                  ],
                                ),
                                Text(
                                  overallMastery >= 80
                                      ? (isAm ? 'ከፍተኛ ብቃት 🏆' : 'Mastered 🏆')
                                      : (overallMastery >= 50
                                          ? (isAm ? 'ጥሩ እድገት 🚀' : 'Advanced 🚀')
                                          : (isAm ? 'በመሻሻል ላይ 📈' : 'In Progress 📈')),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: overallMastery >= 50 ? const Color(0xFF10B981) : const Color(0xFF0284C7),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // 4 Metric Badges: Questions, Exams, Notes, Videos
                      Row(
                        children: [
                          _buildMetricItem(
                            icon: Icons.assignment_turned_in_rounded,
                            iconColor: const Color(0xFF10B981),
                            value: '$totalQs',
                            label: isAm ? 'የተመለሱ ጥያቄዎች' : 'Questions Solved',
                            isLight: isLight,
                            textColor: textColor,
                            subColor: subColor,
                            borderColor: borderColor,
                          ),
                          const SizedBox(width: 8),
                          _buildMetricItem(
                            icon: Icons.track_changes_rounded,
                            iconColor: const Color(0xFF2563EB),
                            value: '$examAvg%',
                            label: isAm ? 'የፈተና አማካኝ' : 'Exam Average',
                            isLight: isLight,
                            textColor: textColor,
                            subColor: subColor,
                            borderColor: borderColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildMetricItem(
                            icon: Icons.picture_as_pdf_rounded,
                            iconColor: const Color(0xFFEF4444),
                            value: '$totalNotes',
                            label: isAm ? 'የወረዱ ኖቶች' : 'Offline Notes',
                            isLight: isLight,
                            textColor: textColor,
                            subColor: subColor,
                            borderColor: borderColor,
                          ),
                          const SizedBox(width: 8),
                          _buildMetricItem(
                            icon: Icons.smart_display_rounded,
                            iconColor: const Color(0xFF8B5CF6),
                            value: '$videos',
                            label: isAm ? 'የወረዱ ቪዲዮዎች' : 'Offline Videos',
                            isLight: isLight,
                            textColor: textColor,
                            subColor: subColor,
                            borderColor: borderColor,
                          ),
                        ],
                      ),

                      // Subject Mastery Preview
                      if (_subjectList.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isAm ? 'የትምህርት ዓይነቶች ብቃት (Subjects)' : 'Subject Mastery Breakdown',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                              ),
                            ),
                            Text(
                              '${_subjectList.length} ${isAm ? "ትምህርቶች" : "Subjects"}',
                              style: TextStyle(fontSize: 11, color: subColor),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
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
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textColor),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: (sub.compositeMastery / 100.0).clamp(0.0, 1.0),
                                      minHeight: 6,
                                      backgroundColor: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                                      valueColor: AlwaysStoppedAnimation<Color>(color),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${sub.compositeMastery}%',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: color),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],

                      const SizedBox(height: 16),

                      // 4. Two Large Action Buttons: Full Progress & Feedback/Report
                      Row(
                        children: [
                          Expanded(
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
                              icon: const Icon(Icons.analytics_rounded, size: 17, color: Colors.white),
                              label: Text(
                                isAm ? 'ሙሉ ማትሪክስ ሪፖርት' : 'Full Progress Matrix',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2563EB),
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => FeedbackReportScreen(
                                      isDarkMode: widget.isDarkMode,
                                      languageCode: widget.languageCode,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.report_problem_rounded, size: 17, color: Color(0xFF059669)),
                              label: Text(
                                isAm ? 'ችግር / አስተያየት ሪፖርት' : 'Report / Feedback',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF059669),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Color(0xFF10B981), width: 1.3),
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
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

  Widget _buildMetricItem({
    required IconData icon,
    required Color iconColor,
    required String value,
    required String label,
    required bool isLight,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: iconColor, size: 16),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                    ),
                  ),
                  Text(
                    label,
                    style: TextStyle(fontSize: 10, color: subColor, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
