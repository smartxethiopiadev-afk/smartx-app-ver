import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/feedback_service.dart';

/// Local "flag for review" storage (personal bookmark, works offline).
class QuestionFlagService {
  static const String _key = 'ecc_flagged_questions_v1';

  static Future<Set<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return <String>{};
      return (jsonDecode(raw) as List).map((e) => e.toString()).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  /// Returns the NEW flagged state.
  static Future<bool> toggle(String questionKey) async {
    final set = await load();
    final bool nowFlagged;
    if (set.contains(questionKey)) {
      set.remove(questionKey);
      nowFlagged = false;
    } else {
      set.add(questionKey);
      nowFlagged = true;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(set.toList()));
    return nowFlagged;
  }
}

/// Slim "Flag + Report" strip placed at the END of every question
/// (after the options / explanation) so it never covers the question itself.
///
/// * Practice / unit quizzes: the flag is a personal bookmark stored on the device.
/// * Entrance exam: pass [isFlagged] + [onToggleFlag] to drive the exam's own
///   flagged-question navigator instead.
class QuestionFlagReportBar extends StatefulWidget {
  final String questionKey;
  final String questionPreview;
  final int questionNumber;
  final String grade;
  final String subject;
  final int unit;
  final bool isDarkMode;
  final bool isAmharic;

  /// Optional: externally controlled flag state (entrance exam).
  final bool? isFlagged;
  final VoidCallback? onToggleFlag;

  /// Optional extras saved with the report (entrance exam).
  final String? stream;

  const QuestionFlagReportBar({
    super.key,
    required this.questionKey,
    required this.questionPreview,
    required this.questionNumber,
    required this.grade,
    required this.subject,
    required this.unit,
    required this.isDarkMode,
    required this.isAmharic,
    this.isFlagged,
    this.onToggleFlag,
    this.stream,
  });

  @override
  State<QuestionFlagReportBar> createState() => _QuestionFlagReportBarState();
}

class _QuestionFlagReportBarState extends State<QuestionFlagReportBar> {
  bool _flagged = false;

  bool get _external => widget.onToggleFlag != null;
  bool get _isFlagged => _external ? (widget.isFlagged ?? false) : _flagged;

  @override
  void initState() {
    super.initState();
    if (!_external) _loadFlag();
  }

  @override
  void didUpdateWidget(covariant QuestionFlagReportBar old) {
    super.didUpdateWidget(old);
    if (!_external && old.questionKey != widget.questionKey) _loadFlag();
  }

  Future<void> _loadFlag() async {
    final s = await QuestionFlagService.load();
    if (mounted) setState(() => _flagged = s.contains(widget.questionKey));
  }

  Future<void> _toggleFlag() async {
    final bool now;
    if (_external) {
      widget.onToggleFlag!.call();
      now = !(widget.isFlagged ?? false);
    } else {
      now = await QuestionFlagService.toggle(widget.questionKey);
      if (!mounted) return;
      setState(() => _flagged = now);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        content: Text(now
            ? (widget.isAmharic
                ? 'ጥያቄው ለክለሳ ምልክት ተደርጓል'
                : 'Question flagged for review')
            : (widget.isAmharic ? 'ምልክቱ ተወግዷል' : 'Flag removed')),
      ));
  }

  void _openReport() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReportQuestionSheet(
        questionKey: widget.questionKey,
        questionPreview: widget.questionPreview,
        questionNumber: widget.questionNumber,
        grade: widget.grade,
        subject: widget.subject,
        unit: widget.unit,
        stream: widget.stream,
        isDarkMode: widget.isDarkMode,
        isAmharic: widget.isAmharic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = widget.isDarkMode;
    final bool am = widget.isAmharic;
    final Color muted = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final bool flagged = _isFlagged;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(
          height: 1,
          thickness: 1,
          color: (dark ? Colors.white : const Color(0xFF0F172A))
              .withValues(alpha: 0.08),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                am ? 'በጥያቄው ላይ ስህተት አለ?' : 'Spotted a problem?',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12, fontWeight: FontWeight.w600, color: muted),
              ),
            ),
            _chip(
              icon: flagged ? Icons.flag_rounded : Icons.outlined_flag_rounded,
              label: am ? 'ምልክት' : 'Flag',
              color: flagged ? const Color(0xFFF59E0B) : muted,
              active: flagged,
              onTap: _toggleFlag,
            ),
            const SizedBox(width: 6),
            _chip(
              icon: Icons.report_gmailerrorred_rounded,
              label: am ? 'ሪፖርት' : 'Report',
              color: muted,
              active: false,
              onTap: _openReport,
            ),
          ],
        ),
      ],
    );
  }

  Widget _chip({
    required IconData icon,
    required String label,
    required Color color,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11, fontWeight: FontWeight.w700, color: color)),
        ]),
      ),
    );
  }
}

class _ReportQuestionSheet extends StatefulWidget {
  final String questionKey;
  final String questionPreview;
  final int questionNumber;
  final String grade;
  final String subject;
  final int unit;
  final String? stream;
  final bool isDarkMode;
  final bool isAmharic;

