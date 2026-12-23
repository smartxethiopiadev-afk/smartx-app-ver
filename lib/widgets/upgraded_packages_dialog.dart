import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../screens/price_plans_screen.dart';
import '../services/payment_receipt_service.dart';
import '../services/subscription_service.dart';
import 'payment_receipt_dialog.dart';

/// Displays pending ready-to-start packages & active upgraded packages
/// with real-time remaining duration and Short Note vs Quiz badges.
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
  Map<String, Map<String, dynamic>> _pendingPackages = {};
  DateTime? _expiresAt;
  PaymentSubmissionModel? _pendingSubmission;
  bool _isSyncing = false;
  String? _activatingPackageId;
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
    final pendingInitial = SubscriptionService.getPendingPackagesSync();
    final exp = await SubscriptionService.getSubscriptionExpiresAt();
    if (mounted) {
      setState(() {
        _packages = initial;
        _pendingPackages = Map<String, Map<String, dynamic>>.from(pendingInitial);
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
      final pendingUpdated = await SubscriptionService.getPendingPackages();
      final exp = await SubscriptionService.getSubscriptionExpiresAt();

      PaymentSubmissionModel? pendingSub;
      if (widget.studentPhone.trim().isNotEmpty) {
        try {
          final submissions = await PaymentReceiptService.getStudentSubmissions(
            filterPhone: widget.studentPhone,
          );
          for (final s in submissions) {
            if (s.status == 'pending') {
              pendingSub = s;
              break;
            }
          }
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _packages = updated;
          _pendingPackages =
              Map<String, Map<String, dynamic>>.from(pendingUpdated);
          _expiresAt = exp;
          _pendingSubmission = pendingSub;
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

  Future<void> _activatePackage(String pkgId) async {
    if (_activatingPackageId != null) return;
    setState(() => _activatingPackageId = pkgId);

    final res = await SubscriptionService.activateReadyPackage(
      pkgId,
      languageCode: widget.languageCode,
    );

    if (!mounted) return;

    final updated = (await SubscriptionService.getUnlockedPackages()).toList()
      ..sort();
    final pendingUpdated = await SubscriptionService.getPendingPackages();
    final exp = await SubscriptionService.getSubscriptionExpiresAt();

    if (!mounted) return;
    setState(() {
      _activatingPackageId = null;
      _packages = updated;
      _pendingPackages =
          Map<String, Map<String, dynamic>>.from(pendingUpdated);
      _expiresAt = exp;
    });

    widget.onStatusChanged?.call();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              res.success ? Icons.rocket_launch_rounded : Icons.error_outline_rounded,
              color: Colors.white,
              size: 19,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                res.message,
                style: GoogleFonts.notoSansEthiopic(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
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
  String _titleCase(String raw) {
    return raw
        .replaceAll('_', ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  _PackageMeta _describePackage(String rawId, bool isAm) {
    final pkg = SubscriptionService.normalizePackageId(rawId);

    if (pkg == 'pkg_all_grades') {
      return _PackageMeta(
        title: isAm
            ? 'ሁሉም ክፍሎች VIP (9ኛ–12ኛ)'
            : 'All Grades VIP (Grades 9–12)',
        subtitle: isAm
            ? 'ሁሉንም የትምህርት ዓይነቶች፣ ማስታወሻዎች እና ፈተናዎች ይከፍታል'
            : 'Full access to all grades, notes, videos & quizzes',
        badge: 'VIP ALL',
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
        badge: isAm ? 'ማትሪክ' : 'EXAM 12',
        icon: Icons.school_rounded,
        color: const Color(0xFF0284C7),
      );
    }

    if (pkg == 'pkg_exam_12_natural') {
      return _PackageMeta(
        title: isAm
            ? '12ኛ ክፍል ማትሪክ (Natural Science)'
            : 'Grade 12 Exam (Natural)',
        subtitle: isAm
            ? 'የተፈጥሮ ሳይንስ ብሔራዊ ፈተና ጥያቄዎች'
            : 'Natural Science entrance exam questions & solutions',
        badge: 'NATURAL',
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
        badge: 'SOCIAL',
        icon: Icons.public_rounded,
        color: const Color(0xFF0EA5E9),
      );
    }

    // One-unit packages: pkg_unit_g9_mathematics_u2_note / _quiz / _video
    final unitMatch = RegExp(
      r'^pkg_unit_g(9|10|11|12)_([a-z0-9_]+)_u(\d+)(?:_(note|quiz|video))?$',
    ).firstMatch(pkg);
    if (unitMatch != null) {
      final g = unitMatch.group(1)!;
      final subjTitle = _titleCase(unitMatch.group(2)!);
      final u = unitMatch.group(3)!;
      final kind = unitMatch.group(4);

      if (kind == 'note') {
        return _PackageMeta(
          title: isAm
              ? '$gኛ ክፍል • $subjTitle (Unit $u)'
              : 'Grade $g • $subjTitle (Unit $u)',
          subtitle: isAm ? 'የአንድ ምዕራፍ Short Note PDF' : 'Single Unit Short Note',
          badge: isAm ? 'SHORT NOTE' : 'SHORT NOTE',
          icon: Icons.picture_as_pdf_rounded,
          color: const Color(0xFFF59E0B),
        );
      }
      if (kind == 'quiz') {
        return _PackageMeta(
          title: isAm
              ? '$gኛ ክፍል • $subjTitle (Unit $u)'
              : 'Grade $g • $subjTitle (Unit $u)',
          subtitle: isAm ? 'የአንድ ምዕራፍ ጥያቄዎችና ልምምድ' : 'Single Unit Quiz & Practice',
          badge: 'QUIZ',
          icon: Icons.quiz_rounded,
          color: const Color(0xFF6366F1),
        );
      }
      if (kind == 'video') {
        return _PackageMeta(
          title: isAm
              ? '$gኛ ክፍል • $subjTitle (Unit $u)'
              : 'Grade $g • $subjTitle (Unit $u)',
          subtitle: isAm ? 'የአንድ ምዕራፍ ቪዲዮ ትምህርት' : 'Single Unit Video Lesson',
          badge: 'VIDEO',
          icon: Icons.play_circle_filled_rounded,
          color: const Color(0xFFE11D48),
        );
      }
      return _PackageMeta(
        title: isAm
            ? '$gኛ ክፍል • $subjTitle (Unit $u)'
            : 'Grade $g • $subjTitle (Unit $u)',
        subtitle: isAm ? 'የአንድ ምዕራፍ ሙሉ ፓኬጅ' : 'Single Unit Full Package',
        badge: 'UNIT $u',
        icon: Icons.menu_book_rounded,
        color: const Color(0xFF10B981),
      );
    }

    // Global Short Note / Quiz packages
    if (pkg == 'pkg_note_all') {
      return _PackageMeta(
        title: isAm ? 'ሁሉም ክፍሎች Short Notes' : 'All Grades Short Notes',
        subtitle: isAm
            ? 'የ9ኛ–12ኛ ክፍል PDF ማስታወሻዎች'
            : 'All Grade 9–12 PDF short notes',
        badge: 'SHORT NOTE',
        icon: Icons.picture_as_pdf_rounded,
        color: const Color(0xFFF59E0B),
      );
    }
    if (pkg == 'pkg_quiz_all') {
      return _PackageMeta(
        title: isAm ? 'ሁሉም ክፍሎች Quiz & Exams' : 'All Grades Quiz Bank',
        subtitle: isAm
            ? 'የ9ኛ–12ኛ ክፍል ልምምድ እና ፈተናዎች'
            : 'All Grade 9–12 quizzes & unit exams',
        badge: 'QUIZ',
        icon: Icons.quiz_rounded,
        color: const Color(0xFF6366F1),
      );
    }

    // Grade-wide Short Note / Quiz / Video packages
    final gradeSplit = RegExp(
      r'^pkg_(?:grade_(9|10|11|12)_(note|quiz)|video_grade_(9|10|11|12))$',
    ).firstMatch(pkg);
    if (gradeSplit != null) {
      final g = gradeSplit.group(1) ?? gradeSplit.group(3)!;
      final kind = gradeSplit.group(2) ?? 'video';
      if (kind == 'note') {
        return _PackageMeta(
          title: isAm ? '$gኛ ክፍል Short Notes' : 'Grade $g Short Notes',
          subtitle: isAm
              ? 'የ$gኛ ክፍል ሁሉም PDF ማስታወሻዎች'
              : 'All Grade $g PDF short notes',
          badge: 'SHORT NOTE',
          icon: Icons.picture_as_pdf_rounded,
          color: const Color(0xFFF59E0B),
        );
      }
      if (kind == 'quiz') {
        return _PackageMeta(
          title: isAm ? '$gኛ ክፍል Quiz & Exams' : 'Grade $g Quiz Bank',
          subtitle: isAm
              ? 'የ$gኛ ክፍል ሁሉም ጥያቄዎችና ፈተናዎች'
              : 'All Grade $g quizzes & unit exams',
          badge: 'QUIZ',
          icon: Icons.quiz_rounded,
          color: const Color(0xFF6366F1),
        );
      }
      return _PackageMeta(
        title: isAm ? '$gኛ ክፍል ቪዲዮ ትምህርቶች' : 'Grade $g Video Lessons',
        subtitle: isAm
            ? 'የ$gኛ ክፍል ሁሉም ቪዲዮዎች'
            : 'All Grade $g video lessons',
        badge: 'VIDEO',
        icon: Icons.play_circle_filled_rounded,
        color: const Color(0xFFE11D48),
      );
    }

    // Subject-specific Short Note / Quiz / Video
    final subjSplit = RegExp(
      r'^pkg_g(9|10|11|12)_([a-z0-9_]+)_(note|quiz|video)$',
    ).firstMatch(pkg);
    if (subjSplit != null) {
      final g = subjSplit.group(1)!;
      final subjTitle = _titleCase(subjSplit.group(2)!);
      final kind = subjSplit.group(3)!;
      if (kind == 'note') {
        return _PackageMeta(
          title: isAm ? '$gኛ ክፍል • $subjTitle' : 'Grade $g • $subjTitle',
          subtitle: isAm ? 'Short Note PDF ማስታወሻ' : 'Subject Short Note PDF',
          badge: 'SHORT NOTE',
          icon: Icons.picture_as_pdf_rounded,
          color: const Color(0xFFF59E0B),
        );
      }
      if (kind == 'quiz') {
        return _PackageMeta(
          title: isAm ? '$gኛ ክፍል • $subjTitle' : 'Grade $g • $subjTitle',
          subtitle: isAm ? 'ጥያቄዎች እና የምዕራፍ ፈተና' : 'Subject Quiz & Practice Bank',
          badge: 'QUIZ',
          icon: Icons.quiz_rounded,
          color: const Color(0xFF6366F1),
        );
      }
      return _PackageMeta(
        title: isAm ? '$gኛ ክፍል • $subjTitle' : 'Grade $g • $subjTitle',
        subtitle: isAm ? 'የቪዲዮ ትምህርት ፓኬጅ' : 'Subject Video Lessons',
        badge: 'VIDEO',
        icon: Icons.play_circle_filled_rounded,
        color: const Color(0xFFE11D48),
      );
    }

    final gradeMatch = RegExp(r'^pkg_grade_(9|10|11|12)$').firstMatch(pkg);
    if (gradeMatch != null) {
      final g = gradeMatch.group(1)!;
      return _PackageMeta(
        title: isAm ? '$gኛ ክፍል ሙሉ ፓኬጅ' : 'Grade $g Full Package',
        subtitle: isAm
            ? 'የ$gኛ ክፍል ሁሉም ምዕራፎች፣ ማስታወሻዎች እና ጥያቄዎች'
            : 'All Grade $g subjects, notes, videos & exams',
        badge: 'FULL GRADE',
        icon: Icons.auto_stories_rounded,
        color: const Color(0xFF10B981),
      );
    }

    final subjMatch =
        RegExp(r'^pkg_g(9|10|11|12)_([a-z0-9_]+)$').firstMatch(pkg);
    if (subjMatch != null) {
      final g = subjMatch.group(1)!;
      final subjTitle = _titleCase(subjMatch.group(2)!);
      return _PackageMeta(
        title: isAm ? '$gኛ ክፍል • $subjTitle' : 'Grade $g • $subjTitle',
        subtitle: isAm
            ? 'ሙሉ የትምህርት ዓይነት (Note + Quiz)'
            : 'Unlocked subject notes & practice bank',
        badge: 'SUBJECT',
        icon: Icons.menu_book_rounded,
        color: const Color(0xFF2563EB),
      );
    }

    if (pkg.contains('video')) {
      return _PackageMeta(
        title: isAm ? 'የቪዲዮ ትምህርት ፓኬጅ' : 'Video Lessons Package',
        subtitle: rawId,
        badge: 'VIDEO',
        icon: Icons.play_circle_filled_rounded,
        color: const Color(0xFFE11D48),
      );
    }

    if (pkg.contains('quiz')) {
      return _PackageMeta(
        title: isAm ? 'የጥያቄዎች (Quiz) ፓኬጅ' : 'Quiz & Practice Package',
        subtitle: rawId,
        badge: 'QUIZ',
        icon: Icons.quiz_rounded,
        color: const Color(0xFF6366F1),
      );
    }

    if (pkg.contains('pdf') || pkg.contains('note')) {
      return _PackageMeta(
        title: isAm ? 'የማስታወሻ (Short Note) ፓኬጅ' : 'Short Notes Package',
        subtitle: rawId,
        badge: 'SHORT NOTE',
        icon: Icons.picture_as_pdf_rounded,
        color: const Color(0xFFF59E0B),
      );
    }

    return _PackageMeta(
      title: rawId.replaceAll('_', ' ').toUpperCase(),
      subtitle: isAm ? 'የተከፈተ ፓኬጅ' : 'Active unlocked package',
      badge: isAm ? 'ንቁ' : 'ACTIVE',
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
    final bool hasPending = _pendingPackages.isNotEmpty;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 680),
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
                                      : hasPending
                                          ? (isAm
                                              ? '${_pendingPackages.length} ለመጀመር ዝግጁ የሆነ ፓኬጅ አለዎት'
                                              : '${_pendingPackages.length} Approved Package(s) Ready')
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
                                              ? 'የመጨረሻው አገልግሎት የሚያበቃበት ቀን፦ ${_formatDate(_expiresAt!)}'
                                              : 'Latest active until ${_formatDate(_expiresAt!)}')
                                          : (isAm
                                              ? 'ሙሉ መዳረሻ ተከፍቷል — ትምህርትዎን መቀጠል ይችላሉ'
                                              : 'Ready for study — tap Continue to proceed'))
                                      : hasPending
                                          ? (isAm
                                              ? 'ከታች ያለውን "Start Your Package" ቁልፍ ሲጫኑ ሰዓቱ መቁጠር ይጀምራል።'
                                              : 'Tap "Start Your Package" below when ready to begin your timer.')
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
                    // Ready-to-Start Approved Packages (Countdown begins on tap)
                    if (hasPending) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isDark
                                ? [
                                    const Color(0xFF065F46)
                                        .withValues(alpha: 0.45),
                                    const Color(0xFF0369A1)
                                        .withValues(alpha: 0.35),
                                  ]
                                : [
                                    const Color(0xFFECFDF5),
                                    const Color(0xFFE0F2FE),
                                  ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFF10B981)
                                .withValues(alpha: 0.55),
                            width: 1.4,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(7),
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
                                  child: Text(
                                    isAm
                                        ? '🎉 ፓኬጅዎ ዝግጁ ነው!'
                                        : '🎉 Your Package is Ready!',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ..._pendingPackages.entries.map((entry) {
                              final pkgId = entry.key;
                              final data = entry.value;
                              final meta = _describePackage(pkgId, isAm);
                              final int mins =
                                  (data['duration_minutes'] is num)
                                      ? (data['duration_minutes'] as num).toInt()
                                      : int.tryParse(data['duration_minutes']
                                                  ?.toString() ??
                                              '') ??
                                          525600;
                              final durationLabel =
                                  SubscriptionService.formatDurationMinutes(
                                mins,
                                languageCode: widget.languageCode,
                              );
                              final bool isStarting =
                                  _activatingPackageId == pkgId;

                              return Container(
                                margin: const EdgeInsets.only(top: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: bgColor,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: meta.color.withValues(alpha: 0.4),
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
                                            color: meta.color
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            meta.icon,
                                            color: meta.color,
                                            size: 19,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                meta.title,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: textColor,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 7,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: meta.color
                                                          .withValues(
                                                              alpha: 0.14),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              6),
                                                    ),
                                                    child: Text(
                                                      meta.badge,
                                                      style: TextStyle(
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                        color: meta.color,
                                                      ),
                                                    ),
                                                  ),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 7,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                              0xFF0284C7)
                                                          .withValues(
                                                              alpha: 0.12),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              6),
                                                    ),
                                                    child: Text(
                                                      isAm
                                                          ? 'ቆይታ: $durationLabel'
                                                          : 'Duration: $durationLabel',
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color:
                                                            Color(0xFF0284C7),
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
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 44,
                                      child: ElevatedButton.icon(
                                        onPressed: _activatingPackageId != null
                                            ? null
                                            : () => _activatePackage(pkgId),
                                        icon: isStarting
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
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
                                              ? (isAm
                                                  ? 'በመጀመር ላይ...'
                                                  : 'Starting...')
                                              : '🚀 Start Your Package',
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xFF10B981),
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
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

                    // Active Packages with Short Note / Quiz Badge & Remaining Time
                    if (hasUpgrades) ...[
                      const SizedBox(height: 16),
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
                        final timeLeft =
                            SubscriptionService.formatPackageRemainingTimeSync(
                          rawId,
                          languageCode: widget.languageCode,
                        );

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: surfaceBg,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: meta.color.withValues(alpha: 0.38),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(9),
                                    decoration: BoxDecoration(
                                      color: meta.color.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(
                                      meta.icon,
                                      color: meta.color,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                      color: meta.color.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      meta.badge,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w900,
                                        color: meta.color,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.timer_outlined,
                                          size: 13,
                                          color: Color(0xFF10B981),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          timeLeft,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF10B981),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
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
  final String badge;
  final IconData icon;
  final Color color;

  const _PackageMeta({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.color,
  });
}