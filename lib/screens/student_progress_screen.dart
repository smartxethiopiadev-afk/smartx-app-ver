import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/student_progress_service.dart';
import 'unit_selection_screen.dart';
import 'feedback_report_screen.dart';

class StudentProgressScreen extends StatefulWidget {
  final int initialGrade;
  final bool isDarkMode;
  final String languageCode;

  const StudentProgressScreen({
    super.key,
    this.initialGrade = 12,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  State<StudentProgressScreen> createState() => _StudentProgressScreenState();
}

class _StudentProgressScreenState extends State<StudentProgressScreen>
    with SingleTickerProviderStateMixin {
  late int _selectedGrade;
  late TabController _tabController;
  bool _isLoading = true;
  Map<String, dynamic> _progressData = {};
  List<SubjectProgressModel> _subjectList = [];

  @override
  void initState() {
    super.initState();
    _selectedGrade = widget.initialGrade;
    _tabController = TabController(length: 3, vsync: this);
    _loadProgress();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadProgress() async {
    setState(() => _isLoading = true);
    final data = await StudentProgressService.loadFullStudentProgress(_selectedGrade);
    if (mounted) {
      setState(() {
        _progressData = data;
        _subjectList = (data['subjectProgressList'] as List<SubjectProgressModel>?) ?? [];
        _isLoading = false;
      });
    }
  }

  void _switchGrade(int grade) {
    if (_selectedGrade != grade) {
      setState(() => _selectedGrade = grade);
      _loadProgress();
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

  IconData _getSubjectIcon(String sub) {
    final s = sub.toLowerCase();
    if (s.contains('math')) return Icons.functions_rounded;
    if (s.contains('phys')) return Icons.bolt_rounded;
    if (s.contains('chem')) return Icons.science_rounded;
    if (s.contains('bio')) return Icons.biotech_rounded;
    if (s.contains('eng')) return Icons.translate_rounded;
    if (s.contains('civ')) return Icons.gavel_rounded;
    if (s.contains('econ')) return Icons.trending_up_rounded;
    if (s.contains('agri')) return Icons.agriculture_rounded;
    if (s.contains('geo')) return Icons.public_rounded;
    if (s.contains('hist')) return Icons.history_edu_rounded;
    if (s.contains('ict')) return Icons.terminal_rounded;
    return Icons.menu_book_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

    final Color bgColor = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    final int overallMastery = _progressData['overallMastery'] ?? 0;
    final int streak = _progressData['studyStreakDays'] ?? 1;
    final int totalNotes = _progressData['totalNotesDownloaded'] ?? 0;
    final int totalQs = _progressData['totalQuestionsSolved'] ?? 0;
    final int examAvg = _progressData['overallExamAvg'] ?? 0;
    final int videos = _progressData['totalVideosOffline'] ?? 0;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAm ? 'የትምህርት እድገት እና ብቃት' : 'Student Learning Progress',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFF10B981),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  isAm ? 'ዳታቤዝ ተገናኝቷል • Live Sync' : 'Database Connected • Live Sync',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: subColor),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isAm ? 'አድስ' : 'Refresh',
            icon: Icon(Icons.refresh_rounded, color: textColor),
            onPressed: _loadProgress,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 1. Grade Filter Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: cardBg,
              child: Row(
                children: [
                  Text(
                    isAm ? 'ክፍል ምረጥ:' : 'Grade:',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: subColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [9, 10, 11, 12].map((g) {
                          final bool isSel = _selectedGrade == g;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              onTap: () => _switchGrade(g),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isSel ? const Color(0xFF2563EB) : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF334155)),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  isAm ? '$gኛ ክፍል' : 'Grade $g',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                                    color: isSel ? Colors.white : textColor,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            // Tab bar: 1. Table Matrix, 2. Unit Deep Dive, 3. Goals & Advice
            Container(
              color: cardBg,
              child: TabBar(
                controller: _tabController,
                labelColor: const Color(0xFF2563EB),
                unselectedLabelColor: subColor,
                indicatorColor: const Color(0xFF2563EB),
                indicatorWeight: 3,
                labelStyle: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w800),
                unselectedLabelStyle: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w600),
                tabs: [
                  Tab(text: isAm ? '📊 ሰንጠረዥ (Table)' : '📊 Progress Table'),
                  Tab(text: isAm ? '📖 ምዕራፍ በምዕራፍ' : '📖 By Subject'),
                  Tab(text: isAm ? '🎯 ግቦችና ምክር' : '🎯 Goals & Tips'),
                ],
              ),
            ),

            // Main Tab View
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Color(0xFF2563EB),
                      ),
                    )
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        // Tab 1: Comprehensive Progress Matrix Table
                        _buildTableView(
                          overallMastery,
                          streak,
                          totalNotes,
                          totalQs,
                          examAvg,
                          videos,
                          isAm,
                          isLight,
                          textColor,
                          subColor,
                          cardBg,
                          borderColor,
                        ),

                        // Tab 2: By Subject & Unit Breakdown
                        _buildSubjectCardsView(
                          isAm,
                          isLight,
                          textColor,
                          subColor,
                          cardBg,
                          borderColor,
                        ),

                        // Tab 3: Study Goals & Advice
                        _buildGoalsAndTipsView(
                          overallMastery,
                          isAm,
                          isLight,
                          textColor,
                          subColor,
                          cardBg,
                          borderColor,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// 1. Comprehensive Progress Table View matching user prompt
  Widget _buildTableView(
    int overallMastery,
    int streak,
    int totalNotes,
    int totalQs,
    int examAvg,
    int videos,
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        // Top Hero Card: Overall Mastery & Streak
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF0284C7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2563EB).withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.local_fire_department_rounded, size: 14, color: Color(0xFFFBBF24)),
                            const SizedBox(width: 4),
                            Text(
                              isAm ? '$streak ቀን የጥናት ተከታታይነት' : '$streak-Day Streak',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isAm ? 'አጠቃላይ የትምህርት ዝግጁነት' : 'Overall Exam Readiness',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$overallMastery%',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -1,
                        ),
                      ),
                    ],
                  ),

