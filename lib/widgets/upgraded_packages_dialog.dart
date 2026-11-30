import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../screens/price_plans_screen.dart';
import '../services/payment_receipt_service.dart';
import '../services/subscription_service.dart';
import 'payment_receipt_dialog.dart';

/// Displays all upgraded/unlocked packages for the authenticated student
/// and lets them continue seamlessly or upgrade further.
class UpgradedPackagesDialog extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final String studentName;
  final String studentPhone;
  final int defaultGrade;
  final VoidCallback? onContinue;
  final VoidCallback? onStatusChanged;

  const UpgradedPackagesDialog({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    required this.studentName,
    required this.studentPhone,
    this.defaultGrade = 9,
    this.onContinue,
    this.onStatusChanged,
  });

  static Future<bool?> show(
    BuildContext context, {
    required bool isDarkMode,
    required String languageCode,
    required String studentName,
    required String studentPhone,
    int defaultGrade = 9,
    VoidCallback? onContinue,
    VoidCallback? onStatusChanged,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => UpgradedPackagesDialog(
        isDarkMode: isDarkMode,
        languageCode: languageCode,
        studentName: studentName,
        studentPhone: studentPhone,
        defaultGrade: defaultGrade,
        onContinue: onContinue,
        onStatusChanged: onStatusChanged,
      ),
    );
  }

  @override
  State<UpgradedPackagesDialog> createState() => _UpgradedPackagesDialogState();
}

class _UpgradedPackagesDialogState extends State<UpgradedPackagesDialog> {
  List<String> _packages = [];
  DateTime? _expiresAt;
  PaymentSubmissionModel? _pendingSubmission;
  bool _isSyncing = false;
  String? _syncNote;

  @override
  void initState() {
    super.initState();
    _loadCachedAndSync();
  }

  Future<void> _loadCachedAndSync() async {
    await SubscriptionService.init();
    final initial = SubscriptionService.getUnlockedPackagesSync().toList()
      ..sort();
    final exp = await SubscriptionService.getSubscriptionExpiresAt();
    if (mounted) {
      setState(() {
        _packages = initial;
        _expiresAt = exp;
      });
    }
    await _syncFromServer();
  }

