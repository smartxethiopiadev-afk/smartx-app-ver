import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/payment_receipt_service.dart';
import '../services/subscription_service.dart';
import '../widgets/payment_receipt_dialog.dart';
import '../widgets/start_package_card.dart';

/// Receipt Upload & Student Package Upgrade Control Screen.
/// Shows unlocked `students` packages (including Grade 12 Exam Mode), receipt status history,
/// and DB-gated admin verification actions (`students.is_admin = true`).
class PaymentReceiptControlScreen extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int defaultGrade;

  const PaymentReceiptControlScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.defaultGrade = 12,
  });

  static Future<void> open(
    BuildContext context, {
    required bool isDarkMode,
    required String languageCode,
    int defaultGrade = 12,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PaymentReceiptControlScreen(
          isDarkMode: isDarkMode,
          languageCode: languageCode,
          defaultGrade: defaultGrade,
        ),
      ),
    );
  }

  @override
  State<PaymentReceiptControlScreen> createState() =>
      _PaymentReceiptControlScreenState();
}

class _PaymentReceiptControlScreenState
    extends State<PaymentReceiptControlScreen> {
  bool _isLoading = true;
  bool _isSyncing = false;
  bool _isAdmin = false;
  String _statusFilter = 'all'; // 'all', 'pending', 'approved', 'rejected'
  Set<String> _unlockedPackages = {};
  DateTime? _expiresAt;
  List<PaymentSubmissionModel> _submissions = [];

  @override
  void initState() {
    super.initState();
    _loadControlState();
  }

  Future<void> _loadControlState() async {
    if (mounted) setState(() => _isLoading = true);

    await SubscriptionService.init();
    final isAdmin = await SubscriptionService.isAdmin();
    final packages = await SubscriptionService.getUnlockedPackages();
    final expiresAt = await SubscriptionService.getSubscriptionExpiresAt();

    List<PaymentSubmissionModel> subs = [];
    if (isAdmin) {
      subs = await PaymentReceiptService.fetchAllSubmissionsForAdmin(
        filterStatus: _statusFilter,
      );
      if (subs.isEmpty) {
        subs = await PaymentReceiptService.getStudentSubmissions();
      }
    } else {
      subs = await PaymentReceiptService.getStudentSubmissions();
    }

    if (mounted) {
      setState(() {
        _isAdmin = isAdmin;
        _unlockedPackages = packages;
        _expiresAt = expiresAt;
        _submissions = subs;
        _isLoading = false;
      });
    }
  }

  Future<void> _syncFromDatabase() async {
    setState(() => _isSyncing = true);
    await SubscriptionService.validateAndSyncWithDatabase();
    await _loadControlState();
    if (mounted) {
      setState(() => _isSyncing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.languageCode == 'am'
                ? 'የጥቅል እና የደረሰኝ ሁኔታ ከዳታቤዝ ጋር ታድሷል!'
                : 'Synced student packages & receipts from database!',
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openReceiptUpload({String? defaultPackage, int? grade}) async {
    await PaymentReceiptDialog.show(
      context,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      defaultGrade: grade ?? widget.defaultGrade,
      defaultPackage: defaultPackage,
    );
    await _syncFromDatabase();
  }

  Future<void> _adminUpdateStatus(
    PaymentSubmissionModel sub,
    String newStatus,
  ) async {
    final bool isAm = widget.languageCode == 'am';
    String? note;

    if (newStatus == 'rejected') {
      final ctrl = TextEditingController(
        text: isAm
            ? 'የትራንዛክሽን ቁጥሩ ወይም ደረሰኙ ትክክል አይደለም። እባክዎ እንደገና ይላኩ።'
            : 'Invalid transaction reference or screenshot. Please re-upload.',
      );
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(isAm ? 'ውድቅ ማድረጊያ ምክንያት' : 'Rejection Reason'),
          content: TextField(
            controller: ctrl,
            maxLines: 3,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isAm ? 'ሰርዝ' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(isAm ? 'ውድቅ አድርግ' : 'Reject'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      note = ctrl.text.trim();
    } else {
      note = isAm
          ? 'ክፍያዎ ተረጋግጦ የ${sub.grade}ኛ ክፍል ጥቅልዎ በተሳካ ሁኔታ ተከፍቷል!'
          : 'Payment approved and package activated!';
    }

    final ok = await PaymentReceiptService.updateSubmissionStatus(
      submissionId: sub.id,
      newStatus: newStatus,
      adminNotes: note,
      grade: sub.grade,
      packageType: sub.packageType,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (newStatus == 'approved'
                  ? (isAm ? 'ደረሰኙ ጸድቋል፤ ተማሪው ወዲያውኑ አክቲቭ ሆኗል!' : 'Approved & student upgraded!')
                  : (isAm ? 'ደረሰኙ ውድቅ ተደርጓል።' : 'Submission rejected.'))
              : (isAm ? 'ማዘመን አልተሳካም' : 'Update failed'),
        ),
        backgroundColor: ok ? const Color(0xFF10B981) : const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await _loadControlState();
  }

  void _showScreenshotPreview(PaymentSubmissionModel sub) {
    final url = sub.receiptImageUrl ?? '';
    showDialog(
      context: context,
      builder: (ctx) {
        Widget imgWidget;
        if (url.startsWith('data:image')) {
          try {
            final commaIdx = url.indexOf(',');
            final Uint8List bytes = base64Decode(url.substring(commaIdx + 1));
            imgWidget = Image.memory(bytes, fit: BoxFit.contain);
          } catch (_) {
            imgWidget = const Icon(Icons.broken_image_rounded, size: 64);
          }
        } else if (url.startsWith('http')) {
          imgWidget = Image.network(
            url,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_rounded, size: 64),
          );
        } else {
          imgWidget = const Icon(Icons.image_not_supported_rounded, size: 64);
        }

        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${sub.studentName} • ${sub.amountPaid.toStringAsFixed(0)} ',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: imgWidget,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatPackageLabel(String pkgId, bool isAm) {
    switch (pkgId) {
      case 'pkg_all_grades':
      case 'all_grades':
        return isAm ? 'VIP የሁሉም ክፍሎች (9–12)' : 'VIP All Grades (9–12)';
      case 'pkg_exam_12':
      case 'exam_mode_12':
        return isAm ? 'የ12ኛ ክፍል ኢንትራንስ (Exam Mode)' : 'Grade 12 Exam Mode';
      case 'pkg_exam_12_social':
      case 'exam_mode_12_social':
        return isAm ? 'የ12ኛ ክፍል Social ኢንትራንስ (Exam Mode)' : 'Grade 12 Social Exam Mode';
      case 'pkg_exam_12_natural':
      case 'exam_mode_12_natural':
        return isAm ? 'የ12ኛ ክፍል Natural ኢንትራንስ (Exam Mode)' : 'Grade 12 Natural Exam Mode';
      case 'pkg_grade_12':
        return isAm ? 'ሙሉ 12ኛ ክፍል (Full Grade 12)' : 'Full Grade 12 Pack';
      case 'pkg_grade_11':
        return isAm ? 'ሙሉ 11ኛ ክፍል' : 'Full Grade 11 Pack';
      case 'pkg_grade_10':
        return isAm ? 'ሙሉ 10ኛ ክፍል' : 'Full Grade 10 Pack';
      case 'pkg_grade_9':
        return isAm ? 'ሙሉ 9ኛ ክፍል' : 'Full Grade 9 Pack';
      default:
        return pkgId;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isDark = widget.isDarkMode;
    final Color bg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    final bool hasExam12 = SubscriptionService.hasAnyExamMode12AccessSync();
    final List<PaymentSubmissionModel> visibleList = _submissions.where((s) {
      if (_statusFilter == 'all') return true;
      return s.status.toLowerCase() == _statusFilter;
    }).toList();

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isAm ? 'የደረሰኝ እና ጥቅል መቆጣጠሪያ' : 'Receipt & Upgrade Control',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: textColor,
          ),
        ),
        actions: [
          IconButton(
            tooltip: isAm ? 'ከዳታቤዝ አድስ' : 'Sync DB',
            icon: _isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(Icons.sync_rounded, color: textColor),
            onPressed: _isSyncing ? null : _syncFromDatabase,
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _syncFromDatabase,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    StartPackageCard(
                      languageCode: widget.languageCode,
                      isDarkMode: widget.isDarkMode,
                      onStarted: _loadControlState,
                    ),
                    // 1. Active `students` Package & Exam Mode 12 Status Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: hasExam12
                              ? const [Color(0xFF065F46), Color(0xFF10B981)]
                              : const [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: (hasExam12 ? const Color(0xFF10B981) : const Color(0xFF2563EB))
                                .withValues(alpha: 0.3),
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
                              Icon(
                                hasExam12 ? Icons.verified_rounded : Icons.lock_clock_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  hasExam12
                                      ? (isAm ? 'የ12ኛ ክፍል ኢንትራንስ ፈተና (Exam Mode) ክፍት ነው' : 'Grade 12 Exam Mode Active')
                                      : (isAm ? 'የነፃ 10 ጥያቄዎች ሙከራ ላይ ነዎት' : 'Free 10-Question Trial Active'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _unlockedPackages.isEmpty
                                ? (isAm
                                    ? 'የተከፈተ ጥቅል የለም — የክፍያ ደረሰኝ ሲጸድቅ `students.unlocked_packages` ላይ በራስ-ሰር ይጨመራል።'
                                    : 'No unlocked packages yet — approving a receipt upgrades `students.unlocked_packages` automatically.')
                                : _unlockedPackages.map((p) => '✓ ${_formatPackageLabel(p, isAm)}').join('\n'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.white,
                              height: 1.45,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_expiresAt != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              '${isAm ? 'የሚያበቃበት ቀን' : 'Expires'}: ${_expiresAt!.toLocal().toString().split(' ').first}',
                              style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w700),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => _openReceiptUpload(
                                    defaultPackage: 'pkg_exam_12',
                                    grade: 12,
                                  ),
                                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                                  label: Text(
                                    isAm ? 'የ12ኛ ፈተና ደረሰኝ ላክ' : 'Upload Exam 12 Receipt',
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF0F172A),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                onPressed: _isSyncing ? null : _syncFromDatabase,
                                icon: const Icon(Icons.sync_rounded, size: 17),
                                label: Text(
                                  isAm ? 'አድስ' : 'Sync',
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 2. Filter Bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _isAdmin
                              ? (isAm ? 'የሁሉም ተማሪዎች ደረሰኝ (Admin Control)' : 'All Payment Submissions (Admin)')
                              : (isAm ? 'የተላኩ ደረሰኞች ታሪክ' : 'Submitted Receipts'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _openReceiptUpload(),
                          icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                          label: Text(
                            isAm ? 'አዲስ ደረሰኝ' : 'New Receipt',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final entry in const [
                            ('all', 'All', 'ሁሉም'),
                            ('pending', 'Pending', 'በመጠባበቅ'),
                            ('approved', 'Approved', 'የጸደቁ'),
                            ('rejected', 'Rejected', 'ውድቅ'),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                selected: _statusFilter == entry.$1,
                                label: Text(isAm ? entry.$3 : entry.$2),
                                onSelected: (_) {
                                  setState(() => _statusFilter = entry.$1);
                                  if (_isAdmin) _loadControlState();
                                },
                              ),
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // 3. Receipts List
                    if (visibleList.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.receipt_long_outlined, size: 44, color: subColor),
                            const SizedBox(height: 8),
                            Text(
                              isAm ? 'በዚህ ሁኔታ ውስጥ የተመዘገበ ደረሰኝ የለም' : 'No receipts found for this filter',
                              style: TextStyle(fontWeight: FontWeight.w700, color: textColor),
                            ),
                          ],
                        ),
                      )
                    else
                      ...visibleList.map((sub) {
                        final isApproved = sub.status == 'approved';
                        final isRejected = sub.status == 'rejected';
                        final statusColor = isApproved
                            ? const Color(0xFF10B981)
                            : (isRejected ? const Color(0xFFEF4444) : const Color(0xFFF59E0B));

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: statusColor.withValues(alpha: 0.45), width: 1.3),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${sub.studentName} (${sub.userPhone})',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      sub.status.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                        color: statusColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${sub.packageType} • Grade ${sub.grade} • ${sub.amountPaid.toStringAsFixed(0)} ETB (${sub.paymentMethod.toUpperCase()})',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'TxRef: ${sub.transactionRef} • ${sub.submittedAt.toString().split('.').first}',
                                style: TextStyle(fontSize: 11, color: subColor),
                              ),
                              if (sub.adminNotes != null && sub.adminNotes!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  sub.adminNotes!,
                                  style: TextStyle(fontSize: 11.5, color: textColor, fontWeight: FontWeight.w500),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  if (sub.receiptImageUrl != null && sub.receiptImageUrl!.isNotEmpty)
                                    OutlinedButton.icon(
                                      onPressed: () => _showScreenshotPreview(sub),
                                      icon: const Icon(Icons.image_rounded, size: 16),
                                      label: Text(
                                        isAm ? 'ስክሪንሾት እይ' : 'View Receipt',
                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                    ),
                                  const Spacer(),
                                  if (_isAdmin && !isApproved)
                                    ElevatedButton.icon(
                                      onPressed: () => _adminUpdateStatus(sub, 'approved'),
                                      icon: const Icon(Icons.check_rounded, size: 16),
                                      label: Text(
                                        isAm ? 'አጽድቅና ክፈት' : 'Approve & Upgrade',
                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF10B981),
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                    ),
                                  if (_isAdmin && !isRejected) ...[
                                    const SizedBox(width: 6),
                                    OutlinedButton(
                                      onPressed: () => _adminUpdateStatus(sub, 'rejected'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFFEF4444),
                                        side: const BorderSide(color: Color(0xFFEF4444)),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      child: Text(
                                        isAm ? 'ውድቅ' : 'Reject',
                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
      ),
    );
  }
}