                  // Circular Visual Gauge
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 76,
                        height: 76,
                        child: CircularProgressIndicator(
                          value: (overallMastery / 100.0).clamp(0.05, 1.0),
                          strokeWidth: 8,
                          backgroundColor: Colors.white24,
                          valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                      Icon(
                        overallMastery >= 75
                            ? Icons.emoji_events_rounded
                            : (overallMastery >= 40 ? Icons.trending_up_rounded : Icons.menu_book_rounded),
                        color: Colors.white,
                        size: 30,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Linear Track
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: (overallMastery / 100.0).clamp(0.0, 1.0),
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF34D399)),
                  minHeight: 6,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 4 KPI Summary Cards Row: Short Notes, Practice, Exams, Videos
        Row(
          children: [
            Expanded(
              child: _buildMetricMiniCard(
                icon: Icons.picture_as_pdf_rounded,
                color: const Color(0xFF2563EB),
                label: isAm ? 'ማስታወሻዎች' : 'Short Notes',
                value: '$totalNotes የወረዱ',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMetricMiniCard(
                icon: Icons.track_changes_rounded,
                color: const Color(0xFF10B981),
                label: isAm ? 'የተሰሩ ጥያቄዎች' : 'Practice Qs',
                value: '$totalQs ጥያቄ',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        Row(
          children: [
            Expanded(
              child: _buildMetricMiniCard(
                icon: Icons.timer_rounded,
                color: const Color(0xFFEA580C),
                label: isAm ? 'የፈተና አማካይ' : 'Exam Score',
                value: examAvg > 0 ? '$examAvg%' : (isAm ? 'ያልተሞከረ' : 'No tests'),
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMetricMiniCard(
                icon: Icons.smart_display_rounded,
                color: const Color(0xFF8B5CF6),
                label: isAm ? 'የወረዱ ቪዲዮዎች' : 'Offline Videos',
                value: '$videos ቪዲዮ',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
            ),
          ],
        ),

        const SizedBox(height: 22),

        // Section Title: Progress Data Table
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isAm ? 'የትምህርት አይነቶች ዝርዝር ሰንጠረዥ' : 'Subject Mastery Matrix Table',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
            Text(
              isAm ? 'Grade $_selectedGrade' : 'Grade $_selectedGrade',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2563EB),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // Responsive Scrollable Table Container
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.2),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(
                isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
              ),
              columnSpacing: 20,
              dataRowMinHeight: 48,
              dataRowMaxHeight: 52,
              columns: [
                DataColumn(
                  label: Text(
                    isAm ? 'የትምህርት አይነት' : 'Subject',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: textColor),
                  ),
                ),
                DataColumn(
                  label: Text(
                    isAm ? 'ማስታወሻ' : 'Notes',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: textColor),
                  ),
                ),
                DataColumn(
                  label: Text(
                    isAm ? 'ልምምድ' : 'Practice',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: textColor),
                  ),
                ),
                DataColumn(
                  label: Text(
                    isAm ? 'ፈተና' : 'Exam Avg',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: textColor),
                  ),
                ),
                DataColumn(
                  label: Text(
                    isAm ? 'ብቃት' : 'Mastery',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: textColor),
                  ),
                ),
              ],
              rows: _subjectList.map((item) {
                final color = _getSubjectColor(item.subject);
                final icon = _getSubjectIcon(item.subject);
                final mastery = item.compositeMastery;

                return DataRow(
                  onSelectChanged: (_) => _showSubjectDetailBottomSheet(
                    item,
                    isAm,
                    isLight,
                    textColor,
                    subColor,
                    cardBg,
                    borderColor,
                  ),
                  cells: [
                    // Subject Cell
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(icon, size: 14, color: color),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            item.subject,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Notes Cell
                    DataCell(
                      Text(
                        item.notesDownloaded > 0 ? '${item.notesDownloaded} የወረዱ' : '—',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: item.notesDownloaded > 0 ? const Color(0xFF10B981) : subColor,
                        ),
                      ),
                    ),
                    // Practice Cell
                    DataCell(
                      Text(
                        item.practiceQuestionsAttempted > 0 ? '${item.practiceAccuracy}%' : '—',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: item.practiceQuestionsAttempted > 0 ? const Color(0xFF2563EB) : subColor,
                        ),
                      ),
                    ),
                    // Exam Cell
                    DataCell(
                      Text(
                        item.examAttempts > 0 ? '${item.examAverageScore}%' : '—',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: item.examAttempts > 0 ? const Color(0xFFEA580C) : subColor,
                        ),
                      ),
                    ),
                    // Mastery Badge Cell
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: mastery >= 75
                              ? const Color(0xFFECFDF5)
                              : (mastery >= 40 ? const Color(0xFFEFF6FF) : const Color(0xFFFFFBEB)),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: mastery >= 75
                                ? const Color(0xFF10B981)
                                : (mastery >= 40 ? const Color(0xFF2563EB) : const Color(0xFFF59E0B)),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          '$mastery%',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: mastery >= 75
                                ? const Color(0xFF047857)
                                : (mastery >= 40 ? const Color(0xFF1D4ED8) : const Color(0xFFB45309)),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Action Buttons Row: View Report Card & Open Report Tab
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.badge_rounded, size: 18),
                label: Text(
                  isAm ? 'የተማሪ የውጤት ካርድ' : 'View Report Card',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                onPressed: () => _showReportCardDialog(isAm, isLight, cardBg, textColor, subColor, borderColor),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFEF4444),
                  side: const BorderSide(color: Color(0xFFFCA5A5), width: 1.2),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.report_problem_rounded, size: 18),
                label: Text(
                  isAm ? 'ሪፖርት ታብ' : 'Report Tab',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                onPressed: () {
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
              ),
            ),
          ],
        ),

        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildMetricMiniCard({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    required Color cardBg,
    required Color borderColor,
    required Color textColor,
    required Color subColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1.0),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: subColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 2. By-Subject Deep Dive Cards View
  Widget _buildSubjectCardsView(
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: _subjectList.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = _subjectList[index];
        final color = _getSubjectColor(item.subject);
        final icon = _getSubjectIcon(item.subject);
        final mastery = item.compositeMastery;

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, color: color, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.subject,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          Text(
                            'Grade ${item.grade} Curriculum',
                            style: TextStyle(fontSize: 11, color: subColor, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ],
                  ),
                  // Mastery Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$mastery%',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),

              // Multi-system details: Notes, Practice, Exams, Videos
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildSubStatItem(
                    isAm ? 'ማስታወሻ' : 'Notes',
                    '${item.notesDownloaded}/6',
                    Icons.picture_as_pdf_outlined,
                    item.notesDownloaded > 0 ? const Color(0xFF10B981) : subColor,
                  ),
                  _buildSubStatItem(
                    isAm ? 'ልምምድ' : 'Practice',
                    item.practiceQuestionsAttempted > 0 ? '${item.practiceAccuracy}%' : '—',
                    Icons.track_changes_outlined,
                    item.practiceQuestionsAttempted > 0 ? const Color(0xFF2563EB) : subColor,
                  ),
                  _buildSubStatItem(
                    isAm ? 'ፈተናዎች' : 'Exams',
                    item.examAttempts > 0 ? '${item.examAverageScore}%' : '—',
                    Icons.timer_outlined,
                    item.examAttempts > 0 ? const Color(0xFFEA580C) : subColor,
                  ),
                  _buildSubStatItem(
                    isAm ? 'ቪዲዮዎች' : 'Videos',
                    '${item.videosWatched}',
                    Icons.smart_display_outlined,
                    item.videosWatched > 0 ? const Color(0xFF8B5CF6) : subColor,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSubStatItem(String title, String val, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(height: 3),
        Text(
          val,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color),
        ),
        Text(
          title,
          style: const TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  /// 3. Study Goals & Advice View
  Widget _buildGoalsAndTipsView(
    int overallMastery,
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        // Smart Recommendation Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFBFDBFE)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.psychology_rounded, color: Color(0xFF2563EB), size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAm ? 'የብቃት ማሻሻያ ምክር (Smart Study Plan)' : 'Personalized Exam Strategy',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF1E3A8A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAm
                          ? 'በብሄራዊ ፈተና ከፍተኛ ውጤት ለማስመዝገብ በመጀመሪያ የማጠቃለያ ማስታወሻዎችን ያንብቡ፤ በመቀጠል በምዕራፍ ደረጃ የልምምድ ጥያቄዎችን ሰርተው በፈተና ሞድ ራስዎን ይፈትሹ።'
                          : 'To achieve distinction in national exams: first download chapter short notes, practice questions in study mode, and complete timed exam mode tests.',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF1E40AF), height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Action Steps
        _buildActionStepTile(
          step: '1',
          title: isAm ? 'የምዕራፍ ማጠቃለያ ማስታወሻዎችን ያውርዱ' : 'Download Chapter Short Notes',
          desc: isAm ? 'ያለ ኢንተርኔት ከመስመር ውጭ ሆነው በማንኛውም ሰዓት ያንብቡ።' : 'Read curriculum notes offline 100% without data.',
          icon: Icons.download_for_offline_rounded,
          color: const Color(0xFF2563EB),
          cardBg: cardBg,
          borderColor: borderColor,
          textColor: textColor,
          subColor: subColor,
        ),
        const SizedBox(height: 10),
        _buildActionStepTile(
          step: '2',
          title: isAm ? 'የልምምድ ጥያቄዎችን በየቀኑ ይስሩ' : 'Practice Chapter Quizzes Daily',
          desc: isAm ? 'መልሶችን ከዝርዝር ማብራሪያና ቀመሮች ጋር ይመልከቱ።' : 'Instant explanations and step-by-step math formulas.',
          icon: Icons.track_changes_rounded,
          color: const Color(0xFF10B981),
          cardBg: cardBg,
          borderColor: borderColor,
          textColor: textColor,
          subColor: subColor,
        ),
        const SizedBox(height: 10),
        _buildActionStepTile(
          step: '3',
          title: isAm ? 'በፈተና ሞድ (Exam Mode) ፍጥነትዎን ይለኩ' : 'Test Under Timed Exam Mode',
          desc: isAm ? 'ትክክለኛውን የብሄራዊ ፈተና ሰዓት በመጠበቅ ራስዎን ያዘጋጁ።' : 'Strict time limits to simulate real Ethiopian national exams.',
          icon: Icons.timer_rounded,
          color: const Color(0xFFEA580C),
          cardBg: cardBg,
          borderColor: borderColor,
          textColor: textColor,
          subColor: subColor,
        ),

        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildActionStepTile({
    required String step,
    required String title,
    required String desc,
    required IconData icon,
    required Color color,
    required Color cardBg,
    required Color borderColor,
    required Color textColor,
    required Color subColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              step,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: TextStyle(fontSize: 11.5, color: subColor, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSubjectDetailBottomSheet(
    SubjectProgressModel item,
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    final color = _getSubjectColor(item.subject);
    final icon = _getSubjectIcon(item.subject);
    final mastery = item.compositeMastery;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: subColor.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: color, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.subject,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                          ),
                        ),
                        Text(
                          isAm ? 'Grade $_selectedGrade • አጠቃላይ ብቃት $mastery%' : 'Grade $_selectedGrade • Overall Mastery $mastery%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Metric breakdown grid
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor, width: 0.8),
                ),
                child: Column(
                  children: [
                    _buildModalMetricRow(
                      icon: Icons.picture_as_pdf_rounded,
                      color: const Color(0xFF2563EB),
                      label: isAm ? 'የወረዱ ማጠቃለያዎች (Short Notes)' : 'Short Notes Downloaded',
                      value: '${item.notesDownloaded} / ${item.totalUnits} Units',
                      textColor: textColor,
                      subColor: subColor,
                    ),
                    const Divider(height: 14),
                    _buildModalMetricRow(
                      icon: Icons.assignment_turned_in_rounded,
                      color: const Color(0xFF10B981),
                      label: isAm ? 'የልምምድ ጥያቄዎች (Practice Qs)' : 'Practice Questions Solved',
                      value: '${item.practiceQuestionsAttempted} Qs (${item.practiceAccuracy}% Correct)',
                      textColor: textColor,
                      subColor: subColor,
                    ),
                    const Divider(height: 14),
                    _buildModalMetricRow(
                      icon: Icons.timer_rounded,
                      color: const Color(0xFFEA580C),
                      label: isAm ? 'የሞዴልና ብሔራዊ ፈተናዎች (Exams)' : 'Mock & National Exams',
                      value: item.examAttempts > 0 ? '${item.examAttempts} taken (Avg: ${item.examAverageScore}%)' : (isAm ? 'ያልተሞከረ' : 'Not started'),
                      textColor: textColor,
                      subColor: subColor,
                    ),
                    const Divider(height: 14),
                    _buildModalMetricRow(
                      icon: Icons.smart_display_rounded,
                      color: const Color(0xFF8B5CF6),
                      label: isAm ? 'የታዩ ቪዲዮዎች (Video Tutorials)' : 'Video Lessons Watched',
                      value: '${item.videosWatched} lessons',
                      textColor: textColor,
                      subColor: subColor,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.menu_book_rounded, size: 18),
                      label: Text(
                        isAm ? 'ማስታወሻና ጥያቄዎች' : 'Study Notes & Qs',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => UnitSelectionScreen(
                              grade: _selectedGrade,
                              subjectId: item.subject.toLowerCase(),
                              enTitle: item.subject,
                              amTitle: item.subject,
                              color: color,
                              icon: Icon(icon, color: Colors.white, size: 24),
                              isDarkMode: widget.isDarkMode,
                              languageCode: widget.languageCode,
                              onToggleTheme: () {},
                              onToggleLanguage: () {},
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFEF2F2),
                      foregroundColor: const Color(0xFFDC2626),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                      side: const BorderSide(color: Color(0xFFFCA5A5), width: 1.0),
                    ),
                    icon: const Icon(Icons.report_problem_rounded, size: 18),
                    label: Text(
                      isAm ? 'ስህተት ሪፖርት' : 'Report',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FeedbackReportScreen(
                            isDarkMode: widget.isDarkMode,
                            languageCode: widget.languageCode,
                            initialTabIndex: 0, // Directly opens Report Tab
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModalMetricRow({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    required Color textColor,
    required Color subColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: subColor),
          ),
        ),
        Text(
          value,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: textColor),
        ),
      ],
    );
  }

  Future<void> _showReportCardDialog(bool isAm, bool isLight, Color cardBg, Color textColor, Color subColor, Color borderColor) async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_fullName') ?? prefs.getString('user_name') ?? 'Student';
    final overallMastery = _progressData['overallMastery'] ?? 0;
    final totalNotes = _progressData['totalNotesDownloaded'] ?? 0;
    final totalQs = _progressData['totalQuestionsSolved'] ?? 0;
    final streak = _progressData['studyStreakDays'] ?? 1;

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          contentPadding: const EdgeInsets.all(20),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Color(0xFF2563EB),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.school_rounded, color: Colors.white, size: 32),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'ETHIO CONCEPT CENTER',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isAm ? 'የተማሪ ትምህርት እድገት ካርድ' : 'Official Student Progress Card',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$name • Grade $_selectedGrade',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: subColor),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF10B981), width: 1.0),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            Text('$overallMastery%', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF047857))),
                            Text(isAm ? 'አጠቃላይ ብቃት' : 'Mastery', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        Column(
                          children: [
                            Text('$totalNotes', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1D4ED8))),
                            Text(isAm ? 'ማስታወሻዎች' : 'Notes', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        Column(
                          children: [
                            Text('$totalQs', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFB45309))),
                            Text(isAm ? 'ጥያቄዎች' : 'Questions', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        Column(
                          children: [
                            Text('$streak ቀናት', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF7C3AED))),
                            Text(isAm ? 'ተከታታይነት' : 'Streak', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Subject summary list
                  ..._subjectList.map((s) {
                    final mastery = s.compositeMastery;
                    final gradeLetter = mastery >= 85 ? 'A' : (mastery >= 70 ? 'B' : (mastery >= 50 ? 'C' : 'D'));
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(s.subject, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textColor)),
                          Row(
                            children: [
                              Text('$mastery%  ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: subColor)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: gradeLetter == 'A' || gradeLetter == 'B'
                                      ? const Color(0xFF10B981).withValues(alpha: 0.15)
                                      : const Color(0xFFF59E0B).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  gradeLetter,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: gradeLetter == 'A' || gradeLetter == 'B' ? const Color(0xFF047857) : const Color(0xFFB45309),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(isAm ? 'ዝጋ (Close)' : 'Close Card', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

