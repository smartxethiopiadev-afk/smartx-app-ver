import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/download_analytics_service.dart';
import '../screens/student_progress_screen.dart';
import '../screens/feedback_report_screen.dart';

/// Full Academic Downloads & Practice Mode Analytics Dashboard
/// Tracks:
/// 1. PDF Short Notes Downloaded
/// 2. Question Practice Mode Packages Downloaded & Question Counts
/// 3. Question Exam Mode Sets Downloaded
/// 4. Subject-by-Subject Breakdown
/// 5. Quick access to Student Progress Matrix and Report Issue
class AcademicDownloadsAnalyticsWidget extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int currentGrade;

  const AcademicDownloadsAnalyticsWidget({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    required this.currentGrade,
  });

  @override
  State<AcademicDownloadsAnalyticsWidget> createState() => _AcademicDownloadsAnalyticsWidgetState();
}

class _AcademicDownloadsAnalyticsWidgetState extends State<AcademicDownloadsAnalyticsWidget> {
  bool _isLoading = true;
  int? _selectedFilterGrade;
  Map<String, dynamic> _stats = {};

  @override
  void initState() {
    super.initState();
    _selectedFilterGrade = widget.currentGrade > 0 ? widget.currentGrade : null;
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _isLoading = true);
    try {
      final res = await DownloadAnalyticsService.getAggregatedStatistics(grade: _selectedFilterGrade);
      if (mounted) {
        setState(() {
          _stats = res;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    final int totalPdfs = _stats['totalPdfs'] ?? 0;
    final int totalPracticePkgs = _stats['totalPracticePackages'] ?? 0;
    final int totalPracticeQs = _stats['totalPracticeQuestions'] ?? 0;
    final int totalExamPkgs = _stats['totalExamPackages'] ?? 0;
    final int totalExamQs = _stats['totalExamQuestions'] ?? 0;
    final Map<String, Map<String, int>> subjectMatrix =
        (_stats['subjectMatrix'] as Map<String, Map<String, int>>?) ?? {};
    final List<DownloadEventModel> recentEvents =
        (_stats['recentEvents'] as List<DownloadEventModel>?) ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ----------------------------------------------------
        // 1. Learning Hub: Progress Matrix & Report Action Cards
        // Moved from Home Page to Account Page as requested
        // ----------------------------------------------------
        Row(
          children: [
            // Card 1: Student Progress & Learning Matrix Table
            Expanded(
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StudentProgressScreen(
                        initialGrade: _selectedFilterGrade ?? 9,
                        isDarkMode: widget.isDarkMode,
                        languageCode: widget.languageCode,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isLight
                          ? [const Color(0xFFEFF6FF), const Color(0xFFDBEAFE)]
                          : [const Color(0xFF1E293B), const Color(0xFF0F172A)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFF3B82F6).withValues(alpha: isLight ? 0.35 : 0.45),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2563EB).withValues(alpha: isLight ? 0.08 : 0.2),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.table_chart_rounded, color: Colors.white, size: 16),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFF10B981), width: 0.8),
                            ),
                            child: Text(
                              isAm ? 'ሰንጠረዥ' : 'MATRIX',
                              style: const TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF059669),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isAm ? 'የትምህርት እድገት' : 'Student Progress',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: isLight ? const Color(0xFF0F172A) : Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAm ? 'የውጤትና እድገት ሰንጠረዥ' : 'Mastery & Score Table',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(width: 10),

            // Card 2: Report Problem / Feedback
            Expanded(
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FeedbackReportScreen(
                        isDarkMode: widget.isDarkMode,
                        languageCode: widget.languageCode,
                        initialTabIndex: 0,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isLight
                          ? [const Color(0xFFFEF2F2), const Color(0xFFFEE2E2)]
                          : [const Color(0xFF1E293B), const Color(0xFF1C1917)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFEF4444).withValues(alpha: isLight ? 0.35 : 0.45),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFEF4444).withValues(alpha: isLight ? 0.08 : 0.2),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDC2626),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.report_problem_rounded, color: Colors.white, size: 16),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDC2626).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFDC2626), width: 0.8),
                            ),
                            child: Text(
                              isAm ? 'ሪፖርት' : 'REPORT',
                              style: const TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isAm ? 'ችግር ሪፖርት' : 'Report Issue',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: isLight ? const Color(0xFF0F172A) : Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAm ? 'የጥያቄና ኖት ግብረመልስ' : 'Quiz & Notes Feedback',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // ----------------------------------------------------
        // 2. Download Analytics Header & Grade Switcher
        // ----------------------------------------------------
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAm ? 'የዳውንሎድ እና ልምምድ ትንተና' : 'Download & Practice Analytics',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isAm ? 'ስንት ፒዲኤፍ፣ የልምምድና የፈተና ጥያቄዎች እንዳሉ' : 'Track short notes, practice & exam sets',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: subColor),
                ),
              ],
            ),
            IconButton(
              onPressed: _loadStats,
              icon: const Icon(Icons.refresh_rounded, size: 20),
              color: const Color(0xFF2563EB),
              tooltip: isAm ? 'አድስ' : 'Refresh',
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Grade Filter Chips: [All] [Grade 9] [Grade 10] [Grade 11] [Grade 12]
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _buildGradeChip(null, isAm ? 'ሁሉም ክፍሎች (All)' : 'All Grades', isLight),
              _buildGradeChip(9, isAm ? '9ኛ ክፍል' : 'Grade 9', isLight),
              _buildGradeChip(10, isAm ? '10ኛ ክፍል' : 'Grade 10', isLight),
              _buildGradeChip(11, isAm ? '11ኛ ክፍል' : 'Grade 11', isLight),
              _buildGradeChip(12, isAm ? '12ኛ ክፍል' : 'Grade 12', isLight),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // ----------------------------------------------------
        // 3. Three Key Summary Counters
        // ----------------------------------------------------
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF2563EB)),
              ),
            ),
          )
        else ...[
          Row(
            children: [
              // PDF Notes Card
              Expanded(
                child: _buildMetricCard(
                  icon: Icons.picture_as_pdf_rounded,
                  title: isAm ? 'ፒዲኤፍ ኖቶች' : 'Short Notes',
                  value: '$totalPdfs',
                  sub: isAm ? 'የወረዱ ማጠቃለያዎች' : 'PDFs Cached',
                  color: const Color(0xFF2563EB),
                  isLight: isLight,
                ),
              ),
              const SizedBox(width: 8),

              // Practice Mode Card
              Expanded(
                child: _buildMetricCard(
                  icon: Icons.checklist_rtl_rounded,
                  title: isAm ? 'የልምምድ ሞድ' : 'Practice Mode',
                  value: '$totalPracticePkgs',
                  sub: isAm ? '$totalPracticeQs ጥያቄዎች' : '$totalPracticeQs Questions',
                  color: const Color(0xFF10B981),
                  isLight: isLight,
                ),
              ),
              const SizedBox(width: 8),

              // Exam Mode Card
              Expanded(
                child: _buildMetricCard(
                  icon: Icons.timer_outlined,
                  title: isAm ? 'የፈተና ሞድ' : 'Exam Mode',
                  value: '$totalExamPkgs',
                  sub: isAm ? '$totalExamQs የፈተና ጥያቄ' : '$totalExamQs Exam Qs',
                  color: const Color(0xFFF59E0B),
                  isLight: isLight,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ----------------------------------------------------
          // 4. Subject-by-Subject Matrix Table
          // ----------------------------------------------------
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor, width: 1.1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isAm ? 'የትምህርት አይነቶች ዝርዝር ትንተና' : 'Subject Download Breakdown',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isAm ? 'ዳታቤዝ መዝገብ' : 'DB Logged',
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, thickness: 0.8),

                if (subjectMatrix.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cloud_download_outlined, size: 36, color: subColor.withValues(alpha: 0.5)),
                          const SizedBox(height: 8),
                          Text(
                            isAm
                                ? 'እስካሁን ምንም የወረደ የጥናት ማቴሪያል የለም።\nከNotes ወይም Quizzes ገጽ ያውርዱ።'
                                : 'No materials downloaded yet.\nDownload from Notes or Quizzes tab.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: subColor, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: subjectMatrix.length,
                    separatorBuilder: (_, __) => Divider(height: 1, thickness: 0.6, color: borderColor),
                    itemBuilder: (context, idx) {
                      final subject = subjectMatrix.keys.elementAt(idx);
                      final data = subjectMatrix[subject] ?? {};
                      final pdfCount = data['pdfs'] ?? 0;
                      final practicePkgs = data['practicePkgs'] ?? 0;
                      final practiceQs = data['practiceQs'] ?? 0;
                      final examPkgs = data['examPkgs'] ?? 0;
                      final examQs = data['examQs'] ?? 0;

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: _getSubjectColor(subject).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text(
                                  subject.isNotEmpty ? subject.substring(0, 1).toUpperCase() : 'S',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    color: _getSubjectColor(subject),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    subject,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: textColor,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isAm
                                        ? '$pdfCount ኖቶች • $practiceQs ልምምድ • $examQs ፈተና'
                                        : '$pdfCount Notes • $practiceQs Practice Qs • $examQs Exam Qs',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: subColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildBadgeChip(
                                  label: '$pdfCount',
                                  icon: Icons.picture_as_pdf_rounded,
                                  color: const Color(0xFF2563EB),
                                ),
                                const SizedBox(width: 4),
                                _buildBadgeChip(
                                  label: '$practicePkgs',
                                  icon: Icons.quiz_rounded,
                                  color: const Color(0xFF10B981),
                                ),
                                const SizedBox(width: 4),
                                _buildBadgeChip(
                                  label: '$examPkgs',
                                  icon: Icons.timer_rounded,
                                  color: const Color(0xFFF59E0B),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),

          if (recentEvents.isNotEmpty) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                isAm ? 'የቅርብ ጊዜ እንቅስቃሴዎች (Recent Downloads)' : 'Recent Download History',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: 1.0),
              ),
              child: Column(
                children: recentEvents.take(5).map((e) {
                  return ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 14,
                      backgroundColor: e.contentType == 'pdf_note'
                          ? const Color(0xFF2563EB).withValues(alpha: 0.15)
                          : (e.contentType == 'exam_mode'
                              ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                              : const Color(0xFF10B981).withValues(alpha: 0.15)),
                      child: Icon(
                        e.contentType == 'pdf_note'
                            ? Icons.picture_as_pdf_rounded
                            : (e.contentType == 'exam_mode' ? Icons.timer_rounded : Icons.quiz_rounded),
                        size: 14,
                        color: e.contentType == 'pdf_note'
                            ? const Color(0xFF2563EB)
                            : (e.contentType == 'exam_mode' ? const Color(0xFFF59E0B) : const Color(0xFF10B981)),
                      ),
                    ),
                    title: Text(
                      e.itemTitle,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${e.subject} • Grade ${e.grade}',
                      style: TextStyle(fontSize: 10, color: subColor),
                    ),
                    trailing: Text(
                      '${e.downloadedAt.hour}:${e.downloadedAt.minute.toString().padLeft(2, '0')}',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: subColor),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildGradeChip(int? grade, String label, bool isLight) {
    final bool isSelected = _selectedFilterGrade == grade;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedFilterGrade = grade;
          });
          _loadStats();
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF2563EB)
                : (isLight ? Colors.white : const Color(0xFF1E293B)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF2563EB)
                  : (isLight ? const Color(0xFFCBD5E1) : const Color(0xFF334155)),
              width: 1.0,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected ? Colors.white : (isLight ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMetricCard({
    required IconData icon,
    required String title,
    required String value,
    required String sub,
    required Color color,
    required bool isLight,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isLight ? Colors.white : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isLight ? 0.08 : 0.2),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: isLight ? const Color(0xFF0F172A) : Colors.white,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 1),
          Text(
            sub,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
              color: isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildBadgeChip({
    required String label,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Color _getSubjectColor(String subject) {
    final s = subject.toLowerCase();
    if (s.contains('math') || s.contains('ሂሳብ')) return const Color(0xFF2563EB);
    if (s.contains('phys') || s.contains('ፊዚክስ')) return const Color(0xFF0284C7);
    if (s.contains('chem') || s.contains('ኬሚስትሪ')) return const Color(0xFF10B981);
    if (s.contains('bio') || s.contains('ባዮሎጂ')) return const Color(0xFF059669);
    if (s.contains('eng') || s.contains('እንግሊዝኛ')) return const Color(0xFF8B5CF6);
    if (s.contains('econ') || s.contains('ኢኮኖሚክስ')) return const Color(0xFFEA580C);
    if (s.contains('geo') || s.contains('ጂኦግራፊ')) return const Color(0xFFD97706);
    if (s.contains('hist') || s.contains('ታሪክ')) return const Color(0xFFB45309);
    return const Color(0xFF2563EB);
  }
}
