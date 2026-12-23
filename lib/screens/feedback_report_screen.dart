import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/feedback_service.dart';

class FeedbackReportScreen extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int initialTabIndex; // 0: Report, 1: Feedback, 2: History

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
  String _issueType = 'የጥያቄ ወይም መልስ ስህተት (Wrong Quiz Question/Key)';
  String _reportSubject = 'Mathematics';
  int _reportGrade = 12;
  final int _reportUnit = 1;
  String _urgency = 'normal';
  final TextEditingController _reportTitleController = TextEditingController();
  final TextEditingController _reportDescController = TextEditingController();

  bool _isSubmitting = false;
  List<FeedbackReportItem> _historyItems = [];
  bool _isLoadingHistory = true;

  // Feedback Categories
  final List<String> _feedbackCategories = [
    'Content Quality',
    'Short Notes',
    'Video Lessons',
    'Quizzes & Exams',
    'App Speed & Offline',
    'Feature Suggestion',
  ];

  // User-facing Issue Types
  final List<String> _issueTypes = [
    'የጥያቄ ወይም መልስ ስህተት (Wrong Quiz Question/Key)',
    'የማጠቃለያ ኖት የፊደል ስህተት (Typo in Short Notes)',
    'የቪዲዮ ትምህርት ችግር (Video Lesson Problem)',
    'የጥያቄ ማብራሪያ ጥቆማ (Question Explanation Suggestion)',
    'አጠቃላይ የመተግበሪያ ችግር (General App Feedback)',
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
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _loadUserDefaultInfo();
    _loadHistory();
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
    final name =
        prefs.getString('user_fullName') ?? prefs.getString('user_name') ?? '';
    final phone = prefs.getString('user_phoneNumber') ??
        prefs.getString('phone_number') ??
        prefs.getString('registered_phone') ??
        prefs.getString('user_phone') ??
        '';
    final Object? rawGrade = prefs.get('user_grade');
    final int parsedGrade = rawGrade is int
        ? rawGrade
        : int.tryParse(rawGrade?.toString() ?? '12') ?? 12;
    if (mounted) {
      setState(() {
        if (name.isNotEmpty) {
          _nameController.text = name;
        }
        if (phone.isNotEmpty) {
          _contactController.text = phone;
        }
        _reportGrade = parsedGrade.clamp(9, 12);
      });
    }
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoadingHistory = true);
    final allItems = await FeedbackService.getSubmittedItems();
    final filtered =
        allItems.where((item) => item.type != 'payment_verification').toList();
    if (mounted) {
      setState(() {
        _historyItems = filtered;
        _isLoadingHistory = false;
      });
    }
  }

  Future<void> _submitFeedback() async {
    final text = _feedbackController.text.trim();
    if (text.isEmpty) {
      _showToast(widget.languageCode == 'am'
          ? 'እባክዎ አስተያየትዎን ያስገቡ'
          : 'Please enter your feedback');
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
      authorName: _nameController.text.trim().isNotEmpty
          ? _nameController.text.trim()
          : 'Student',
      authorPhone: _contactController.text.trim(),
      urgency: 'normal',
      status: 'received',
      createdAt: DateTime.now(),
    );

    final result = await FeedbackService.submitItemWithStatus(item);
    if (!mounted) {
      return;
    }
    setState(() => _isSubmitting = false);

    if (result.savedLocally) {
      _feedbackController.clear();
      final bool isAm = widget.languageCode == 'am';
      _showSuccessDialog(
        title: isAm ? 'እናመሰግናለን! 🙏' : 'Thank You! 🙏',
        message: result.syncedToCloud
            ? (isAm
                ? 'አስተያየትዎ በተሳካ ሁኔታ ወደ ዋናው ዳታቤዝ ደርሷል (ቲኬት ${item.id})። መተግበሪያውን ለማሻሻል እንጠቀምበታለን።'
                : 'Your feedback has been saved to our database (${item.id}). Thank you for helping us improve!')
            : (isAm
                ? 'አስተያየትዎ በስልክዎ ላይ ተቀምጧል (ቲኬት ${item.id})፤ ኢንተርኔት ሲኖር ወዲያውኑ ወደ አስተዳዳሪው ዳታቤዝ ይላካል።'
                : 'Your feedback is saved offline (${item.id}) and will sync automatically when you are back online.'),
      );
      _loadHistory();
    }
  }

  Future<void> _submitReport() async {
    final title = _reportTitleController.text.trim();
    final desc = _reportDescController.text.trim();
    if (title.isEmpty || desc.isEmpty) {
      _showToast(widget.languageCode == 'am'
          ? 'እባክዎ የችግሩን ርዕስና ዝርዝር ያስገቡ'
          : 'Please provide issue title and details');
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
      authorName: _nameController.text.trim().isNotEmpty
          ? _nameController.text.trim()
          : 'Student',
      authorPhone: _contactController.text.trim(),
      urgency: _urgency,
      status: 'under_review',
      createdAt: DateTime.now(),
    );

    final result = await FeedbackService.submitItemWithStatus(item);
    if (!mounted) {
      return;
    }
    setState(() => _isSubmitting = false);

    if (result.savedLocally) {
      _reportTitleController.clear();
      _reportDescController.clear();
      final bool isAm = widget.languageCode == 'am';
      _showSuccessDialog(
        title: isAm ? 'ሪፖርትዎ ተመዝግቧል! 🚨' : 'Report Logged! 🚨',
        message: result.syncedToCloud
            ? (isAm
                ? 'ያጋጠመዎት ችግር በቲኬት ቁጥር ${item.id} በቀጥታ ወደ ዋናው ዳታቤዝ (feedback_reports) ተልኳል። የቴክኒክ ቡድናችን በፍጥነት ይመረምረዋል!'
                : 'Your issue (${item.id}) has been sent to our live support database. Our team will review and resolve it promptly!')
            : (isAm
                ? 'ሪፖርትዎ በቲኬት ቁጥር ${item.id} በጊዜያዊነት ተቀምጧል፤ ኢንተርኔት ሲገናኝ ወዲያውኑ ወደ ዋናው ዳታቤዝ ይላካል።'
                : 'Report queued offline (${item.id}). It will upload automatically once internet is available.'),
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

  void _showSuccessDialog({
    required String title,
    required String message,
    String? ticketId,
  }) {
    final bool isAm = widget.languageCode == 'am';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: Color(0xFF10B981),
              size: 28,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                ),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF93C5FD)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.confirmation_number_rounded,
                      size: 16,
                      color: Color(0xFF2563EB),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Ticket: $ticketId',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E40AF),
                        fontSize: 12,
                      ),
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
                _tabController.animateTo(2);
              },
              icon: const Icon(
                Icons.track_changes_rounded,
                size: 16,
                color: Color(0xFF0284C7),
              ),
              label: Text(
                isAm ? 'ሁኔታውን ተከታተል' : 'Track Ticket',
                style: const TextStyle(
                  color: Color(0xFF0284C7),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _tabController.animateTo(2);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              isAm ? 'እሺ' : 'OK',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

    final Color bgColor =
        isLight ? const Color(0xFFF6F8FB) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE5EAF1) : const Color(0xFF334155);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor:
            widget.isDarkMode ? const Color(0xFF1E293B) : const Color(0xFF0D2353),
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(24))),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isAm ? 'አስተያየትና ሪፖርት' : 'Feedback & Report',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Simple pill switcher (replaces the crowded tab bar)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: TabBar(
                  controller: _tabController,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  labelColor: Colors.white,
                  unselectedLabelColor: subColor,
                  labelStyle: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5, fontWeight: FontWeight.w800),
                  unselectedLabelStyle: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5, fontWeight: FontWeight.w700),
                  tabs: [
                    Tab(height: 38, text: isAm ? 'ሪፖርት' : 'Report'),
                    Tab(height: 38, text: isAm ? 'አስተያየት' : 'Feedback'),
                    Tab(height: 38, text: isAm ? 'ታሪክ' : 'History'),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildReportTab(
                      isAm, isLight, textColor, subColor, cardBg, borderColor),
                  _buildFeedbackTab(
                      isAm, isLight, textColor, subColor, cardBg, borderColor),
                  _buildHistoryTab(
                      isAm, isLight, textColor, subColor, cardBg, borderColor),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- small shared UI helpers -------------------------------------------
  Widget _sectionLabel(String text, Color color) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(
          text,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5, fontWeight: FontWeight.w800, color: color),
        ),
      );

  Widget _inputBox({
    required Widget child,
    required Color cardBg,
    required Color borderColor,
  }) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: child,
      );

  Widget _primaryButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback? onTap,
  }) =>
      SizedBox(
        height: 52,
        child: ElevatedButton.icon(
          onPressed: onTap,
          icon: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : Icon(icon, size: 19),
          label: Text(label,
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      );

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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              Text(
                isAm ? 'መተግበሪያውን እንዴት ያዩታል?' : 'How is your experience?',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 15, fontWeight: FontWeight.w900, color: textColor),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final s = i + 1;
                  return GestureDetector(
                    onTap: () => setState(() => _rating = s),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: AnimatedScale(
                        scale: s <= _rating ? 1.0 : 0.88,
                        duration: const Duration(milliseconds: 150),
                        child: Icon(
                          s <= _rating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 40,
                          color: s <= _rating
                              ? const Color(0xFFF59E0B)
                              : subColor.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 4),
              Text(
                _getRatingText(_rating, isAm),
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFF59E0B)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _sectionLabel(isAm ? 'ስለ ምን?' : 'About', textColor),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _feedbackCategories.map((cat) {
            final isSel = _feedbackCategory == cat;
            return ChoiceChip(
              label: Text(cat),
              selected: isSel,
              showCheckmark: false,
              onSelected: (_) => setState(() => _feedbackCategory = cat),
              selectedColor: const Color(0xFF2563EB),
              side: BorderSide(
                  color: isSel ? const Color(0xFF2563EB) : borderColor),
              labelStyle: TextStyle(
                color: isSel ? Colors.white : textColor,
                fontSize: 12,
                fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
              ),
              backgroundColor: cardBg,
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        _inputBox(
          cardBg: cardBg,
          borderColor: borderColor,
          child: TextField(
            controller: _feedbackController,
            maxLines: 5,
            style: TextStyle(color: textColor, fontSize: 13.5),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: isAm
                  ? 'ሀሳብዎን እዚህ ያካፍሉን...'
                  : 'Tell us what you like or what to improve...',
              hintStyle: TextStyle(color: subColor, fontSize: 13),
            ),
          ),
        ),
        const SizedBox(height: 18),
        _primaryButton(
          label: isAm ? 'አስተያየት ላክ' : 'Send feedback',
          icon: Icons.send_rounded,
          color: const Color(0xFF2563EB),
          onTap: _isSubmitting ? null : _submitFeedback,
        ),
      ],
    );
  }

  Widget _issueTile({
    required String value,
    required String label,
    required IconData icon,
    required Color textColor,
    required Color subColor,
    required Color cardBg,
    required Color borderColor,
  }) {
    final sel = _issueType == value;
    const Color red = Color(0xFFEF4444);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _issueType = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: sel ? red.withValues(alpha: 0.08) : cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: sel ? red : borderColor, width: sel ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: sel ? red : subColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
              if (sel)
                const Icon(Icons.check_circle_rounded, size: 18, color: red),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReportTab(
    bool isAm,
    bool isLight,
    Color textColor,
    Color subColor,
    Color cardBg,
    Color borderColor,
  ) {
    // Short, friendly labels (stored value stays the full original string).
    final List<(String, IconData)> tiles = [
      (isAm ? 'የጥያቄ ወይም መልስ ስህተት' : 'Wrong question or answer',
          Icons.quiz_outlined),
      (isAm ? 'በኖት ላይ የፊደል ስህተት' : 'Typo in short notes',
          Icons.spellcheck_rounded),
      (isAm ? 'የቪዲዮ ችግር' : 'Video problem',
          Icons.ondemand_video_rounded),
      (isAm ? 'የማብራሪያ ጥቆማ' : 'Explanation suggestion',
          Icons.lightbulb_outline_rounded),
      (isAm ? 'ሌላ የመተግበሪያ ችግር' : 'Other app problem',
          Icons.bug_report_outlined),
    ];

    DropdownButtonHideUnderline dd<T>(T value, List<T> items,
            String Function(T) label, ValueChanged<T?> onChanged) =>
        DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            dropdownColor: cardBg,
            icon: Icon(Icons.expand_more_rounded, color: subColor),
            style: TextStyle(
                color: textColor, fontSize: 13, fontWeight: FontWeight.w700),
            onChanged: onChanged,
            items: items
                .map((e) => DropdownMenuItem<T>(
                    value: e,
                    child: Text(label(e), overflow: TextOverflow.ellipsis)))
                .toList(),
          ),
        );

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
      children: [
        _sectionLabel(isAm ? 'ችግሩ ምንድነው?' : 'What went wrong?', textColor),
        for (int i = 0; i < _issueTypes.length; i++)
          _issueTile(
            value: _issueTypes[i],
            label: tiles[i].$1,
            icon: tiles[i].$2,
            textColor: textColor,
            subColor: subColor,
            cardBg: cardBg,
            borderColor: borderColor,
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: _inputBox(
                cardBg: cardBg,
                borderColor: borderColor,
                child: dd<String>(_reportSubject, _subjects, (s) => s, (v) {
                  if (v != null) setState(() => _reportSubject = v);
                }),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: _inputBox(
                cardBg: cardBg,
                borderColor: borderColor,
                child: dd<int>(_reportGrade, [9, 10, 11, 12], (g) => 'Grade $g',
                    (v) {
                  if (v != null) setState(() => _reportGrade = v);
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _inputBox(
          cardBg: cardBg,
          borderColor: borderColor,
          child: TextField(
            controller: _reportTitleController,
            style: TextStyle(
                color: textColor, fontSize: 13.5, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: isAm ? 'አጭር ርዕስ' : 'Short title',
              hintStyle: TextStyle(color: subColor, fontSize: 13),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _inputBox(
          cardBg: cardBg,
          borderColor: borderColor,
          child: TextField(
            controller: _reportDescController,
            maxLines: 4,
            style: TextStyle(color: textColor, fontSize: 13.5),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: isAm
                  ? 'ዝርዝር ያስረዱ (የጥያቄ ቁጥር፣ ትክክለኛው መልስ...)'
                  : 'Describe it (question number, correct answer...)',
              hintStyle: TextStyle(color: subColor, fontSize: 13),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(isAm ? 'አጣዳፊነት' : 'Urgency',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: subColor)),
            const SizedBox(width: 10),
            _buildUrgencyChip(
                'normal', isAm ? 'መደበኛ' : 'Normal', const Color(0xFF2563EB)),
            const SizedBox(width: 6),
            _buildUrgencyChip(
                'high', isAm ? 'አስቸኳይ' : 'Urgent', const Color(0xFFEF4444)),
          ],
        ),
        const SizedBox(height: 20),
        _primaryButton(
          label: isAm ? 'ሪፖርት ላክ' : 'Send report',
          icon: Icons.send_rounded,
          color: const Color(0xFFEF4444),
          onTap: _isSubmitting ? null : _submitReport,
        ),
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
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isReport
                          ? const Color(0xFFFEE2E2)
                          : const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item.id,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: isReport
                            ? const Color(0xFFDC2626)
                            : const Color(0xFF2563EB),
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
                      const Icon(
                        Icons.verified_rounded,
                        size: 16,
                        color: Color(0xFF059669),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAm
                                  ? 'ምላሽ ከአስተዳዳሪው (Admin Response):'
                                  : 'Official Admin Response:',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF047857),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.adminNotes,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF065F46),
                                height: 1.3,
                              ),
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
                  Expanded(
                    child: Text(
                      '${item.subject} • ${item.grade}',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: subColor,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!item.syncedToCloud) ...[
                    Text(
                      isAm ? 'በመላክ ላይ • ' : 'Queued • ',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFD97706),
                      ),
                    ),
                  ],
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
        style:
            TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: text),
      ),
    );
  }

  String _getRatingText(int rating, bool isAm) {
    switch (rating) {
      case 5:
        return isAm
            ? 'እጅግ በጣም ጥሩ! 🌟🌟🌟🌟🌟'
            : 'Excellent! Outstanding Experience 🌟';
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
}