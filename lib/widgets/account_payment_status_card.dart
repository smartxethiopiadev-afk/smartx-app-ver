import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/credential_auth_service.dart';
import '../services/payment_receipt_service.dart';
import '../screens/payment_receipt_control_screen.dart';
import 'account_upgrade_dialog.dart';
import 'payment_receipt_dialog.dart';

/// Compact Payment Receipt & Status Card for Account Screen
class AccountPaymentStatusCard extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final bool isRegistered;
  final String? studentPhone;
  final String? studentName;
  final int defaultGrade;
  final VoidCallback? onStatusChanged;

  const AccountPaymentStatusCard({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.isRegistered = false,
    this.studentPhone,
    this.studentName,
    this.defaultGrade = 9,
    this.onStatusChanged,
  });

  @override
  State<AccountPaymentStatusCard> createState() =>
      _AccountPaymentStatusCardState();
}

class _AccountPaymentStatusCardState extends State<AccountPaymentStatusCard> {
  static const String _supportTelegramUrl =
      'https://t.me/Ethioconcept_centerteam';

  List<PaymentSubmissionModel> _submissions = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchSubmissions();
  }

  @override
  void didUpdateWidget(covariant AccountPaymentStatusCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isRegistered != widget.isRegistered ||
        oldWidget.studentPhone != widget.studentPhone ||
        oldWidget.defaultGrade != widget.defaultGrade) {
      _fetchSubmissions();
    }
  }

  Future<void> _fetchSubmissions() async {
    final bool isAuth = await CredentialAuthService.isAuthenticated();
    if (!widget.isRegistered || !isAuth) {
      if (mounted) {
        setState(() {
          _submissions = [];
          _isLoading = false;
        });
      }
      return;
    }

    setState(() => _isLoading = true);
    try {
      final list = await PaymentReceiptService.getStudentSubmissions(
        filterPhone: widget.studentPhone,
      );
      if (mounted) {
        setState(() {
          _submissions = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openTelegramSupport() async {
    final uri = Uri.parse(_supportTelegramUrl);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _handleAddReceiptTap({int initialTabIndex = 0}) async {
    final bool isAm = widget.languageCode == 'am';
    final bool isAuth = await CredentialAuthService.isAuthenticated();

    if (!isAuth || !widget.isRegistered) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAm
                ? 'ደረሰኝ ከመላክዎ በፊት እባክዎ መጀመሪያ በመለያዎ ይግቡ (Login)።'
                : 'Please sign in (Login) first before uploading a receipt.',
          ),
          backgroundColor: const Color(0xFF0284C7),
          behavior: SnackBarBehavior.floating,
        ),
      );
      final signedIn = await AccountUpgradeDialog.show(
        context,
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
        initialGrade: widget.defaultGrade,
        onSuccess: () {
          widget.onStatusChanged?.call();
        },
      );
      if (signedIn == true && mounted) {
        widget.onStatusChanged?.call();
        await _fetchSubmissions();
        if (!mounted) {
          return;
        }
        final res = await PaymentReceiptDialog.show(
          context,
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          defaultGrade: widget.defaultGrade,
          initialTabIndex: 0,
        );
        if (res == true && mounted) {
          await _fetchSubmissions();
          widget.onStatusChanged?.call();
        }
      }
      return;
    }

    if (!mounted) {
      return;
    }
    final res = await PaymentReceiptDialog.show(
      context,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      defaultGrade: widget.defaultGrade,
      initialTabIndex: initialTabIndex,
    );
    if (res == true || mounted) {
      await _fetchSubmissions();
      widget.onStatusChanged?.call();
    }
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

    final PaymentSubmissionModel? latest =
        (widget.isRegistered && _submissions.isNotEmpty)
            ? _submissions.first
            : null;

    final bool isApproved = latest?.status == 'approved';
    final bool isRejected = latest?.status == 'rejected';
    final bool isPending = latest?.status == 'pending';

    Color activeBorderColor = borderColor;
    if (isApproved) {
      activeBorderColor =
          const Color(0xFF10B981).withValues(alpha: isLight ? 0.6 : 0.8);
    } else if (isRejected) {
      activeBorderColor =
          const Color(0xFFEF4444).withValues(alpha: isLight ? 0.6 : 0.8);
    } else if (isPending) {
      activeBorderColor =
          const Color(0xFFF59E0B).withValues(alpha: isLight ? 0.6 : 0.8);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20.0),
        border: Border.all(
          color: activeBorderColor,
          width: latest != null ? 1.6 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with single clean "+" Icon Button
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAm ? 'ደረሰኝ መላኪያ' : 'Receipt Upload',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.isRegistered
                          ? (isAm
                              ? 'ደረሰኝ ለመላክ + ይንኩ'
                              : 'Tap + to upload receipt')
                          : (isAm
                              ? 'ደረሰኝ ለመላክ መጀመሪያ ይመዝገቡ'
                              : 'Register first, then tap + to upload'),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.isRegistered)
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  tooltip: isAm ? 'ሁኔታውን አድስ' : 'Refresh Status',
                  color: subColor,
                  onPressed: _fetchSubmissions,
                ),
              IconButton(
                onPressed: () => _handleAddReceiptTap(initialTabIndex: 0),
                tooltip: isAm ? 'ደረሰኝ ጨምር' : 'Add Receipt',
                icon: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),

          if (_isLoading && widget.isRegistered) ...[
            const SizedBox(height: 12),
            const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF2563EB),
                ),
              ),
            ),
          ] else if (latest != null) ...[
            const SizedBox(height: 12),
            _buildLatestStatusBanner(latest, isAm, isLight),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                await PaymentReceiptControlScreen.open(
                  context,
                  isDarkMode: widget.isDarkMode,
                  languageCode: widget.languageCode,
                  defaultGrade: widget.defaultGrade,
                );
                await _fetchSubmissions();
                widget.onStatusChanged?.call();
              },
              icon: const Icon(
                Icons.tune_rounded,
                size: 17,
                color: Color(0xFF2563EB),
              ),
              label: Text(
                isAm
                    ? 'የደረሰኝ እና Exam 12 መቆጣጠሪያ ገጽ'
                    : 'Receipt & Exam 12 Control Page',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2563EB),
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.45),
                ),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLatestStatusBanner(
    PaymentSubmissionModel sub,
    bool isAm,
    bool isLight,
  ) {
    final bool isApproved = sub.status == 'approved';
    final bool isRejected = sub.status == 'rejected';
    final bool isPending = !isApproved && !isRejected;
    final bool isOverdue12h =
        isPending && DateTime.now().difference(sub.submittedAt).inHours >= 12;

    Color bannerBg = const Color(0xFFF59E0B);
    Color statusTextColor = const Color(0xFFB45309);
    IconData statusIcon = Icons.hourglass_top_rounded;
    String statusTitle = isAm
        ? (isOverdue12h ? 'ከ12 ሰዓት አልፏል (PENDING)' : 'በመጠባበቅ ላይ (3–12 ሰዓት)')
        : (isOverdue12h ? 'Delayed (>12 Hours)' : 'Pending (3–12 Hours)');
    String statusDesc = isAm
        ? (isOverdue12h
            ? 'ደረሰኝዎ ከ12 ሰዓት በላይ ሆኖታል። እባክዎ አሁኑኑ በቴሌግራም @Ethioconcept_centerteam ያውሩን።'
            : 'ደረሰኝዎ ወደ ዳታቤዝ ገብቷል። በ3–12 ሰዓታት ውስጥ Approve ይደረጋል። ከ12 ሰዓት ካለፈ በቴሌግራም @Ethioconcept_centerteam ያውሩን።')
        : (isOverdue12h
            ? 'Over 12 hours passed. Please contact @Ethioconcept_centerteam on Telegram.'
            : 'Receipt saved to database. Approval takes 3–12 hours. If delayed >12h, message @Ethioconcept_centerteam on Telegram.');

    if (isApproved) {
      bannerBg = const Color(0xFF10B981);
      statusTextColor = const Color(0xFF047857);
      statusIcon = Icons.check_circle_rounded;
      statusTitle = isAm ? 'ደረሰኝዎ ጸድቋል (APPROVED)' : 'Receipt Approved';
      statusDesc = isAm
          ? 'ጥቅልዎ ተረጋግጦ ሙሉ የትምህርት ይዘቶች ተከፍተዋል።'
          : 'Verified! Curriculum unlocked.';
    } else if (isRejected) {
      bannerBg = const Color(0xFFEF4444);
      statusTextColor = const Color(0xFFB91C1C);
      statusIcon = Icons.cancel_rounded;
      statusTitle = isAm ? 'ደረሰኙ ውድቅ ተደርጓል (REJECTED)' : 'Receipt Rejected';
      statusDesc = (sub.adminNotes?.isNotEmpty ?? false)
          ? sub.adminNotes!
          : (isAm
              ? 'ደረሰኙ ግልጽ አይደለም። እንደገና Upload ያድርጉ ወይም @Ethioconcept_centerteam ያውሩን።'
              : 'Invalid receipt. Re-upload or contact @Ethioconcept_centerteam on Telegram.');
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bannerBg.withValues(alpha: isLight ? 0.08 : 0.15),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: bannerBg.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(statusIcon, color: bannerBg, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  statusTitle,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: isLight ? statusTextColor : bannerBg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            statusDesc,
            style: TextStyle(
              fontSize: 11.5,
              color:
                  isLight ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              height: 1.35,
            ),
          ),
          if (isPending || isRejected) ...[
            const SizedBox(height: 8),
            InkWell(
              onTap: _openTelegramSupport,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.send_rounded,
                      size: 14,
                      color: Color(0xFF0284C7),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isAm
                          ? 'በቴሌግራም ያውሩን: @Ethioconcept_centerteam'
                          : 'Telegram: @Ethioconcept_centerteam',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0284C7),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${sub.packageType} (${isAm ? 'ክፍል' : 'Grade'} ${sub.grade})',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2563EB),
                ),
              ),
              InkWell(
                onTap: () =>
                    _handleAddReceiptTap(initialTabIndex: isRejected ? 0 : 1),
                child: Text(
                  isRejected
                      ? (isAm ? 'እንደገና ላክ' : 'Re-submit')
                      : (isAm ? 'ዝርዝር እይ >' : 'View Status >'),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: isRejected
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF2563EB),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}