import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/student_progress_service.dart';
import 'unit_selection_screen.dart';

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
    _selectedGrade = widget.initialGrade > 0 ? widget.initialGrade : 9;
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
      final rawList = (data['subjectProgressList'] as List<SubjectProgressModel>?) ?? [];
      // Sort subjects by learning progress/process descending while keeping curriculum order on ties
      final sortedList = List<SubjectProgressModel>.from(rawList)
        ..sort((a, b) => b.compositeMastery.compareTo(a.compositeMastery));

      setState(() {
        _progressData = data;
        _subjectList = sortedList;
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
              isAm ? 'የትምህርት እድገት እና ሂደት' : 'Student Learning Progress',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
            Text(
              isAm ? 'ሙሉ ገጽ የትምህርት ሂደት' : 'Full-Page Learning Overview',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: subColor,
              ),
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
        bottom: false,
        child: Column(
          children: [
            // Grade Selector Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: cardBg,
              child: Row(
                children: [
                  Text(
                    isAm ? 'ክፍል:' : 'Grade:',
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
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                decoration: BoxDecoration(
                                  color: isSel
                                      ? const Color(0xFF2563EB)
                                      : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF334155)),
                                  borderRadius: BorderRadius.circular(14),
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

            // Full-width Tab bar
            Container(
              color: cardBg,
              child: TabBar(
                controller: _tabController,
                labelColor: const Color(0xFF2563EB),
                unselectedLabelColor: subColor,
                indicatorColor: const Color(0xFF2563EB),
                indicatorWeight: 3,
                labelStyle: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w800),
                unselectedLabelStyle: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w600),
                tabs: [
                  Tab(text: isAm ? '📊 በሂደት (Process)' : '📊 Overview'),
                  Tab(text: isAm ? '📖 ትምህርቶች' : '📖 By Subject'),
                  Tab(text: isAm ? '🎯 ግቦችና ምክር' : '🎯 Goals & Tips'),
                ],
              ),
            ),

            // Full-Page Tab Content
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
                        // Tab 1: Overview & Process-Based Subject List (No Checkboxes, No Cutoff)
                        _buildProcessOverviewView(
                          overallMastery,
                          streak,
                          totalNotes,
                          totalQs,
                          videos,
                          isAm,
                          isLight,
                          textColor,
                          subColor,
                          cardBg,
                          borderColor,
                        ),

                        // Tab 2: Detailed By-Subject Progress Cards
                        _buildSubjectCardsView(
                          isAm,
                          isLight,
                          textColor,
                          subColor,
                          cardBg,
                          borderColor,
                        ),

                        // Tab 3: Study Goals & Tips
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

  /// 1. Full-Page Overview with Process-Based Subject List (Zero checkboxes, zero cutoff)
  Widget _buildProcessOverviewView(
    int overallMastery,
    int streak,
    int totalNotes,
    int totalQs,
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
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
      children: [
        // Top Hero Card: Overall Mastery & Streak
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF0284C7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2563EB).withValues(alpha: 0.30),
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
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                              isAm ? '$streak ቀን ተከታታይ ጥናት' : '$streak-Day Study Streak',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isAm ? 'አጠቃላይ የትምህርት ብቃት' : 'Overall Learning Mastery',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$overallMastery%',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -1,
                        ),
                      ),
                    ],
                  ),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 78,
                        height: 78,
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
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: (overallMastery / 100.0).clamp(0.0, 1.0),
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF34D399)),
                  minHeight: 7,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 3 Balanced KPI Cards: Short Notes | Practice Qs | Offline Videos (Practice Mode Only)
        Row(
          children: [
            Expanded(
              child: _buildMetricMiniCard(
                icon: Icons.picture_as_pdf_rounded,
                color: const Color(0xFF2563EB),
                label: isAm ? 'ማስታወሻ' : 'Short Notes',
                value: isAm ? '$totalNotes የወረዱ' : '$totalNotes saved',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildMetricMiniCard(
                icon: Icons.track_changes_rounded,
                color: const Color(0xFF10B981),
                label: isAm ? 'ልምምድ' : 'Practice Qs',
                value: isAm ? '$totalQs ጥያቄ' : '$totalQs solved',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildMetricMiniCard(
                icon: Icons.smart_display_rounded,
                color: const Color(0xFF8B5CF6),
                label: isAm ? 'ቪዲዮዎች' : 'Videos',
                value: isAm ? '$videos ቪዲዮ' : '$videos saved',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
            ),
          ],
        ),

        const SizedBox(height: 22),

        // Section Header: Process-based Subject List
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                isAm ? 'የትምህርት ዓይነቶች በሂደት (Subject Process)' : 'Subject List by Progress',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                isAm ? '$_selectedGradeኛ ክፍል' : 'Grade $_selectedGrade',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2563EB),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Process-based Subject Progress List (Full-Width, Zero Checkboxes, Zero Cutoff)
        ..._subjectList.map((item) {
          final color = _getSubjectColor(item.subject);
          final icon = _getSubjectIcon(item.subject);
          final mastery = item.compositeMastery;

          final bool hasNotes = item.notesDownloaded > 0;
          final bool hasPractice = item.practiceQuestionsAttempted > 0;
          final bool hasVideos = item.videosWatched > 0;

          final String statusLabel = mastery >= 80
              ? (isAm ? 'ተጠናቋል' : 'Mastered')
              : (mastery > 0
                  ? (isAm ? 'በሂደት ላይ' : 'In Progress')
                  : (isAm ? 'አልተጀመረም' : 'Not Started'));
          final Color statusColor = mastery >= 80
              ? const Color(0xFF10B981)
              : (mastery > 0 ? const Color(0xFF2563EB) : subColor);

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => _showSubjectDetailBottomSheet(
                item,
                isAm,
                isLight,
                textColor,
                subColor,
                cardBg,
                borderColor,
              ),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor, width: 1.0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.18),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Row 1: Subject Icon + Name + Mastery % Badge
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(icon, size: 18, color: color),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.subject,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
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
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right_rounded, color: subColor, size: 20),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Row 2: Full-width Linear Process Progress Bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: (mastery / 100.0).clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Row 3: 3-Step Learning Process Indicators (Notes -> Practice -> Videos)
                    Row(
                      children: [
                        Expanded(
                          child: _buildProcessStepChip(
                            label: isAm ? 'ማስታወሻ' : 'Notes',
                            value: '${item.notesDownloaded}/${item.totalUnits}',
                            isActive: hasNotes,
                            activeColor: const Color(0xFF2563EB),
                            subColor: subColor,
                            isLight: isLight,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildProcessStepChip(
                            label: isAm ? 'ልምምድ' : 'Practice',
                            value: hasPractice ? '${item.practiceAccuracy}%' : (isAm ? '0%' : '0%'),
                            isActive: hasPractice,
                            activeColor: const Color(0xFF10B981),
                            subColor: subColor,
                            isLight: isLight,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildProcessStepChip(
                            label: isAm ? 'ቪዲዮ' : 'Videos',
                            value: '${item.videosWatched}',
                            isActive: hasVideos,
                            activeColor: const Color(0xFF8B5CF6),
                            subColor: subColor,
                            isLight: isLight,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }),

        const SizedBox(height: 12),

        // Official Progress Card Button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
            icon: const Icon(Icons.badge_rounded, size: 18),
            label: Text(
              isAm ? 'የተማሪ የውጤት ካርድ ይመልከቱ' : 'View Student Progress Card',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
            ),
            onPressed: () => _showReportCardDialog(
              isAm,
              isLight,
              cardBg,
              textColor,
              subColor,
              borderColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProcessStepChip({
    required String label,
    required String value,
    required bool isActive,
    required Color activeColor,
    required Color subColor,
    required bool isLight,
  }) {
    final Color bg = isActive
        ? activeColor.withValues(alpha: isLight ? 0.08 : 0.18)
        : (isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A));
    final Color fg = isActive ? activeColor : subColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isActive ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 13,
            color: fg,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              '$label: $value',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: textColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            label,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: subColor),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  /// 2. By-Subject Deep Dive Cards View (Practice Mode, Notes, Videos)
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

        return InkWell(
          onTap: () => _showSubjectDetailBottomSheet(
            item,
            isAm,
            isLight,
            textColor,
            subColor,
            cardBg,
            borderColor,
          ),
          borderRadius: BorderRadius.circular(16),
          child: Container(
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
                              isAm ? 'ክፍል ${item.grade} • የትምህርት ሂደት' : 'Grade ${item.grade} Curriculum',
                              style: TextStyle(fontSize: 11, color: subColor, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ],
                    ),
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

                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: (mastery / 100.0).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),

                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 10),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildSubStatItem(
                      isAm ? 'ማስታወሻ' : 'Notes',
                      '${item.notesDownloaded}/${item.totalUnits}',
                      Icons.picture_as_pdf_outlined,
                      item.notesDownloaded > 0 ? const Color(0xFF10B981) : subColor,
                    ),
                    _buildSubStatItem(
                      isAm ? 'ልምምድ' : 'Practice',
                      item.practiceQuestionsAttempted > 0 ? '${item.practiceAccuracy}%' : '0%',
                      Icons.track_changes_outlined,
                      item.practiceQuestionsAttempted > 0 ? const Color(0xFF2563EB) : subColor,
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
          ),
        );
      },
    );
  }

  Widget _buildSubStatItem(String title, String val, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(height: 3),
        Text(
          val,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: color),
        ),
        Text(
          title,
          style: const TextStyle(fontSize: 10.5, color: Colors.grey, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  /// 3. Study Goals & Advice View (Notes -> Practice -> Videos)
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
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isLight ? const Color(0xFFEFF6FF) : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isLight ? const Color(0xFFBFDBFE) : const Color(0xFF334155),
            ),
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
                      isAm ? 'የብቃት ማሻሻያ ሂደት (Study Process)' : 'Step-by-Step Study Strategy',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: isLight ? const Color(0xFF1E3A8A) : Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAm
                          ? 'በትምህርትዎ ከፍተኛ ውጤት ለማምጣት በመጀመሪያ የምዕራፍ ማስታወሻዎችን ያውርዱ፣ የልምምድ ጥያቄዎችን ይስሩ፣ እንዲሁም የቪዲዮ ትምህርቶችን ይመልከቱ።'
                          : 'To maximize understanding: first read unit short notes, practice interactive questions with instant explanations, and watch video lessons.',
                      style: TextStyle(
                        fontSize: 12,
                        color: isLight ? const Color(0xFF1E40AF) : const Color(0xFFCBD5E1),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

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
          desc: isAm ? 'መልሶችን ከዝርዝር ማብራሪያና ቀመሮች ጋር ይመልከቱ።' : 'Instant explanations and step-by-step solutions.',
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
          title: isAm ? 'የቪዲዮ ትምህርቶችን ይከታተሉ' : 'Watch Guided Video Lessons',
          desc: isAm ? 'ከባድ ፅንሰ-ሀሳቦችን በቀላል ቪዲዮ ማብራሪያ ይረዱ።' : 'Clear visual walkthroughs for every subject and unit.',
          icon: Icons.smart_display_rounded,
          color: const Color(0xFF8B5CF6),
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
                          isAm
                              ? 'ክፍል $_selectedGrade • አጠቃላይ ብቃት $mastery%'
                              : 'Grade $_selectedGrade • Overall Mastery $mastery%',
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
                      icon: Icons.smart_display_rounded,
                      color: const Color(0xFF8B5CF6),
                      label: isAm ? 'የታዩ ቪዲዮዎች (Video Lessons)' : 'Video Lessons Watched',
                      value: '${item.videosWatched} lessons',
                      textColor: textColor,
                      subColor: subColor,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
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
                        isAm ? 'ማስታወሻና ጥያቄዎችን ይክፈቱ' : 'Study Notes & Practice',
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

  Future<void> _showReportCardDialog(
    bool isAm,
    bool isLight,
    Color cardBg,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) async {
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
                            Text(isAm ? 'ብቃት' : 'Mastery', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        Column(
                          children: [
                            Text('$totalNotes', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1D4ED8))),
                            Text(isAm ? 'ማስታወሻ' : 'Notes', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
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
                            Text('$streak', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF7C3AED))),
                            Text(isAm ? 'ቀናት' : 'Streak', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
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
                                    color: gradeLetter == 'A' || gradeLetter == 'B'
                                        ? const Color(0xFF047857)
                                        : const Color(0xFFB45309),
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
