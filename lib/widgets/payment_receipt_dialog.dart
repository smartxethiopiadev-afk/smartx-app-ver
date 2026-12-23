import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/credential_auth_service.dart';
import '../services/payment_receipt_service.dart';
import '../services/subscription_service.dart';
import 'account_upgrade_dialog.dart';
import 'start_package_section.dart';

class PaymentReceiptDialog extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int defaultGrade;
  final String? defaultPackage;
  final int initialTabIndex;

  const PaymentReceiptDialog({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.defaultGrade = 9,
    this.defaultPackage,
    this.initialTabIndex = 0,
  });

  static Future<bool?> show(
    BuildContext context, {
    required bool isDarkMode,
    required String languageCode,
    int defaultGrade = 9,
    String? defaultPackage,
    int initialTabIndex = 0,
  }) async {
    final bool isAuth = await CredentialAuthService.isAuthenticated();
    if (!isAuth) {
      if (!context.mounted) {
        return false;
      }
      final isAm = languageCode == 'am';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAm
                ? 'ደረሰኝ ከመላክዎ በፊት እባክዎ መጀመሪያ በመለያዎ ይግቡ (Login)።'
                : 'Please sign in (Login) before uploading a receipt.',
          ),
          backgroundColor: const Color(0xFF0284C7),
          behavior: SnackBarBehavior.floating,
        ),
      );
      final loginOk = await AccountUpgradeDialog.show(
        context,
        isDarkMode: isDarkMode,
        languageCode: languageCode,
        initialGrade: defaultGrade,
      );
      if (loginOk != true || !context.mounted) {
        return false;
      }
    }

    if (!context.mounted) {
      return false;
    }
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => PaymentReceiptDialog(
        isDarkMode: isDarkMode,
        languageCode: languageCode,
        defaultGrade: defaultGrade,
        defaultPackage: defaultPackage,
        initialTabIndex: initialTabIndex,
      ),
    );
  }

  @override
  State<PaymentReceiptDialog> createState() => _PaymentReceiptDialogState();
}

