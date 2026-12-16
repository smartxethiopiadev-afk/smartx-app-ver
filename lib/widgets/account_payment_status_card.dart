import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/credential_auth_service.dart';
import '../services/payment_receipt_service.dart';
import '../services/subscription_service.dart';
import '../screens/payment_receipt_control_screen.dart';
import 'account_upgrade_dialog.dart';
import 'payment_receipt_dialog.dart';

/// Clean, Modern In-Page Payment Status, Ready-to-Start & Active Packages Card.
/// Eliminates cluttered popups by showing "Start Your Package" right inside the Account Screen.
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
  Map<String, Map<String, dynamic>> _pendingPackages = {};
  List<String> _activePackages = [];
  bool _isLoading = false;
  String? _activatingPackageId;

  @override
  void initState() {
    super.initState();
    SubscriptionService.addListener(_onSubscriptionDataChanged);
    _loadState();
  }

  @override
  void didUpdateWidget(covariant AccountPaymentStatusCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isRegistered != widget.isRegistered ||
        oldWidget.studentPhone != widget.studentPhone ||
        oldWidget.defaultGrade != widget.defaultGrade) {
      _loadState();
    }
  }

  @override
  void dispose() {
    SubscriptionService.removeListener(_onSubscriptionDataChanged);
    super.dispose();
  }

  void _onSubscriptionDataChanged() {
    if (mounted) {
      _syncFromSubscriptionService();
    }
  }

  void _syncFromSubscriptionService() {
    final pending = SubscriptionService.getPendingPackagesSync();
    final active = SubscriptionService.getUnlockedPackagesSync().toList()
      ..sort();
    setState(() {
      _pendingPackages = Map<String, Map<String, dynamic>>.from(pending);
      _activePackages = active;
    });
  }

  Future<void> _loadState() async {
    final bool isAuth = await CredentialAuthService.isAuthenticated();
    if (!widget.isRegistered || !isAuth) {
      if (mounted) {
        setState(() {
          _submissions = [];
          _pendingPackages = {};
          _activePackages = [];
          _isLoading = false;
        });
      }
      return;
    }

    setState(() => _isLoading = true);
    try {
      await SubscriptionService.init();
      _syncFromSubscriptionService();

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
      if (!mounted) return;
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
        await _loadState();
      }
      return;
    }

    if (!mounted) return;
    final res = await PaymentReceiptDialog.show(
      context,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      defaultGrade: widget.defaultGrade,
      initialTabIndex: initialTabIndex,
    );
    if (res == true || mounted) {
      await _loadState();
      widget.onStatusChanged?.call();
    }
  }

  Future<void> _handleStartPackage(String packageId) async {
    if (_activatingPackageId != null) return;
    final isAm = widget.languageCode == 'am';

    setState(() => _activatingPackageId = packageId);
    final res = await SubscriptionService.activateReadyPackage(
      packageId,
      languageCode: widget.languageCode,
    );

    if (!mounted) return;
    setState(() => _activatingPackageId = null);
    _syncFromSubscriptionService();
    widget.onStatusChanged?.call();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              res.success
                  ? Icons.rocket_launch_rounded
                  : Icons.error_outline_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                res.message,
                style: GoogleFonts.notoSansEthiopic(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        backgroundColor:
            res.success ? const Color(0xFF10B981) : const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  String _formatPackageTitle(String rawId, bool isAm) {
    final pkg = SubscriptionService.normalizePackageId(
      rawId,
      fallbackGrade: widget.defaultGrade,
    );
    if (pkg == 'pkg_all_grades') {
      return isAm ? 'ሁሉም ክፍሎች VIP (9–12)' : 'All Grades VIP (9–12)';
    }
    if (pkg == 'pkg_exam_12') {
      return isAm ? '12ኛ ክፍል ማትሪክ (ሁሉም)' : 'Grade 12 Exam Mode (All)';
    }
    if (pkg == 'pkg_exam_12_natural') {
      return isAm ? '12ኛ ክፍል ማትሪክ (Natural)' : 'Grade 12 Exam (Natural)';
    }
    if (pkg == 'pkg_exam_12_social') {
      return isAm ? '12ኛ ክፍል ማትሪክ (Social)' : 'Grade 12 Exam (Social)';
    }
    if (pkg.endsWith('_note')) {
      return isAm ? 'የShort Note ፓኬጅ' : 'Short Notes Pack';
    }
    if (pkg.endsWith('_quiz')) {
      return isAm ? 'የQuiz እና ፈተና ፓኬጅ' : 'Quiz & Practice Pack';
    }
    if (pkg.startsWith('pkg_grade_')) {
      final g = pkg.replaceAll('pkg_grade_', '');
      return isAm ? '$gኛ ክፍል ሙሉ ፓኬጅ' : 'Grade $g Full Pack';
    }
    return rawId;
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

    final bool hasPendingReady = _pendingPackages.isNotEmpty;
    final bool hasActive = _activePackages.isNotEmpty;

    Color activeBorderColor = borderColor;
    if (hasPendingReady) {
      activeBorderColor = const Color(0xFF10B981);
    } else if (latest?.status == 'approved') {
      activeBorderColor = const Color(0xFF10B981).withValues(alpha: 0.7);
    } else if (latest?.status == 'rejected') {
      activeBorderColor = const Color(0xFFEF4444).withValues(alpha: 0.7);
    } else if (latest?.status == 'pending') {
      activeBorderColor = const Color(0xFFF59E0B).withValues(alpha: 0.7);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22.0),
        border: Border.all(
          color: activeBorderColor,
          width: hasPendingReady ? 1.8 : 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.2),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header with Title + Refresh + Add Receipt (+)
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2563EB), Color(0xFF0284C7)],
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
                      isAm ? 'የክፍያ እና ፓኬጅ ሁኔታ' : 'Package & Receipt Status',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasPendingReady
                          ? (isAm
                              ? '🎉 ለመጀመር ዝግጁ የሆነ ፓኬጅ አለዎት!'
                              : '🎉 Your approved package is ready to start!')
                          : (widget.isRegistered
                              ? (isAm
                                  ? 'ደረሰኝ ለመላክ + ይንኩ'
                                  : 'Tap + to upload a receipt')
                              : (isAm
                                  ? 'ደረሰኝ ለመላክ መጀመሪያ ይመዝገቡ'
                                  : 'Sign in/Register first to upload')),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: hasPendingReady
                            ? const Color(0xFF10B981)
                            : subColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.isRegistered)
                IconButton(
                  icon: const Icon(Icons.sync_rounded, size: 21),
                  tooltip: isAm ? 'ሁኔታውን አድስ' : 'Sync Status',
                  color: const Color(0xFF0284C7),
                  onPressed: () async {
                    if (widget.studentPhone != null) {
                      await SubscriptionService.syncWithSupabase(
                          widget.studentPhone!);
                    }
                    await _loadState();
                    widget.onStatusChanged?.call();
                  },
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

          // 2. Ready-to-Start Approved Packages (Clean In-Page Button)
          if (hasPendingReady) ...[
            const SizedBox(height: 14),
            ..._pendingPackages.entries.map((entry) {
              final pkgId = entry.key;
              final data = entry.value;
              final int mins = (data['duration_minutes'] is num)
                  ? (data['duration_minutes'] as num).toInt()
                  : int.tryParse(data['duration_minutes']?.toString() ?? '') ??
                      525600;
              final durationLabel = SubscriptionService.formatDurationMinutes(
                mins,
                languageCode: widget.languageCode,
              );
              final isStarting = _activatingPackageId == pkgId;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981)
                      .withValues(alpha: isLight ? 0.09 : 0.16),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.celebration_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _formatPackageTitle(pkgId, isAm),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                isAm
                                    ? 'ቆይታ፡ $durationLabel (ሲነኩት ሰዓቱ ይጀምራል)'
                                    : 'Duration: $durationLabel (starts on tap)',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF059669),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed: isStarting
                            ? null
                            : () => _handleStartPackage(pkgId),
                        icon: isStarting
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.rocket_launch_rounded,
                                size: 18,
                              ),
                        label: Text(
                          isStarting
                              ? (isAm ? 'በመጀመር ላይ...' : 'Starting...')
                              : (isAm
                                  ? 'ፓኬጅዎን ያስጀምሩ (Start Your Package)'
                                  : 'Start Your Package'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],

          // 3. Active Packages Strip with Remaining Time
          if (hasActive) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isLight
                    ? const Color(0xFFF8FAFC)
                    : const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        color: Color(0xFF10B981),
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isAm
                            ? 'የተከፈቱ ንቁ ፓኬጆች (${_activePackages.length})'
                            : 'Active Unlocked Packages (${_activePackages.length})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ..._activePackages.map((pkgId) {
                    final timeLeft =
                        SubscriptionService.formatPackageRemainingTimeSync(
                      pkgId,
                      languageCode: widget.languageCode,
                    );
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '• ${_formatPackageTitle(pkgId, isAm)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.timer_outlined,
                                  size: 11,
                                  color: Color(0xFF10B981),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  timeLeft,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF10B981),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],

          // 4. Submission Status Banner (Pending / Approved / Rejected)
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
          ] else if (latest != null && !hasPendingReady) ...[
            const SizedBox(height: 12),
            _buildLatestStatusBanner(latest, isAm, isLight),
          ],

          const SizedBox(height: 12),

          // 5. Open Full-Screen Control Page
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
                await _loadState();
                widget.onStatusChanged?.call();
              },
              icon: const Icon(
                Icons.tune_rounded,
                size: 17,
                color: Color(0xFF2563EB),
              ),
              label: Text(
                isAm
                    ? 'የደረሰኝ እና Exam 12 መቆጣጠሪያ ገጽ (ሙሉ ገጽ)'
                    : 'Receipt & Exam 12 Control Hub',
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
    String statusTitle = isOverdue12h
        ? (isAm ? 'ከ12 ሰዓት አልፏል (PENDING)' : 'Pending (Over 12 hrs)')
        : (isAm ? 'በመጠባበቅ ላይ (ከ3–12 ሰዓት)' : 'Pending Review (3–12 hrs)');
    String statusDesc = isOverdue12h
        ? (isAm
            ? 'ደረሰኝዎ ከ12 ሰዓት በላይ ሆኖታል። እባክዎ ስልክ ቁጥርዎንና ደረሰኝዎን በመያዝ በቴሌግራም @Ethioconcept_centerteam ላይ አሁኑኑ ያውሩን።'
            : 'Over 12 hours elapsed. Please reach out to @Ethioconcept_centerteam on Telegram with your phone & receipt.')
        : (isAm
            ? 'ደረሰኝዎ በTelegram ተልኳል። የድጋፍ ቡድናችን አጣርቶ እንዳጸደቀው ፓኬጅዎን የሚያስጀምሩበት ቁልፍ እዚህ ይወጣል።'
            : 'Your receipt is under Telegram review. Once approved, your Start Package button will appear right here.');

    if (isApproved) {
      bannerBg = const Color(0xFF10B981);
      statusTextColor = const Color(0xFF047857);
      statusIcon = Icons.check_circle_rounded;
      statusTitle = isAm ? 'ደረሰኝዎ ጸድቋል (APPROVED)' : 'Receipt Approved';
      statusDesc = isAm
          ? 'ደረሰኝዎ ተረጋግጦ የመረጡት የትምህርት ፓኬጅ ተከፍቷል።'
          : 'Payment verified and package unlocked successfully.';
    } else if (isRejected) {
      bannerBg = const Color(0xFFEF4444);
      statusTextColor = const Color(0xFFB91C1C);
      statusIcon = Icons.cancel_rounded;
      statusTitle = isAm ? 'ደረሰኙ ውድቅ ተደርጓል (REJECTED)' : 'Receipt Rejected';
      statusDesc = (sub.adminNotes?.isNotEmpty ?? false)
          ? sub.adminNotes!
          : (isAm
              ? 'የላኩት ደረሰኝ ግልጽ ወይም ትክክል አይደለም። እባክዎ ትክክለኛውን ደረሰኝ እንደገና ይላኩ ወይም በቴሌግራም @Ethioconcept_centerteam ያውሩን።'
              : 'Receipt unclear or invalid. Please re-upload or contact support.');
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
          const SizedBox(height: 6),
          Text(
            statusDesc,
            style: TextStyle(
              fontSize: 11.5,
              color:
                  isLight ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              height: 1.45,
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
                          : 'Chat on Telegram: @Ethioconcept_centerteam',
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
                '${sub.packageType} (${isAm ? "ክፍል" : "Grade"} ${sub.grade})',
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
                      ? (isAm ? 'እንደገና ላክ' : 'Re-upload')
                      : (isAm ? 'ዝርዝር እይ >' : 'View Details >'),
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