  Future<void> _syncFromServer() async {
    if (_isSyncing) return;
    setState(() {
      _isSyncing = true;
      _syncNote = null;
    });

    final bool isAm = widget.languageCode == 'am';
    bool synced = false;
    try {
      if (widget.studentPhone.trim().isNotEmpty) {
        synced =
            await SubscriptionService.syncWithSupabase(widget.studentPhone);
      }
      final updated = (await SubscriptionService.getUnlockedPackages()).toList()
        ..sort();
      final exp = await SubscriptionService.getSubscriptionExpiresAt();

      PaymentSubmissionModel? pending;
      if (widget.studentPhone.trim().isNotEmpty) {
        try {
          final submissions = await PaymentReceiptService.getStudentSubmissions(
            filterPhone: widget.studentPhone,
          );
          for (final s in submissions) {
            if (s.status == 'pending') {
              pending = s;
              break;
            }
          }
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _packages = updated;
          _expiresAt = exp;
          _pendingSubmission = pending;
          _isSyncing = false;
          _syncNote =
              synced ? (isAm ? 'ከሰርቨር ጋር ታድሷል' : 'Synced with server') : null;
        });
        widget.onStatusChanged?.call();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSyncing = false;
        });
      }
    }
  }

  _PackageMeta _describePackage(String rawId, bool isAm) {
    final pkg = SubscriptionService.normalizePackageId(rawId);

    if (pkg == 'pkg_all_grades') {
      return _PackageMeta(
        title: isAm ? 'ሁሉም ክፍሎች VIP (9ኛ–12ኛ)' : 'All Grades VIP (Grades 9–12)',
        subtitle: isAm
            ? 'ሁሉንም የትምህርት ዓይነቶች፣ ቪዲዮዎች እና ፈተናዎች ይከፍታል'
            : 'Full access to all grades, video lessons, notes & quizzes',
        icon: Icons.workspace_premium_rounded,
        color: const Color(0xFF8B5CF6),
      );
    }

    if (pkg == 'pkg_exam_12') {
      return _PackageMeta(
        title: isAm
            ? '12ኛ ክፍል ማትሪክ (Natural & Social)'
            : 'Grade 12 Entrance Exam (All)',
        subtitle: isAm
            ? 'የብሔራዊ ፈተና ልምምድ እና ማብራሪያዎች'
            : 'Complete Ethiopian Entrance Exam bank & explanations',
        icon: Icons.school_rounded,
        color: const Color(0xFF0284C7),
      );
    }

    if (pkg == 'pkg_exam_12_natural') {
      return _PackageMeta(
        title:
            isAm ? '12ኛ ክፍል ማትሪክ (Natural Science)' : 'Grade 12 Exam (Natural)',
        subtitle: isAm
            ? 'የተፈጥሮ ሳይንስ ብሔራዊ ፈተና ጥያቄዎች'
            : 'Natural Science entrance exam questions & solutions',
        icon: Icons.science_rounded,
        color: const Color(0xFF0EA5E9),
      );
    }

    if (pkg == 'pkg_exam_12_social') {
      return _PackageMeta(
        title:
            isAm ? '12ኛ ክፍል ማትሪክ (Social Science)' : 'Grade 12 Exam (Social)',
        subtitle: isAm
            ? 'የማህበራዊ ሳይንስ ብሔራዊ ፈተና ጥያቄዎች'
            : 'Social Science entrance exam questions & solutions',
        icon: Icons.public_rounded,
        color: const Color(0xFF0EA5E9),
      );
    }

    final gradeMatch = RegExp(r'^pkg_grade_(9|10|11|12)$').firstMatch(pkg);
    if (gradeMatch != null) {
      final g = gradeMatch.group(1)!;
      return _PackageMeta(
        title: isAm ? '$gኛ ክፍል ሙሉ ፓኬጅ' : 'Grade $g Full Package',
        subtitle: isAm
            ? 'የ$gኛ ክፍል ሁሉም ምዕራፎች፣ ቪዲዮዎች እና ጥያቄዎች'
            : 'All Grade $g subjects, units, video lessons & exams',
        icon: Icons.auto_stories_rounded,
        color: const Color(0xFF10B981),
      );
    }

    final subjMatch =
        RegExp(r'^pkg_g(9|10|11|12)_([a-z0-9_]+)$').firstMatch(pkg);
    if (subjMatch != null) {
      final g = subjMatch.group(1)!;
      final subjRaw = subjMatch.group(2)!.replaceAll('_', ' ');
      final subjTitle = subjRaw
          .split(' ')
          .where((w) => w.isNotEmpty)
          .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
          .join(' ');
      return _PackageMeta(
        title: isAm ? '$gኛ ክፍል • $subjTitle' : 'Grade $g • $subjTitle',
        subtitle: isAm
            ? 'የትምህርት ዓይነት የተከፈተ ፓኬጅ'
            : 'Unlocked subject lessons & practice bank',
        icon: Icons.menu_book_rounded,
        color: const Color(0xFF2563EB),
      );
    }

    if (pkg.contains('video')) {
      return _PackageMeta(
        title: isAm ? 'የቪዲዮ ትምህርት ፓኬጅ' : 'Video Lessons Package',
        subtitle: rawId,
        icon: Icons.play_circle_filled_rounded,
        color: const Color(0xFFE11D48),
      );
    }

    if (pkg.contains('pdf') || pkg.contains('notes')) {
      return _PackageMeta(
        title: isAm ? 'የማስታወሻ እና PDF ፓኬጅ' : 'PDF & Short Notes Package',
        subtitle: rawId,
        icon: Icons.picture_as_pdf_rounded,
        color: const Color(0xFFF59E0B),
      );
    }

    return _PackageMeta(
      title: rawId.replaceAll('_', ' ').toUpperCase(),
      subtitle: isAm ? 'የተከፈተ ፓኬጅ' : 'Active unlocked package',
      icon: Icons.verified_rounded,
      color: const Color(0xFF10B981),
    );
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '${local.year}-$m-$d';
  }

  Future<void> _openReceiptUpload() async {
    final res = await PaymentReceiptDialog.show(
      context,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      defaultGrade: widget.defaultGrade,
    );
    if (mounted && res == true) {
      await _syncFromServer();
    }
  }

  void _openPricePlans() {
    final navigator = Navigator.of(context);
    navigator.pop(false);
    if (navigator.mounted) {
      PricePlansScreen.open(
        navigator.context,
        grade: widget.defaultGrade,
        isLight: !widget.isDarkMode,
        languageCode: widget.languageCode,
      );
    }
  }

  void _handleContinue() {
    widget.onContinue?.call();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';

    final Color bgColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color surfaceBg =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    final bool hasUpgrades = _packages.isNotEmpty;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 490, maxHeight: 650),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.16),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0284C7), Color(0xFF10B981)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.workspace_premium_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAm ? 'የተከፈቱ ፓኬጆች' : 'Upgraded Packages',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.studentPhone.isNotEmpty
                              ? '${widget.studentName} • ${widget.studentPhone}'
                              : widget.studentName,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: subColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _isSyncing ? null : _syncFromServer,
                    tooltip: isAm ? 'ፓኬጆችን አድስ' : 'Refresh Packages',
                    icon: _isSyncing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF0284C7),
                            ),
                          )
                        : const Icon(
                            Icons.sync_rounded,
                            color: Color(0xFF0284C7),
                            size: 22,
                          ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: Icon(Icons.close_rounded, color: subColor),
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: borderColor),

            // Body
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Summary Banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: (hasUpgrades
                                ? const Color(0xFF10B981)
                                : const Color(0xFF0284C7))
                            .withValues(alpha: isDark ? 0.16 : 0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: (hasUpgrades
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFF0284C7))
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            hasUpgrades
                                ? Icons.verified_rounded
                                : Icons.lock_open_rounded,
                            color: hasUpgrades
                                ? const Color(0xFF10B981)
                                : const Color(0xFF0284C7),
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  hasUpgrades
                                      ? (isAm
                                          ? '${_packages.length} የተከፈቱ ፓኬጆች አሉዎት'
                                          : '${_packages.length} Upgraded Package(s) Active')
                                      : (isAm
                                          ? 'መለያዎ ንቁ ነው (Free Unit 1)'
                                          : 'Account Active (Free Trial Tier)'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  hasUpgrades
                                      ? (_expiresAt != null
                                          ? (isAm
                                              ? 'አገልግሎቱ የሚያበቃበት ቀን፦ ${_formatDate(_expiresAt!)}'
                                              : 'Active until ${_formatDate(_expiresAt!)}')
                                          : (isAm
                                              ? 'ሙሉ መዳረሻ ተከፍቷል — ትምህርትዎን መቀጠል ይችላሉ'
                                              : 'Ready for study — tap Continue to proceed'))
                                      : (isAm
                                          ? 'ገና የተከፈተ ፓኬጅ የለም። ደረሰኝ በመላክ ወይም ፓኬጅ በመምረጥ ማሻሻል ይችላሉ።'
                                          : 'No paid packages unlocked yet. Upload a receipt or choose a plan to upgrade.'),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: subColor,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_syncNote != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.cloud_done_rounded,
                            size: 14,
                            color: Color(0xFF10B981),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _syncNote!,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ],
                      ),
                    ],

                    if (hasUpgrades) ...[
                      const SizedBox(height: 14),
                      Text(
                        isAm ? 'የተከፈቱ ፓኬጆች ዝርዝር' : 'Your Upgraded Packages',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: subColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._packages.map((rawId) {
                        final meta = _describePackage(rawId, isAm);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: surfaceBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: meta.color.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: meta.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(meta.icon,
                                    color: meta.color, size: 20),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      meta.title,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: textColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      meta.subtitle,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: subColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981)
                                      .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isAm ? 'ተከፍቷል' : 'ACTIVE',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF10B981),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],

                    if (_pendingSubmission != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFFF59E0B).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color:
                                const Color(0xFFF59E0B).withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.hourglass_top_rounded,
                              color: Color(0xFFF59E0B),
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                isAm
                                    ? 'የላኩት ደረሰኝ (${_pendingSubmission!.packageType}) በማረጋገጥ ላይ ነው።'
                                    : 'Pending receipt (${_pendingSubmission!.packageType}) is awaiting approval.',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            Divider(height: 1, color: borderColor),

            // Actions Footer
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _handleContinue,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 19),
                      label: Text(
                        isAm ? 'ቀጥል (Continue)' : 'Continue',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _openReceiptUpload,
                          icon: const Icon(
                            Icons.receipt_long_rounded,
                            size: 16,
                            color: Color(0xFF0284C7),
                          ),
                          label: Text(
                            isAm
                                ? (hasUpgrades ? 'ሌላ ፓኬጅ ጨምር' : 'ደረሰኝ ላክ')
                                : (hasUpgrades
                                    ? 'Upgrade More'
                                    : 'Upload Receipt'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0284C7),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: const Color(0xFF0284C7)
                                  .withValues(alpha: 0.45),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _openPricePlans,
                          icon: Icon(
                            Icons.sell_rounded,
                            size: 16,
                            color: textColor,
                          ),
                          label: Text(
                            isAm ? 'የዋጋ ዝርዝር' : 'Price Plans',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: borderColor),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PackageMeta {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _PackageMeta({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}