class _PaymentReceiptDialogState extends State<PaymentReceiptDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _nameController = TextEditingController();

  late int _selectedGrade;
  late String _selectedPackage;

  Uint8List? _selectedImageBytes;
  String? _selectedFileName;
  bool _isUploading = false;
  String? _errorMessage;

  List<PaymentSubmissionModel> _mySubmissions = [];
  bool _isLoadingHistory = false;

  static const String supportTelegramUsername = '@Ethioconcept_centerteam';
  static const String supportTelegramUrl =
      'https://t.me/Ethioconcept_centerteam';

  static const String _amharicReviewExplanation =
      'ደረሰኝዎ በቀጥታ ወደ Telegram የድጋፍ ቡድናችን ይላካል። ቡድናችን ደረሰኝዎን አጣርቶ ከ3 እስከ 12 ሰዓታት ባለው ጊዜ ውስጥ ያጸድቀዋል (Approve ያደርጋል)። ከጸደቀ በኋላ በዚህ ሳጥን ወይም በ "ክፍያ እና ፓኬጅ" ገጽ ላይ "🚀 Start Your Package" የሚለውን ቁልፍ ሲጫኑ ሰዓቱ መቁጠር ይጀምራል። ከ12 ሰዓት በላይ ከቆየ በቴሌግራም @Ethioconcept_centerteam ያውሩን።';

  static const String _englishReviewExplanation =
      'Your receipt is sent straight to our Telegram support team. Once verified (usually 3–12 hours), tap "🚀 Start Your Package" whenever you are ready to begin your timer. Contact @Ethioconcept_centerteam if it takes longer than 12 hours.';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: (widget.initialTabIndex >= 0 && widget.initialTabIndex < 2)
          ? widget.initialTabIndex
          : 0,
    );
    _selectedGrade =
        [9, 10, 11, 12].contains(widget.defaultGrade) ? widget.defaultGrade : 9;
    _selectedPackage = (widget.defaultPackage != null &&
            widget.defaultPackage!.trim().isNotEmpty)
        ? SubscriptionService.normalizePackageId(
            widget.defaultPackage!.trim(),
            fallbackGrade: _selectedGrade,
          )
        : 'pkg_grade_$_selectedGrade';
    _loadSavedUserData();
    _loadStudentHistory();
  }

  Future<void> _loadSavedUserData() async {
    final isAuth = await CredentialAuthService.isAuthenticated();
    if (!isAuth) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final cached = await CredentialAuthService.getCachedCredentials();
    final phone = (cached['phoneNumber']?.isNotEmpty ?? false)
        ? cached['phoneNumber']!
        : (prefs.getString('student_phone') ??
            prefs.getString('registered_phone') ??
            prefs.getString('user_phoneNumber') ??
            '');
    final name = (cached['fullName']?.isNotEmpty ?? false)
        ? cached['fullName']!
        : (prefs.getString('student_full_name') ??
            prefs.getString('student_name') ??
            prefs.getString('user_fullName') ??
            prefs.getString('user_name') ??
            '');
    final savedGrade =
        prefs.getInt('user_grade') ?? prefs.getInt('selected_grade');
    if (mounted) {
      setState(() {
        if (phone.isNotEmpty) {
          _phoneController.text = phone;
        }
        if (name.isNotEmpty) {
          _nameController.text = name;
        }
        if (savedGrade != null && [9, 10, 11, 12].contains(savedGrade)) {
          _selectedGrade = savedGrade;
          if (widget.defaultPackage == null ||
              widget.defaultPackage!.trim().isEmpty) {
            _selectedPackage = 'pkg_grade_$savedGrade';
          }
        }
      });
    }
  }

  Future<void> _loadStudentHistory() async {
    final isAuth = await CredentialAuthService.isAuthenticated();
    if (!isAuth) {
      if (mounted) {
        setState(() {
          _mySubmissions = [];
          _isLoadingHistory = false;
        });
      }
      return;
    }
    setState(() => _isLoadingHistory = true);
    final list = await PaymentReceiptService.getStudentSubmissions(
      filterPhone: _phoneController.text.trim(),
    );
    if (mounted) {
      setState(() {
        _mySubmissions = list;
        _isLoadingHistory = false;
      });
    }
  }
  
  @override
  void dispose() {
    _tabController.dispose();
    _phoneController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? file =
          await PaymentReceiptService.pickReceiptImage(source: source);
      if (file != null) {
        final bytes = await file.readAsBytes();
        if (mounted) {
          setState(() {
            _selectedImageBytes = bytes;
            _selectedFileName = file.name;
            _errorMessage = null;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        final isAm = widget.languageCode == 'am';
        setState(() {
          _errorMessage = isAm
              ? 'ስክሪንሾት መምረጥ አልተቻለም፡ $e'
              : 'Could not pick screenshot: $e';
        });
      }
    }
  }

  Future<void> _openTelegramSupport() async {
    final Uri uri = Uri.parse(supportTelegramUrl);
    bool launched = false;
    try {
      if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      launched = false;
    }

    if (!launched) {
      await Clipboard.setData(
        const ClipboardData(text: supportTelegramUsername),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Telegram username copied: $supportTelegramUsername'),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _submitReceipt() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final isAm = widget.languageCode == 'am';
    if (_selectedImageBytes == null) {
      setState(() {
        _errorMessage = isAm
            ? 'እባክዎ የደረሰኝ ስክሪንሾት ፎቶ ይጫኑ (Upload screenshot)'
            : 'Please select a receipt screenshot image';
      });
      return;
    }

    setState(() {
      _isUploading = true;
      _errorMessage = null;
    });

    String phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      final cached = await CredentialAuthService.getCachedCredentials();
      phone = (cached['phoneNumber'] ?? '').trim();
    }
    final name = _nameController.text.trim();

    final result = await PaymentReceiptService.submitPaymentReceipt(
      userPhone: phone,
      studentName: name.isNotEmpty ? name : 'Student ($phone)',
      grade: _selectedGrade,
      packageType: _selectedPackage,
      paymentMethod: 'telegram_receipt',
      transactionRef: 'REC_${DateTime.now().millisecondsSinceEpoch}',
      amountPaid: 0.0,
      imageBytes: _selectedImageBytes,
      fileExtension: _selectedFileName?.split('.').last ?? 'jpg',
    );

    if (!mounted) {
      return;
    }
    setState(() => _isUploading = false);

    if (result.success && result.submission != null) {
      _showSuccessDialog(result.submission!);
      await _loadStudentHistory();
      _tabController.animateTo(1);
    } else {
      setState(() {
        _errorMessage = result.message;
      });
    }
  }

  void _showSuccessDialog(PaymentSubmissionModel submission) {
    final isAm = widget.languageCode == 'am';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(22),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF10B981),
                size: 48,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isAm
                  ? 'ደረሰኝዎ በተሳካ ሁኔታ ወደ Telegram ተልኳል!'
                  : 'Receipt Sent to Support Successfully!',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16.5,
                fontWeight: FontWeight.w900,
                color:
                    widget.isDarkMode ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.hourglass_top_rounded,
                    color: Color(0xFFF59E0B),
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isAm
                        ? 'በመጠባበቅ ላይ (ከ3–12 ሰዓት • ክፍል ${submission.grade})'
                        : 'Pending Review (3–12 hrs • Grade ${submission.grade})',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFD97706),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isAm ? _amharicReviewExplanation : _englishReviewExplanation,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.55,
                color: widget.isDarkMode
                    ? const Color(0xFFCBD5E1)
                    : const Color(0xFF475569),
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _openTelegramSupport,
              icon: const Icon(
                Icons.send_rounded,
                size: 16,
                color: Color(0xFF0284C7),
              ),
              label: Text(
                isAm
                    ? 'በቴሌግራም ያውሩን: $supportTelegramUsername'
                    : 'Chat on Telegram: $supportTelegramUsername',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0284C7),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  isAm ? 'እሺ (ገባኝ)' : 'OK, Got It',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _prettySlug(String slug) {
    if (slug == 'ict') return 'ICT';
    return slug
        .split('_')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  String _formatPackageTitle(String packageType, int grade, bool isAm) {
    final p = SubscriptionService.normalizePackageId(
      packageType,
      fallbackGrade: grade,
    );
    if (p == 'pkg_all_grades') {
      return isAm ? 'ሁሉም ክፍሎች VIP (9–12)' : 'All Grades VIP (9–12)';
    }
    if (p == 'pkg_exam_12') {
      return isAm ? '12ኛ ክፍል ኢንትራንስ (ሁሉም)' : 'Grade 12 Entrance Exam (All)';
    }
    if (p == 'pkg_exam_12_natural') {
      return isAm
          ? '12ኛ ክፍል ኢንትራንስ (Natural)'
          : 'Grade 12 Exam (Natural)';
    }
    if (p == 'pkg_exam_12_social') {
      return isAm ? '12ኛ ክፍል ኢንትራንስ (Social)' : 'Grade 12 Exam (Social)';
    }
    if (p == 'pkg_grade_${grade}_note') {
      return isAm ? '$gradeኛ ክፍል Short Notes' : 'Grade $grade Short Notes';
    }
    if (p == 'pkg_grade_${grade}_quiz') {
      return isAm ? '$gradeኛ ክፍል Quiz & Exams' : 'Grade $grade Quiz Bank';
    }
    if (p.startsWith('pkg_grade_')) {
      return isAm ? '$gradeኛ ክፍል ሙሉ ፓኬጅ' : 'Grade $grade Full Package';
    }
    final unitM = RegExp(r'^pkg_unit_g(9|10|11|12)_([a-z0-9_]+?)_u(\d+)(?:_(note|quiz|video))?$')
        .firstMatch(p);
    if (unitM != null) {
      final subj = _prettySlug(unitM.group(2)!);
      final kind = unitM.group(4);
      final kindLabel = kind == 'note'
          ? (isAm ? ' (ማስታወሻ)' : ' (Notes)')
          : kind == 'quiz'
              ? (isAm ? ' (ጥያቄ)' : ' (Quiz)')
              : kind == 'video'
                  ? (isAm ? ' (ቪዲዮ)' : ' (Video)')
                  : '';
      return isAm
          ? '${unitM.group(1)}ኛ ክፍል $subj · ምዕራፍ ${unitM.group(3)}$kindLabel'
          : 'G${unitM.group(1)} $subj · Unit ${unitM.group(3)}$kindLabel';
    }
    final subjM = RegExp(r'^pkg_g(9|10|11|12)_([a-z0-9_]+?)(?:_(note|quiz|video))?$')
        .firstMatch(p);
    if (subjM != null) {
      final subj = _prettySlug(subjM.group(2)!);
      return isAm
          ? '${subjM.group(1)}ኛ ክፍል $subj (አንድ ትምህርት)'
          : 'G${subjM.group(1)} $subj (One Subject)';
    }
    if (p.endsWith('_note')) {
      return isAm ? 'Short Note ፓኬጅ ($p)' : 'Short Note ($p)';
    }
    if (p.endsWith('_quiz')) {
      return isAm ? 'Quiz ፓኬጅ ($p)' : 'Quiz Bank ($p)';
    }
    return packageType;
  }
  
  
  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';
    final Color bgColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    return Dialog(
      backgroundColor: bgColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 790),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      color: Color(0xFF2563EB),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAm ? 'ደረሰኝ ማስገቢያ' : 'Receipt Upload',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                          ),
                        ),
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
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                isAm
                                    ? 'Telegram & ዳታቤዝ ተገናኝቷል • ከ3–12 ሰዓት ማረጋገጫ'
                                    : 'Connected via Telegram • 3–12 hr verification',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: subColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: subColor),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            TabBar(
              controller: _tabController,
              labelColor: const Color(0xFF2563EB),
              unselectedLabelColor: subColor,
              indicatorColor: const Color(0xFF2563EB),
              indicatorWeight: 3,
              labelStyle: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
              unselectedLabelStyle: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
              tabs: [
                Tab(text: isAm ? '📤 ደረሰኝ ጫን' : '📤 Upload Receipt'),
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(isAm ? '📜 የእኔ ሁኔታ' : '📜 My Status'),
                      if (_mySubmissions.isNotEmpty) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_mySubmissions.length}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 1),
            // Appears only when an approved package is waiting to be started
            StartPackageSection(
              isDarkMode: widget.isDarkMode,
              languageCode: widget.languageCode,
              readyOnly: true,
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildUploadForm(
                    isDark,
                    isAm,
                    textColor,
                    subColor,
                    borderColor,
                  ),
                  _buildHistoryView(
                    isDark,
                    isAm,
                    textColor,
                    subColor,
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
  
  
  
  
  Widget _buildUploadForm(
    bool isDark,
    bool isAm,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    final List<Map<String, String>> packageChoices = [
      {
        'id': 'pkg_grade_$_selectedGrade',
        'label': isAm ? '$_selectedGradeኛ ክፍል ሙሉ' : 'Grade $_selectedGrade Full',
      },
      {
        'id': 'pkg_grade_${_selectedGrade}_note',
        'label': isAm ? '$_selectedGradeኛ Short Notes' : 'G$_selectedGrade Short Notes',
      },
      {
        'id': 'pkg_grade_${_selectedGrade}_quiz',
        'label': isAm ? '$_selectedGradeኛ Quiz' : 'G$_selectedGrade Quiz',
      },
      if (_selectedGrade == 12) ...[
        {
          'id': 'pkg_exam_12',
          'label': isAm ? '12ኛ ኢንትራንስ (ሁሉም)' : 'G12 Exam (All)',
        },
        {
          'id': 'pkg_exam_12_natural',
          'label': isAm ? '12ኛ ኢንትራንስ (Natural)' : 'G12 Exam (Natural)',
        },
        {
          'id': 'pkg_exam_12_social',
          'label': isAm ? '12ኛ ኢንትራንስ (Social)' : 'G12 Exam (Social)',
        },
      ],
    ];

    // A subject / unit package chosen on the plans screen is not part of the
    // fixed list above, so show it as its own (selected) choice.
    if (!packageChoices.any((c) => c['id'] == _selectedPackage) &&
        _selectedPackage.isNotEmpty) {
      packageChoices.insert(0, {
        'id': _selectedPackage,
        'label': _formatPackageTitle(_selectedPackage, _selectedGrade, isAm),
      });
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(18),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: Color(0xFFEF4444),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: Color(0xFFDC2626),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAm
                        ? 'የተማሪ መረጃ እና የፓኬጅ ምርጫ'
                        : 'Student Info & Package Selection',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: subColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _nameController,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                    decoration: InputDecoration(
                      labelText: isAm ? 'የተማሪ ሙሉ ስም *' : 'Student Full Name *',
                      prefixIcon: const Icon(
                        Icons.person_rounded,
                        size: 18,
                        color: Color(0xFF2563EB),
                      ),
                      filled: true,
                      fillColor:
                          isDark ? const Color(0xFF1E293B) : Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? (isAm ? 'የተማሪ ስም ያስፈልጋል' : 'Student name is required')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isAm ? 'የሚከፈተው ክፍል (Grade)' : 'Select Grade',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [9, 10, 11, 12].map((g) {
                      final isSelected = _selectedGrade == g;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _selectedGrade = g;
                                if (RegExp(r'^pkg_(unit_)?g(9|10|11|12)_')
                                    .hasMatch(_selectedPackage)) {
                                  _selectedPackage = _selectedPackage
                                      .replaceFirstMapped(
                                          RegExp(r'^(pkg_(?:unit_)?g)(9|10|11|12)_'),
                                          (m) => '${m.group(1)}${g}_');
                                } else if (_selectedPackage != 'pkg_all_grades') {
                                  if (_selectedPackage.endsWith('_note')) {
                                    _selectedPackage = 'pkg_grade_${g}_note';
                                  } else if (_selectedPackage.endsWith('_quiz')) {
                                    _selectedPackage = 'pkg_grade_${g}_quiz';
                                  } else {
                                    _selectedPackage = 'pkg_grade_$g';
                                  }
                                }
                              });
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFF2563EB)
                                    : (isDark
                                        ? const Color(0xFF1E293B)
                                        : Colors.white),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFF2563EB)
                                      : borderColor,
                                ),
                              ),
                              child: Text(
                                isAm ? '$gኛ' : 'G$g',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: isSelected ? Colors.white : textColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: packageChoices.map((pkg) {
                      final isSelected = _selectedPackage == pkg['id'];
                      return ChoiceChip(
                        label: Text(pkg['label']!),
                        selected: isSelected,
                        onSelected: (_) {
                          setState(() => _selectedPackage = pkg['id']!);
                        },
                        selectedColor: const Color(0xFF2563EB),
                        labelStyle: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isSelected ? Colors.white : textColor,
                        ),
                        backgroundColor:
                            isDark ? const Color(0xFF1E293B) : Colors.white,
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.28),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: Color(0xFF0284C7),
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isAm
                              ? 'የደረሰኝ ማረጋገጫ ሂደት (ከ3–12 ሰዓት)'
                              : 'Telegram Receipt Review (3–12 Hours)',
                          style: GoogleFonts.notoSansEthiopic(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF0284C7),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isAm
                        ? _amharicReviewExplanation
                        : _englishReviewExplanation,
                    style: TextStyle(
                      fontSize: 11.8,
                      color: textColor,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _openTelegramSupport,
                    child: Text(
                      isAm
                          ? '👉 በቴሌግራም ያውሩን: $supportTelegramUsername'
                          : '👉 Chat on Telegram: $supportTelegramUsername',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0284C7),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isAm
                  ? 'የደረሰኝ ፎቶ / ስክሪንሾት (Screenshot) *'
                  : 'Receipt Screenshot *',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _showImageSourcePicker,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _selectedImageBytes != null
                        ? const Color(0xFF10B981)
                        : const Color(0xFF2563EB).withValues(alpha: 0.45),
                    width: 1.4,
                  ),
                ),
                child: _selectedImageBytes != null
                    ? Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              _selectedImageBytes!,
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedFileName ??
                                      'receipt_screenshot.jpg',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: textColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isAm
                                      ? 'ፎቶው ተመርጧል (ለመቀየር ይንኩ)'
                                      : 'Image selected (tap to change)',
                                  style: const TextStyle(
                                    color: Color(0xFF10B981),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Color(0xFF10B981),
                            size: 22,
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          const Icon(
                            Icons.add_photo_alternate_rounded,
                            color: Color(0xFF2563EB),
                            size: 32,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isAm
                                ? 'የደረሰኝ ፎቶ እዚህ ይጫኑ'
                                : 'Tap to Upload Receipt Screenshot',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: textColor,
                            ),
                          ),
                          Text(
                            isAm
                                ? 'ከጋለሪ (Gallery) ወይም ካሜራ'
                                : 'From Gallery or Camera',
                            style: TextStyle(fontSize: 10.5, color: subColor),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: _isUploading ? null : _submitReceipt,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: _isUploading
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            isAm ? 'በመላክ ላይ...' : 'Sending...',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        isAm ? 'ደረሰኙን ላክ' : 'Submit Receipt',
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  
  
  Widget _buildHistoryView(
    bool isDark,
    bool isAm,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    if (_isLoadingHistory) {
      return const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: Color(0xFF2563EB),
        ),
      );
    }

    if (_mySubmissions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.receipt_long_outlined, size: 48, color: subColor),
              const SizedBox(height: 10),
              Text(
                isAm ? 'እስካሁን የተላከ ደረሰኝ የለም' : 'No Receipts Submitted Yet',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isAm
                    ? 'ደረሰኝዎን በመጀመሪያው ታብ ላይ በመላክ ከ3–12 ሰዓት ባለው ጊዜ ውስጥ ማረጋገጫ ያግኙ።'
                    : 'Upload your payment receipt in the first tab for fast verification.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: subColor, height: 1.4),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _tabController.animateTo(0),
                icon: const Icon(Icons.cloud_upload_rounded, size: 16),
                label: Text(isAm ? 'ደረሰኝ ጫን' : 'Upload Receipt'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadStudentHistory,
      color: const Color(0xFF2563EB),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _mySubmissions.length,
        itemBuilder: (context, index) {
          final item = _mySubmissions[index];
          final isApproved = item.status == 'approved';
          final isRejected = item.status == 'rejected';
          final isPending = !isApproved && !isRejected;
          final isOverdue12h = isPending &&
              DateTime.now().difference(item.submittedAt).inHours >= 12;

          Color statusColor = const Color(0xFFF59E0B);
          String statusLabel = isOverdue12h
              ? (isAm ? 'ከ12 ሰዓት አልፏል ⏳' : 'Over 12 hrs ⏳')
              : (isAm ? 'በመጠባበቅ ላይ (ከ3–12 ሰዓት) ⏳' : 'Pending (3–12 hrs) ⏳');
          IconData statusIcon = Icons.hourglass_top_rounded;

          if (isApproved) {
            statusColor = const Color(0xFF10B981);
            statusLabel = isAm ? 'ጸድቋል ✅' : 'Approved ✅';
            statusIcon = Icons.check_circle_rounded;
          } else if (isRejected) {
            statusColor = const Color(0xFFEF4444);
            statusLabel = isAm ? 'ውድቅ ተደርጓል ❌' : 'Rejected ❌';
            statusIcon = Icons.cancel_rounded;
          }

          final durationLabel = SubscriptionService.formatDurationMinutes(
            item.durationMinutes,
            languageCode: widget.languageCode,
          );

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isApproved
                    ? const Color(0xFF10B981).withValues(alpha: 0.5)
                    : (isRejected
                        ? const Color(0xFFEF4444).withValues(alpha: 0.5)
                        : borderColor),
                width: isApproved || isRejected ? 1.5 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: statusColor.withValues(alpha: 0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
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
                        Icon(statusIcon, color: statusColor, size: 17),
                        const SizedBox(width: 6),
                        Text(
                          isAm ? 'የተላከ ደረሰኝ' : 'Submitted Receipt',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.school_rounded,
                        color: Color(0xFF2563EB),
                        size: 14,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '${_formatPackageTitle(item.packageType, item.grade, isAm)} • $durationLabel',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF2563EB),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${isAm ? "መለያ" : "Ref"}: ${item.transactionRef}',
                  style: TextStyle(
                    fontSize: 11,
                    fontFamily: 'monospace',
                    color: subColor,
                  ),
                ),
                Text(
                  '${isAm ? "የተላከበት ቀን" : "Date"}: ${item.submittedAt.toString().split('.').first}',
                  style: TextStyle(fontSize: 10.5, color: subColor),
                ),
                if (isApproved) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_rounded,
                          color: Color(0xFF10B981),
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item.adminNotes ??
                                (isAm
                                    ? 'ደረሰኝዎ ጸድቋል! በ በዚህ ሳጥን ወይም በ "ክፍያ እና ፓኬጅ" ገጽ ላይ "🚀 Start Your Package" ን ይጫኑ።'
                                    : 'Approved! Tap "🚀 Start Your Package".'),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF047857),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (isRejected) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: Color(0xFFEF4444),
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isAm ? 'ውድቅ የተደረገበት ምክንያት፡' : 'Rejection Reason:',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.adminNotes ??
                              (isAm
                                  ? 'ደረሰኙ ግልጽ አይደለም። እባክዎ እንደገና ይላኩ ወይም በቴሌግራም $supportTelegramUsername ያውሩን።'
                                  : 'Receipt unclear. Please re-upload or contact $supportTelegramUsername.'),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 36,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _selectedGrade = item.grade;
                        });
                        _tabController.animateTo(0);
                      },
                      icon: const Icon(
                        Icons.refresh_rounded,
                        size: 16,
                        color: Color(0xFFEF4444),
                      ),
                      label: Text(
                        isAm ? 'እንደገና ደረሰኝ ላክ' : 'Re-upload Receipt',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                          color: Color(0xFFEF4444),
                          width: 1.3,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              color: Color(0xFFD97706),
                              size: 15,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                isOverdue12h
                                    ? (isAm
                                        ? 'ደረሰኝዎ ከ12 ሰዓት በላይ ሆኖታል። እባክዎ የተመዘገቡበትን ስልክ ቁጥርና ደረሰኝ ይዘው አሁኑኑ በቴሌግራም $supportTelegramUsername ያውሩን።'
                                        : 'Over 12 hours elapsed. Please contact $supportTelegramUsername with your phone number & receipt.')
                                    : (isAm
                                        ? _amharicReviewExplanation
                                        : _englishReviewExplanation),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFB45309),
                                  height: 1.45,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: _openTelegramSupport,
                          child: Text(
                            isAm
                                ? 'በቴሌግራም ያውሩን: $supportTelegramUsername'
                                : 'Chat on Telegram: $supportTelegramUsername',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0284C7),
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
        },
      ),
    );
  }

  void _showImageSourcePicker() {
    final isAm = widget.languageCode == 'am';
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(
                Icons.photo_library_rounded,
                color: Color(0xFF2563EB),
              ),
              title: Text(
                isAm ? 'ከጋለሪ ምረጥ (Gallery)' : 'Choose from Gallery',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.camera_alt_rounded,
                color: Color(0xFF10B981),
              ),
              title: Text(
                isAm ? 'በካሜራ አንሳ (Camera)' : 'Take Photo with Camera',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
          ],
        ),
      ),
    );
  }
}





  
  
  