  const _ReportQuestionSheet({
    required this.questionKey,
    required this.questionPreview,
    required this.questionNumber,
    required this.grade,
    required this.subject,
    required this.unit,
    this.stream,
    required this.isDarkMode,
    required this.isAmharic,
  });

  @override
  State<_ReportQuestionSheet> createState() => _ReportQuestionSheetState();
}

class _ReportQuestionSheetState extends State<_ReportQuestionSheet> {
  final TextEditingController _note = TextEditingController();
  String _reason = 'wrong_answer';
  bool _sending = false;

  static const _reasons = <String, List<dynamic>>{
    'wrong_answer': ['Wrong answer', 'መልሱ ትክክል አይደለም', Icons.cancel_outlined],
    'typo': ['Typo / unclear', 'ፊደል ስህተት / ግልጽ አይደለም', Icons.spellcheck_rounded],
    'wrong_explanation': [
      'Wrong explanation',
      'ማብራሪያው ስህተት ነው',
      Icons.menu_book_outlined
    ],
    'image_problem': [
      'Image problem',
      'ምስሉ አይታይም / ስህተት ነው',
      Icons.image_not_supported_outlined
    ],
    'duplicate': ['Duplicate', 'የተደገመ ጥያቄ', Icons.copy_all_rounded],
    'other': ['Other', 'ሌላ', Icons.more_horiz_rounded],
  };

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    setState(() => _sending = true);
    String name = 'Student';
    String phone = '';
    try {
      final prefs = await SharedPreferences.getInstance();
      name = prefs.getString('user_fullName') ??
          prefs.getString('user_name') ??
          'Student';
      phone = prefs.getString('user_phoneNumber') ??
          prefs.getString('phone_number') ??
          '';
    } catch (_) {}

    final reasonLabel = _reasons[_reason]![0] as String;
    final preview = widget.questionPreview.length > 240
        ? '${widget.questionPreview.substring(0, 237)}...'
        : widget.questionPreview;

    final item = FeedbackReportItem(
      id: FeedbackService.generateTicketId(),
      type: 'question_report',
      category: reasonLabel,
      grade: widget.grade,
      subject: widget.subject,
      unitNumber: widget.unit,
      title: 'Q${widget.questionNumber}: $reasonLabel',
      description: _note.text.trim().isEmpty
          ? reasonLabel
          : _note.text.trim(),
      authorName: name,
      authorPhone: phone,
      urgency: _reason == 'wrong_answer' ? 'high' : 'normal',
      status: 'under_review',
      createdAt: DateTime.now(),
      questionId: widget.questionKey,
      stream: widget.stream,
      questionNumber: widget.questionNumber,
      questionExcerpt: preview,
      reportReason: reasonLabel,
    );

    final res = await FeedbackService.submitItemWithStatus(item);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor:
          res.savedLocally ? const Color(0xFF10B981) : const Color(0xFFEF4444),
      content: Text(res.syncedToCloud
          ? (widget.isAmharic
              ? 'ሪፖርትዎ ተልኳል፤ እናመሰግናለን!'
              : 'Report sent. Thank you!')
          : res.savedLocally
              ? (widget.isAmharic
                  ? 'ሪፖርቱ ስልክዎ ላይ ተቀምጧል፤ ኢንተርኔት ሲኖር በራሱ ይላካል።'
                  : 'Saved on your phone. It will be sent when you are online.')
              : (widget.isAmharic ? 'መላክ አልተቻለም' : 'Could not send report')),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = widget.isDarkMode;
    final bool am = widget.isAmharic;
    final Color bg = dark ? const Color(0xFF1E293B) : Colors.white;
    final Color text = dark ? Colors.white : const Color(0xFF0F172A);
    final Color sub = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: sub.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  am ? 'ጥያቄውን ሪፖርት አድርግ' : 'Report this question',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 18, fontWeight: FontWeight.w900, color: text),
                ),
                const SizedBox(height: 4),
                Text(
                  am
                      ? 'ችግሩን ይምረጡ፤ ቡድናችን ያስተካክለዋል።'
                      : 'Pick the problem and our team will fix it.',
                  style: TextStyle(fontSize: 12.5, color: sub),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _reasons.entries.map((e) {
                    final sel = _reason == e.key;
                    return ChoiceChip(
                      avatar: Icon(e.value[2] as IconData,
                          size: 16,
                          color: sel ? Colors.white : sub),
                      label: Text(am ? e.value[1] as String : e.value[0] as String),
                      selected: sel,
                      showCheckmark: false,
                      selectedColor: const Color(0xFF2563EB),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: sel ? Colors.white : text,
                      ),
                      onSelected: (_) => setState(() => _reason = e.key),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _note,
                  maxLines: 3,
                  maxLength: 300,
                  style: TextStyle(color: text, fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: am ? 'ተጨማሪ መግለጫ (አማራጭ)' : 'Extra details (optional)',
                    hintStyle: TextStyle(color: sub),
                    filled: true,
                    fillColor: dark
                        ? const Color(0xFF0F172A)
                        : const Color(0xFFF1F5F9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _sending ? null : _submit,
                    icon: _sending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.send_rounded,
                            size: 18, color: Colors.white),
                    label: Text(
                      am ? 'ላክ' : 'Send report',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
