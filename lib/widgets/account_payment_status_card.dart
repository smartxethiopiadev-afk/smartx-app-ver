import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/payment_receipt_service.dart';
import 'payment_receipt_dialog.dart';

/// Interactive Payment Receipt Upload & "My Status" Dashboard Card for Account Screen
class AccountPaymentStatusCard extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final String? studentPhone;
  final int defaultGrade;
  final VoidCallback? onStatusChanged;

  const AccountPaymentStatusCard({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.studentPhone,
    this.defaultGrade = 9,
    this.onStatusChanged,
  });

  @override
  State<AccountPaymentStatusCard> createState() => _AccountPaymentStatusCardState();
}

class _AccountPaymentStatusCardState extends State<AccountPaymentStatusCard> {
  List<PaymentSubmissionModel> _submissions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchSubmissions();
  }

  @override
  void didUpdateWidget(covariant AccountPaymentStatusCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studentPhone != widget.studentPhone || oldWidget.defaultGrade != widget.defaultGrade) {
      _fetchSubmissions();
    }
  }

  Future<void> _fetchSubmissions() async {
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
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openDialog({int initialTabIndex = 0}) async {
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
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    final PaymentSubmissionModel? latest =
        _submissions.isNotEmpty ? _submissions.first : null;

    final bool isApproved = latest?.status == 'approved';
    final bool isRejected = latest?.status == 'rejected';
    final bool isPending = latest?.status == 'pending';

    Color activeBorderColor = borderColor;
    if (isApproved) {
      activeBorderColor = const Color(0xFF10B981).withValues(alpha: isLight ? 0.6 : 0.8);
    } else if (isRejected) {
      activeBorderColor = const Color(0xFFEF4444).withValues(alpha: isLight ? 0.6 : 0.8);
    } else if (isPending) {
      activeBorderColor = const Color(0xFFF59E0B).withValues(alpha: isLight ? 0.6 : 0.8);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18.0),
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
          // 1. Header with Icon, Title, and Live Database Indicator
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
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAm ? 'የክፍያ ደረሰኝ እና የእኔ ሁኔታ' : 'Payment Receipt & My Status',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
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
                          isAm ? 'ከዳታቤዝ ጋር የተገናኘ (Supabase Live)' : 'Database Connected & Synced',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: subColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 20),
                tooltip: isAm ? 'ሁኔታውን አድስ' : 'Refresh Status',
                color: const Color(0xFF2563EB),
                onPressed: _fetchSubmissions,
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 2. Action Buttons: [Upload Receipt] & [My Status (tab 1)]
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _openDialog(initialTabIndex: 0),
                  icon: const Icon(Icons.cloud_upload_rounded, size: 17, color: Colors.white),
                  label: Text(
                    isAm ? 'ደረሰኝ ጫን' : 'Upload Receipt',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openDialog(initialTabIndex: 1),
                  icon: const Icon(Icons.manage_search_rounded, size: 18, color: Color(0xFF2563EB)),
                  label: Text(
                    isAm ? 'የእኔ ሁኔታ' : 'My Status',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF2563EB), width: 1.3),
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // 3. Status Preview Container: Shows Pending, Approved, or Rejected state
          if (_isLoading)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              alignment: Alignment.center,
              child: const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF2563EB)),
              ),
            )
          else if (latest != null) ...[
            _buildLatestStatusBanner(latest, isAm, isLight),
          ] else ...[
            // Friendly prompt to upload receipt
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.info_outline_rounded,
                      color: Color(0xFF0284C7),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isAm
                          ? 'ክፍያ ፈጽመዋል? ደረሰኝዎን ከላይ ባለው ቁልፍ በመላክ የትምህርት ፓኬጅዎን በደቂቃዎች ውስጥ ያረጋግጡ።'
                          : 'Made a transfer? Upload your receipt above to activate your learning package in minutes.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: subColor,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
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

    Color bannerBg = const Color(0xFFF59E0B); // Amber for Pending
    Color statusTextColor = const Color(0xFFB45309);
    IconData statusIcon = Icons.hourglass_top_rounded;
    String statusTitle = isAm ? 'በመጠባበቅ ላይ (PENDING ⏳)' : 'Pending Verification ⏳';
    String statusDesc = isAm
        ? 'ደረሰኝዎ በዳታቤዝ ተመዝግቧል፤ አድሚኑ ፈትሾ እስኪያነቃ ጥቂት ደቂቃ ይጠብቁ።'
        : 'Your receipt is recorded in database; admin will review and approve shortly.';

    if (isApproved) {
      bannerBg = const Color(0xFF10B981);
      statusTextColor = const Color(0xFF047857);
      statusIcon = Icons.check_circle_rounded;
      statusTitle = isAm ? 'ክፍያዎ ጸድቋል (APPROVED ✅)' : 'Payment Approved & Active ✅';
      statusDesc = isAm
          ? 'ክፍያዎ ተረጋግጦ ሙሉ የትምህርት ይዘቶች በተሳካ ሁኔታ ተከፍተዋል።'
          : 'Payment verified! Full educational curriculum has been unlocked.';
    } else if (isRejected) {
      bannerBg = const Color(0xFFEF4444);
      statusTextColor = const Color(0xFFB91C1C);
      statusIcon = Icons.cancel_rounded;
      statusTitle = isAm ? 'ደረሰኙ ውድቅ ተደርጓል (REJECTED ❌)' : 'Receipt Rejected ❌';
      statusDesc = sub.adminNotes?.isNotEmpty ?? false
          ? sub.adminNotes!
          : (isAm
              ? 'የትራንዛክሽን ቁጥሩ ወይም ደረሰኙ ትክክል አይደለም። እባክዎ እንደገና ይላኩ።'
              : 'Transaction code or screenshot invalid. Please re-submit.');
    }

    return Container(
      padding: const EdgeInsets.all(13),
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
              Icon(statusIcon, color: bannerBg, size: 18),
              const SizedBox(width: 6),
              Text(
                statusTitle,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: isLight ? statusTextColor : bannerBg,
                ),
              ),
              const Spacer(),
              Text(
                '${sub.amountPaid.toStringAsFixed(0)} ETB',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: isLight ? statusTextColor : Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            statusDesc,
            style: TextStyle(
              fontSize: 11.5,
              color: isLight ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${sub.packageType} (ክፍል ${sub.grade})',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2563EB),
                ),
              ),
              if (isRejected)
                InkWell(
                  onTap: () => _openDialog(initialTabIndex: 0),
                  child: Text(
                    isAm ? 'እንደገና ላክ 🔄' : 'Re-submit 🔄',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFFEF4444),
                    ),
                  ),
                )
              else
                InkWell(
                  onTap: () => _openDialog(initialTabIndex: 1),
                  child: Text(
                    isAm ? 'ዝርዝር እይ >' : 'View Details >',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF2563EB),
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
