import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/feedback_service.dart';

class FeedbackReportScreen extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int initialTabIndex; // 0: Feedback, 1: Report Tab, 2: History

  const FeedbackReportScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.initialTabIndex = 0,
  });

  @override
  State<FeedbackReportScreen> createState() => _FeedbackReportScreenState();
}

class _FeedbackReportScreenState extends State<FeedbackReportScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Feedback Form State
  int _rating = 5;
  String _feedbackCategory = 'Content Quality';
  final TextEditingController _feedbackController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();

  // Report Form State
  String _issueType = 'Wrong Quiz Answer Key';
  String _reportSubject = 'Mathematics';
  int _reportGrade = 12;
  int _reportUnit = 1;
  String _urgency = 'normal';
  final TextEditingController _reportTitleController = TextEditingController();
  final TextEditingController _reportDescController = TextEditingController();

  bool _isSubmitting = false;
  List<FeedbackReportItem> _historyItems = [];
  bool _isLoadingHistory = true;

  // Database Monitoring State for Owner/Supervisor
  List<FeedbackReportItem> _databaseReports = [];
  bool _isLoadingDbReports = true;
  String _dbFilter = 'all'; // 'all', 'report', 'feedback', 'pending', 'resolved'

  final List<String> _feedbackCategories = [
    'Content Quality',
    'Short Notes',
    'Video Lessons',
    'Quizzes & Exams',
    'App Speed & Offline',
    'Feature Suggestion',
  ];

  final List<String> _issueTypes = [
    'Wrong Quiz Answer Key',
    'Typo in Short Notes',
    'Video Buffering / Broken',
    'Activation Code / Payment',
    'PDF Not Opening',
    'App Crash or Glitch',
  ];

  final List<String> _subjects = [
    'Mathematics',
    'Physics',
    'Chemistry',
    'Biology',
    'English',
    'Civics',
    'Economics',
    'Agriculture',
    'Geography',
    'History',
    'ICT',
    'General App Issue',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
    _loadUserDefaultInfo();
    _loadHistory();
    _loadDatabaseReports();
  }

  Future<void> _loadDatabaseReports() async {
    setState(() => _isLoadingDbReports = true);
    final items = await FeedbackService.fetchAllDatabaseReports();
    if (mounted) {
      setState(() {
        _databaseReports = items;
        _isLoadingDbReports = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _feedbackController.dispose();
    _nameController.dispose();
    _contactController.dispose();
    _reportTitleController.dispose();
    _reportDescController.dispose();
    super.dispose();
  }

  Future<void> _loadUserDefaultInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_fullName') ?? prefs.getString('user_name') ?? '';
    final phone = prefs.getString('user_phone') ?? '';
    final gradeStr = prefs.getString('user_grade') ?? '12';
    if (mounted) {
      setState(() {
        if (name.isNotEmpty) _nameController.text = name;
        if (phone.isNotEmpty) _contactController.text = phone;
        _reportGrade = int.tryParse(gradeStr) ?? 12;
      });
    }
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoadingHistory = true);
    final items = await FeedbackService.getSubmittedItems();
    if (mounted) {
      setState(() {
        _historyItems = items;
        _isLoadingHistory = false;
      });
    }
  }

  Future<void> _submitFeedback() async {
    final text = _feedbackController.text.trim();
    if (text.isEmpty) {
      _showToast(widget.languageCode == 'am' ? 'እባክዎ አስተያየትዎን ያስገቡ' : 'Please enter your feedback');
      return;
    }

    setState(() => _isSubmitting = true);

    final item = FeedbackReportItem(
      id: FeedbackService.generateTicketId(),
      type: 'feedback',
      category: _feedbackCategory,
      rating: _rating,
      grade: 'Grade $_reportGrade',
      subject: _reportSubject,
      title: '$_rating-Star Rating: $_feedbackCategory',
      description: text,
      authorName: _nameController.text.trim().isNotEmpty ? _nameController.text.trim() : 'Student',
      authorPhone: _contactController.text.trim(),
      urgency: 'normal',
      status: 'received',
      createdAt: DateTime.now(),
    );

    final success = await FeedbackService.submitItem(item);
    setState(() => _isSubmitting = false);

    if (success && mounted) {
      _feedbackController.clear();
      _showSuccessDialog(
        title: widget.languageCode == 'am' ? 'እናመሰግናለን! 🙏' : 'Thank You! 🙏',
        message: widget.languageCode == 'am'
            ? 'አስተያየትዎ በተሳካ ሁኔታ ደርሶናል (ቲኬት ${item.id})። መተግበሪያውን ለማሻሻል እንጠቀምበታለን።'
            : 'Your feedback was submitted successfully (${item.id}). We appreciate your contribution to making the app better!',
      );
      _loadHistory();
    }
  }

  Future<void> _submitReport() async {
    final title = _reportTitleController.text.trim();
    final desc = _reportDescController.text.trim();
    if (title.isEmpty || desc.isEmpty) {
      _showToast(widget.languageCode == 'am' ? 'እባክዎ የችግሩን ርዕስና ዝርዝር ያስገቡ' : 'Please provide issue title and details');
      return;
    }

    setState(() => _isSubmitting = true);

    final item = FeedbackReportItem(
      id: FeedbackService.generateTicketId(),
      type: 'report',
      category: _issueType,
      grade: 'Grade $_reportGrade',
      subject: _reportSubject,
      unitNumber: _reportUnit,
      title: title,
      description: desc,
      authorName: _nameController.text.trim().isNotEmpty ? _nameController.text.trim() : 'Student',
      authorPhone: _contactController.text.trim(),
      urgency: _urgency,
      status: 'under_review',
      createdAt: DateTime.now(),
    );

    final success = await FeedbackService.submitItem(item);
    setState(() => _isSubmitting = false);

    if (success && mounted) {
      _reportTitleController.clear();
      _reportDescController.clear();
      _showSuccessDialog(
        title: widget.languageCode == 'am' ? 'ሪፖርትዎ ተመዝግቧል! 🚨' : 'Report Logged! 🚨',
        message: widget.languageCode == 'am'
            ? 'ያጋጠመዎት ችግር በቲኬት ቁጥር ${item.id} ተመዝግቧል። የቴክኒክ ቡድናችን በፍጥነት ይመረምረዋል!'
            : 'Your issue has been logged with ticket ID ${item.id}. Our technical team will review and resolve it promptly!',
        ticketId: item.id,
      );
      _loadHistory();
    }
  }

  void _showToast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFFEF4444),
      ),
    );
  }

  void _showSuccessDialog({required String title, required String message, String? ticketId}) {
    final bool isAm = widget.languageCode == 'am';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 28),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w900, fontSize: 17),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message, style: const TextStyle(fontSize: 13, height: 1.4)),
            if (ticketId != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF93C5FD)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.confirmation_number_rounded, size: 16, color: Color(0xFF2563EB)),
                    const SizedBox(width: 6),
                    Text(
                      'Ticket: $ticketId',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E40AF), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (ticketId != null)
            TextButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                FeedbackService.openTelegramSupport(
                  message: 'ሰላም! የሪፖርት ቲኬት ቁጥር $ticketId አስመልክቶ ፈጣን ድጋፍ እፈልጋለሁ።',
                );
              },
              icon: const Icon(Icons.send_rounded, size: 16, color: Color(0xFF0284C7)),
              label: Text(
                isAm ? 'በቴሌግራም አግኝ' : 'Telegram Support',
                style: const TextStyle(color: Color(0xFF0284C7), fontWeight: FontWeight.w700),
              ),
            ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _tabController.animateTo(2); // Jump to history tab
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(isAm ? 'እሺ' : 'OK', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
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
        title: Text(
          isAm ? 'አስተያየትና ችግር ሪፖርት ማድረጊያ' : 'Feedback & Issue Reports',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16.5,
            fontWeight: FontWeight.w900,
            color: textColor,
          ),
        ),
        actions: [
          IconButton(
            tooltip: isAm ? 'የቴሌግራም ድጋፍ' : 'Telegram Support',
            icon: const Icon(Icons.headset_mic_rounded, color: Color(0xFF0284C7)),
            onPressed: () => FeedbackService.openTelegramSupport(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: const Color(0xFF2563EB),
          unselectedLabelColor: subColor,
          indicatorColor: const Color(0xFF2563EB),
          indicatorWeight: 3,
          labelStyle: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w800),
          unselectedLabelStyle: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w600),
          tabs: [
            Tab(text: isAm ? '💬 አስተያየት' : '💬 Feedback'),
            Tab(text: isAm ? '🚨 ሪፖርት ታብ' : '🚨 Report Tab'),
            Tab(text: isAm ? '📋 የኔ ታሪክ' : '📋 My Tickets'),
            Tab(text: isAm ? '🛡️ ዳታቤዝ ሞኒተር' : '🛡️ DB Monitor'),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            // Tab 1: Feedback Form
            _buildFeedbackTab(isAm, isLight, textColor, subColor, cardBg, borderColor),

            // Tab 2: Issue Report Form (The user's requested Report Tab!)
            _buildReportTab(isAm, isLight, textColor, subColor, cardBg, borderColor),

            // Tab 3: History & Ticket Status
            _buildHistoryTab(isAm, isLight, textColor, subColor, cardBg, borderColor),

            // Tab 4: Database Monitor (Tracking all reports from Supabase database!)
            _buildDatabaseMonitorTab(isAm, isLight, textColor, subColor, cardBg, borderColor),
          ],
        ),
      ),
    );
  }

  /// TAB 1: User Feedback & Star Rating Form
  Widget _buildFeedbackTab(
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
        // Star Rating Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              Text(
                isAm ? 'የትምህርት ልምድዎን ደረጃ ይስጡ' : 'Rate Your Learning Experience',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final starIndex = index + 1;
                  return IconButton(
                    iconSize: 34,
                    icon: Icon(
                      starIndex <= _rating ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: starIndex <= _rating ? const Color(0xFFF59E0B) : subColor,
                    ),
                    onPressed: () => setState(() => _rating = starIndex),
                  );
                }),
              ),
              Text(
                _getRatingText(_rating, isAm),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFF59E0B),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Category Chips
        Text(
          isAm ? 'የአስተያየት ዘርፍ ይምረጡ' : 'Select Feedback Topic',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: textColor),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _feedbackCategories.map((cat) {
            final isSel = _feedbackCategory == cat;
            return ChoiceChip(
              label: Text(cat),
              selected: isSel,
              onSelected: (_) => setState(() => _feedbackCategory = cat),
              selectedColor: const Color(0xFF2563EB),
              labelStyle: TextStyle(
                color: isSel ? Colors.white : textColor,
                fontSize: 12,
                fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
              ),
              backgroundColor: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
            );
          }).toList(),
        ),

        const SizedBox(height: 16),

        // Text Feedback Input
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: TextField(
            controller: _feedbackController,
            maxLines: 4,
            style: TextStyle(color: textColor, fontSize: 13),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: isAm
                  ? 'ምን ወደዱት? ምን ቢሻሻል ይመርጣሉ? ዝርዝር ሀሳብዎን እዚህ ያካፍሉን...'
                  : 'What do you like? What features would you like to see improved? Share your thoughts...',
              hintStyle: TextStyle(color: subColor, fontSize: 12.5),
            ),
          ),
        ),

        const SizedBox(height: 20),

        // Submit Button
        ElevatedButton(
          onPressed: _isSubmitting ? null : _submitFeedback,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: _isSubmitting
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text(
                  isAm ? 'አስተያየትን ላክ (Submit Feedback)' : 'Submit Feedback',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                ),
        ),
      ],
    );
  }

  /// TAB 2: The Dedicated Report Tab (Reporting Content Bugs, Typos, Video issues, etc.)
  Widget _buildReportTab(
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
        // Report Header Alert
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFECACA)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.report_problem_rounded, color: Color(0xFFEF4444), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAm ? 'ችግር ሪፖርት ማድረጊያ ፎርም' : 'Issue & Bug Reporting Hub',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF991B1B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAm
                          ? 'በጥያቄዎች ላይ የተሳሳተ መልስ፣ በቪዲዮዎች ወይም በማስታወሻዎች ላይ ችግር ካጋጠመዎት እባክዎን እዚህ ያሳውቁን። ፈጣን እርምት ይደረጋል!'
                          : 'Report typos, incorrect answer keys in quizzes, broken video streams, or download bugs. Our team investigates each ticket!',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFFB91C1C), height: 1.3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 1. Issue Type Chips
        Text(
          isAm ? 'የችግሩ አይነት (Issue Category)' : 'Issue Type',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: textColor),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _issueTypes.map((type) {
            final isSel = _issueType == type;
            return ChoiceChip(
              label: Text(type),
              selected: isSel,
              onSelected: (_) => setState(() => _issueType = type),
              selectedColor: const Color(0xFFEF4444),
              labelStyle: TextStyle(
                color: isSel ? Colors.white : textColor,
                fontSize: 11.5,
                fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
              ),
              backgroundColor: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
            );
          }).toList(),
        ),

        const SizedBox(height: 16),

        // 2. Subject & Grade Selector
        Row(
          children: [
            // Subject Dropdown
            Expanded(
              flex: 3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _reportSubject,
                    dropdownColor: cardBg,
                    style: TextStyle(color: textColor, fontSize: 13, fontWeight: FontWeight.w700),
                    onChanged: (val) {
                      if (val != null) setState(() => _reportSubject = val);
                    },
                    items: _subjects
                        .map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis)))
                        .toList(),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            // Grade Dropdown
            Expanded(
              flex: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _reportGrade,
                    dropdownColor: cardBg,
                    style: TextStyle(color: textColor, fontSize: 13, fontWeight: FontWeight.w700),
                    onChanged: (val) {
                      if (val != null) setState(() => _reportGrade = val);
                    },
                    items: [9, 10, 11, 12]
                        .map((g) => DropdownMenuItem(value: g, child: Text('Grade $g')))
                        .toList(),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Unit number input
        Row(
          children: [
            Text(
              isAm ? 'ምዕራፍ (Unit):' : 'Unit Number:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: subColor),
            ),
            const SizedBox(width: 10),
            ...[1, 2, 3, 4, 5, 6].map((u) {
              final isSel = _reportUnit == u;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  onTap: () => setState(() => _reportUnit = u),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: isSel ? const Color(0xFFEF4444) : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF334155)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'U$u',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isSel ? Colors.white : textColor,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),

        const SizedBox(height: 14),

        // Report Title Input
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: TextField(
            controller: _reportTitleController,
            style: TextStyle(color: textColor, fontSize: 13, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: isAm ? 'የችግሩ አጭር ርዕስ (ለምሳሌ፡ የጥያቄ ቁጥር 14 የተሳሳተ መልስ)' : 'Short summary of issue (e.g. Question 14 answer key typo)',
              hintStyle: TextStyle(color: subColor, fontSize: 12.5),
            ),
          ),
        ),

        const SizedBox(height: 10),

        // Report Description Input
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: TextField(
            controller: _reportDescController,
            maxLines: 4,
            style: TextStyle(color: textColor, fontSize: 13),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: isAm
                  ? 'ችግሩን በዝርዝር ያስረዱ። ጥያቄ ቁጥር፣ ትክክለኛ መሆን ያለበት መልስ ወይም የቪዲዮ ክፍል ይጥቀሱ...'
                  : 'Describe the problem in detail. Include question number, what the correct answer should be, or error message...',
              hintStyle: TextStyle(color: subColor, fontSize: 12.5),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Urgency Radio
        Row(
          children: [
            Text(
              isAm ? 'አጣዳፊነት:' : 'Urgency:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: subColor),
            ),
            const SizedBox(width: 8),
            _buildUrgencyChip('normal', isAm ? 'መደበኛ' : 'Normal', const Color(0xFF2563EB)),
            const SizedBox(width: 6),
            _buildUrgencyChip('urgent', isAm ? 'ፈጣን መፍትሄ 🚨' : 'Urgent 🚨', const Color(0xFFEF4444)),
          ],
        ),

        const SizedBox(height: 20),

        // Submit Report Button
        ElevatedButton.icon(
          onPressed: _isSubmitting ? null : _submitReport,
          icon: const Icon(Icons.send_rounded, size: 18),
          label: Text(
            isAm ? 'ሪፖርቱን ላክ (Submit Report)' : 'Submit Report Ticket',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFEF4444),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),

        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildUrgencyChip(String key, String label, Color color) {
    final isSel = _urgency == key;
    return InkWell(
      onTap: () => setState(() => _urgency = key),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSel ? color : color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: isSel ? Colors.white : color,
          ),
        ),
      ),
    );
  }

  /// TAB 3: History & Ticket Status
  Widget _buildHistoryTab(
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    if (_isLoadingHistory) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }

    if (_historyItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_rounded, size: 48, color: subColor),
            const SizedBox(height: 8),
            Text(
              isAm ? 'ምንም የተመዘገበ ሪፖርት የለም' : 'No submitted tickets yet',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: textColor),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: _historyItems.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = _historyItems[index];
        final isReport = item.type == 'report';

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isReport ? const Color(0xFFFEE2E2) : const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item.id,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: isReport ? const Color(0xFFDC2626) : const Color(0xFF2563EB),
                      ),
                    ),
                  ),
                  _buildStatusChip(item.status, isAm),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                item.title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.description,
                style: TextStyle(fontSize: 12, color: subColor, height: 1.3),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (item.adminNotes.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.verified_rounded, size: 16, color: Color(0xFF059669)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAm ? 'ምላሽ ከአስተዳዳሪው (Admin Response):' : 'Official Admin Response:',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF047857),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.adminNotes,
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF065F46), height: 1.3),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${item.subject} • ${item.grade}',
                    style: TextStyle(fontSize: 10.5, color: subColor, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    _formatDate(item.createdAt),
                    style: TextStyle(fontSize: 10.5, color: subColor),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatusChip(String status, bool isAm) {
    Color bg;
    Color text;
    String label;
    if (status == 'resolved') {
      bg = const Color(0xFFECFDF5);
      text = const Color(0xFF059669);
      label = isAm ? 'ተፈቷል ✅' : 'Resolved ✅';
    } else if (status == 'under_review') {
      bg = const Color(0xFFFFFBEB);
      text = const Color(0xFFD97706);
      label = isAm ? 'በግምገማ ላይ 🟡' : 'Under Review 🟡';
    } else {
      bg = const Color(0xFFEFF6FF);
      text = const Color(0xFF2563EB);
      label = isAm ? 'ደርሷል 📥' : 'Received 📥';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: text),
      ),
    );
  }

  String _getRatingText(int rating, bool isAm) {
    switch (rating) {
      case 5:
        return isAm ? 'እጅግ በጣም ጥሩ! 🌟🌟🌟🌟🌟' : 'Excellent! Outstanding Experience 🌟';
      case 4:
        return isAm ? 'በጣም ጥሩ 👍' : 'Very Good 👍';
      case 3:
        return isAm ? 'ጥሩ 🙂' : 'Good 🙂';
      case 2:
        return isAm ? 'መሻሻል ይፈልጋል 😐' : 'Needs Improvement 😐';
      default:
        return isAm ? 'ደካማ 😞' : 'Poor 😞';
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  /// TAB 4: Database Monitor Tab (Allows owner/supervisor to track & manage all reports directly from Supabase)
  Widget _buildDatabaseMonitorTab(
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    if (_isLoadingDbReports) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF2563EB),
          strokeWidth: 2.5,
        ),
      );
    }

    // Filter items based on selected chip
    List<FeedbackReportItem> filtered = _databaseReports.where((item) {
      if (_dbFilter == 'report') return item.type == 'report';
      if (_dbFilter == 'feedback') return item.type == 'feedback';
      if (_dbFilter == 'pending') return item.status == 'under_review' || item.status == 'investigating' || item.status == 'received';
      if (_dbFilter == 'resolved') return item.status == 'resolved';
      return true;
    }).toList();

    final totalCount = _databaseReports.length;
    final pendingCount = _databaseReports.where((e) => e.status != 'resolved' && e.status != 'closed').length;
    final resolvedCount = _databaseReports.where((e) => e.status == 'resolved').length;

    return RefreshIndicator(
      onRefresh: _loadDatabaseReports,
      color: const Color(0xFF2563EB),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.all(16),
        children: [
          // Database Hero Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF0369A1)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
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
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0284C7).withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.dns_rounded, color: Color(0xFF38BDF8), size: 20),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAm ? 'የቀጥታ ዳታቤዝ ሞኒተር' : 'Supabase Live Monitor',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'feedback_reports table',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.white.withValues(alpha: 0.7),
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    IconButton(
                      tooltip: isAm ? 'ዳታቤዝ አድስ' : 'Refresh DB',
                      icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
                      onPressed: _loadDatabaseReports,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // 3 Metrics counters
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            Text('$totalCount', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                            Text(isAm ? 'አጠቃላይ' : 'Total', style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.75))),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                        ),
                        child: Column(
                          children: [
                            Text('$pendingCount', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFFBBF24))),
                            Text(isAm ? 'ያልተፈቱ' : 'Pending', style: const TextStyle(fontSize: 10, color: Color(0xFFFDE68A))),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                        ),
                        child: Column(
                          children: [
                            Text('$resolvedCount', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF34D399))),
                            Text(isAm ? 'የተፈቱ' : 'Resolved', style: const TextStyle(fontSize: 10, color: Color(0xFFA7F3D0))),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Filter Chips Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildDbFilterChip('all', isAm ? 'ሁሉም ($totalCount)' : 'All ($totalCount)'),
                const SizedBox(width: 6),
                _buildDbFilterChip('pending', isAm ? 'ያልተፈቱ ($pendingCount)' : 'Pending ($pendingCount)'),
                const SizedBox(width: 6),
                _buildDbFilterChip('resolved', isAm ? 'የተፈቱ ($resolvedCount)' : 'Resolved ($resolvedCount)'),
                const SizedBox(width: 6),
                _buildDbFilterChip('report', isAm ? 'ሪፖርቶች ብቻ' : 'Reports Only'),
                const SizedBox(width: 6),
                _buildDbFilterChip('feedback', isAm ? 'አስተያየቶች ብቻ' : 'Feedback Only'),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Tickets List from Database
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              alignment: Alignment.center,
              child: Column(
                children: [
                  Icon(Icons.done_all_rounded, size: 44, color: subColor),
                  const SizedBox(height: 8),
                  Text(
                    isAm ? 'በዚህ ዘርፍ ምንም ሪፖርት የለም' : 'No records match this filter',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: subColor),
                  ),
                ],
              ),
            )
          else
            ...filtered.map((item) {
              final isReport = item.type == 'report';
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: item.status == 'resolved'
                        ? const Color(0xFF10B981).withValues(alpha: 0.4)
                        : borderColor,
                    width: item.status == 'resolved' ? 1.2 : 1.0,
                  ),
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
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: isReport ? const Color(0xFFFEE2E2) : const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item.id,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: isReport ? const Color(0xFFDC2626) : const Color(0xFF2563EB),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: item.urgency == 'critical' || item.urgency == 'high'
                                    ? const Color(0xFFFEF2F2)
                                    : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF334155)),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item.urgency.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: item.urgency == 'critical' || item.urgency == 'high'
                                      ? const Color(0xFFDC2626)
                                      : subColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        _buildStatusChip(item.status, isAm),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.description,
                      style: TextStyle(fontSize: 12, color: subColor, height: 1.3),
                    ),
                    const SizedBox(height: 8),
                    // Author info & Subject
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.person_outline_rounded, size: 14, color: Color(0xFF2563EB)),
                              const SizedBox(width: 4),
                              Text(
                                '${item.authorName}${item.authorPhone.isNotEmpty ? ' (${item.authorPhone})' : ''}',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textColor),
                              ),
                            ],
                          ),
                          Text(
                            '${item.subject} • ${item.grade}',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: subColor),
                          ),
                        ],
                      ),
                    ),
                    if (item.adminNotes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF059669)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${isAm ? 'ምላሽ' : 'Admin Reply'}: ${item.adminNotes}',
                                style: const TextStyle(fontSize: 11, color: Color(0xFF065F46), fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    // Admin Update Action Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF2563EB),
                          side: const BorderSide(color: Color(0xFF93C5FD), width: 1.0),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.edit_note_rounded, size: 16),
                        label: Text(
                          isAm ? 'ሁኔታ ቀይር / መልስ ስጥ (Update & Reply)' : 'Update Status & Reply',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                        ),
                        onPressed: () => _showAdminUpdateStatusDialog(item, isAm, cardBg, textColor, subColor, borderColor),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildDbFilterChip(String key, String label) {
    final bool isSel = _dbFilter == key;
    return ChoiceChip(
      label: Text(label),
      selected: isSel,
      onSelected: (_) => setState(() => _dbFilter = key),
      selectedColor: const Color(0xFF2563EB),
      labelStyle: TextStyle(
        fontSize: 11,
        fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
        color: isSel ? Colors.white : null,
      ),
    );
  }

  void _showAdminUpdateStatusDialog(
    FeedbackReportItem item,
    bool isAm,
    Color cardBg,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    String selectedStatus = item.status;
    final noteController = TextEditingController(text: item.adminNotes);
    bool isUpdating = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              backgroundColor: cardBg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              title: Row(
                children: [
                  const Icon(Icons.admin_panel_settings_rounded, color: Color(0xFF2563EB), size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAm ? 'ሪፖርት አስተዳድር (${item.id})' : 'Manage Ticket (${item.id})',
                      style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textColor),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isAm ? 'የቲኬት ሁኔታ ይምረጡ:' : 'Select New Status:',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: subColor),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        {'key': 'under_review', 'label': isAm ? 'በግምገማ ላይ 🟡' : 'Under Review 🟡'},
                        {'key': 'investigating', 'label': isAm ? 'በመመርመር ላይ 🔍' : 'Investigating 🔍'},
                        {'key': 'resolved', 'label': isAm ? 'ተፈቷል ✅' : 'Resolved ✅'},
                        {'key': 'closed', 'label': isAm ? 'ተዘግቷል 📁' : 'Closed 📁'},
                      ].map((s) {
                        final isSel = selectedStatus == s['key'];
                        return ChoiceChip(
                          label: Text(s['label']!),
                          selected: isSel,
                          onSelected: (_) => setModalState(() => selectedStatus = s['key']!),
                          selectedColor: const Color(0xFF2563EB),
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                            color: isSel ? Colors.white : null,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isAm ? 'መልስ ወይም ማብራሪያ ለተማሪው ጻፍ:' : 'Official Admin Response Note:',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: subColor),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: noteController,
                      maxLines: 3,
                      style: TextStyle(fontSize: 12.5, color: textColor),
                      decoration: InputDecoration(
                        hintText: isAm
                            ? 'ለምሳሌ፡ እናመሰግናለን! በ Unit 2 ጥያቄ 5 ላይ የነበረው ስህተት በዳታቤዝ ላይ ተስተካክሏል።'
                            : 'e.g. Thank you! The answer key has been verified and updated.',
                        hintStyle: TextStyle(fontSize: 11.5, color: subColor),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.all(10),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(isAm ? 'ሰርዝ' : 'Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: isUpdating
                      ? null
                      : () async {
                          setModalState(() => isUpdating = true);
                          final ok = await FeedbackService.updateReportStatusInDatabase(
                            ticketId: item.id,
                            newStatus: selectedStatus,
                            adminNotes: noteController.text.trim(),
                          );
                          if (!ctx.mounted) return;
                          if (ok) {
                            Navigator.of(ctx).pop();
                          } else {
                            setModalState(() => isUpdating = false);
                            return;
                          }
                          if (!mounted) return;
                          _loadDatabaseReports();
                          _loadHistory();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isAm ? 'ቲኬት በዳታቤዝ ላይ በተሳካ ሁኔታ ተዘምኗል! ✅' : 'Ticket updated in database! ✅'),
                              backgroundColor: const Color(0xFF10B981),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                  child: isUpdating
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Text(isAm ? 'በዳታቤዝ አዘምን' : 'Save to Database', style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
