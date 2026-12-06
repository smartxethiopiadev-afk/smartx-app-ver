import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/credential_auth_service.dart';
import '../services/payment_receipt_service.dart';
import 'account_upgrade_dialog.dart';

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
      'ደረሰኝዎ ወደ ዳታቤዝ ከገባ በኋላ የድጋፍ ቡድናችን መረጃውን በጥንቃቄ አጣርቶ ከ3 እስከ 12 ሰዓታት ባለው ጊዜ ውስጥ መለያዎን ያጸድቃል (Approve ያደርጋል)። ትምህርቶቹም ወዲያውኑ ይከፈቱልዎታል። ነገር ግን ከ12 ሰዓት በላይ ቆይቶ ካልተከፈተልዎት፣ የተመዘገቡበትን ስልክ ቁጥር እና የደረሰኝ ፎቶ በመያዝ በቴሌግራም @Ethioconcept_centerteam ላይ መልዕክት ይላኩልን።';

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
        ? widget.defaultPackage!.trim()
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
        setState(() {
          _errorMessage = 'ስክሪንሾት መምረጥ አልተቻለም፡ $e';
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

    if (_selectedImageBytes == null) {
      setState(() {
        _errorMessage = 'እባክዎ የደረሰኝ ስክሪንሾት ፎቶ ይጫኑ (Upload screenshot)';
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
      paymentMethod: 'receipt_upload',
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
              'ደረሰኝዎ በተሳካ ሁኔታ ወደ ዳታቤዝ ገብቷል!',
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
                    'በመጠባበቅ ላይ (ከ3–12 ሰዓት • ክፍል ${submission.grade})',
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
              _amharicReviewExplanation,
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
              label: const Text(
                'በቴሌግራም ያውሩን: $supportTelegramUsername',
                style: TextStyle(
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
                child: const Text(
                  'እሺ (ገባኝ)',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatPackageTitle(String packageType, int grade) {
    final p = packageType.trim().toLowerCase();
    if (p == 'pkg_all_grades' || p.contains('all_grades')) {
      return 'ሁሉም ክፍሎች VIP (9–12)';
    }
    if (p == 'pkg_exam_12' || p.contains('exam')) {
      return '12ኛ ክፍል ኢንትራንስ ፈተና';
    }
    if (p.startsWith('pkg_grade_')) {
      return '$gradeኛ ክፍል ሙሉ ፓኬጅ';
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
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 780),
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
                            Text(
                              'ዳታቤዝ ተገናኝቷል • ከ3–12 ሰዓት ማረጋገጫ',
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
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildUploadForm(
                    isDark,
                    textColor,
                    subColor,
                    borderColor,
                  ),
                  _buildHistoryView(
                    isDark,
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
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    final List<Map<String, String>> packageChoices = [
      {
        'id': 'pkg_grade_$_selectedGrade',
        'label': '$_selectedGradeኛ ክፍል ሙሉ',
      },
      if (_selectedGrade == 12)
        {'id': 'pkg_exam_12', 'label': '12ኛ ክፍል ኢንትራንስ'},
      {'id': 'pkg_all_grades', 'label': 'ሁሉም ክፍሎች VIP (9–12)'},
    ];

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
                    'የተማሪ መረጃ እና የክፍል ምርጫ',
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
                      labelText: 'የተማሪ ሙሉ ስም *',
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
                        ? 'የተማሪ ስም ያስፈልጋል'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'የሚከፈተው ክፍል (Grade)',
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
                                if (_selectedPackage != 'pkg_all_grades') {
                                  _selectedPackage = 'pkg_grade_$g';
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
                                '$gኛ',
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
                          'የደረሰኝ ማረጋገጫ ሂደት (ከ3–12 ሰዓት)',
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
                    _amharicReviewExplanation,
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
                    child: const Text(
                      '👉 በቴሌግራም ያውሩን: $supportTelegramUsername',
                      style: TextStyle(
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
              'የደረሰኝ ፎቶ / ስክሪንሾት (Screenshot) *',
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
                                const Text(
                                  'ፎቶው ተመርጧል (ለመቀየር ይንኩ)',
                                  style: TextStyle(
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
                            'የደረሰኝ ፎቶ እዚህ ይጫኑ',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: textColor,
                            ),
                          ),
                          Text(
                            'ከጋለሪ (Gallery) ወይም ካሜራ',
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
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          ),
                          SizedBox(width: 10),
                          Text(
                            'በመላክ ላይ...',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        'ደረሰኙን ላክ',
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
                'እስካሁን የተላከ ደረሰኝ የለም',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'ደረሰኝዎን በመጀመሪያው ታብ ላይ በመላክ ከ3–12 ሰዓት ባለው ጊዜ ውስጥ ማረጋገጫ ያግኙ።',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: subColor, height: 1.4),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _tabController.animateTo(0),
                icon: const Icon(Icons.cloud_upload_rounded, size: 16),
                label: const Text('ደረሰኝ ጫን'),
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
          String statusLabel =
              isOverdue12h ? 'ከ12 ሰዓት አልፏል ⏳' : 'በመጠባበቅ ላይ (ከ3–12 ሰዓት) ⏳';
          IconData statusIcon = Icons.hourglass_top_rounded;

          if (isApproved) {
            statusColor = const Color(0xFF10B981);
            statusLabel = 'የተፈቀደ/አክቲቭ ✅';
            statusIcon = Icons.check_circle_rounded;
          } else if (isRejected) {
            statusColor = const Color(0xFFEF4444);
            statusLabel = 'ውድቅ ተደርጓል ❌';
            statusIcon = Icons.cancel_rounded;
          }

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
                          'የተላከ ደረሰኝ',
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
                          '${_formatPackageTitle(item.packageType, item.grade)} (ክፍል ${item.grade})',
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
                  'መለያ: ${item.transactionRef}',
                  style: TextStyle(
                    fontSize: 11,
                    fontFamily: 'monospace',
                    color: subColor,
                  ),
                ),
                Text(
                  'የተላከበት ቀን: ${item.submittedAt.toString().split('.').first}',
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
                                'ደረሰኝዎ በዳታቤዝ ተረጋግጦ የመረጡት የትምህርት ፓኬጅ ተከፍቷል!',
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
                        const Row(
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              color: Color(0xFFEF4444),
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'ውድቅ የተደረገበት ምክንያት፡',
                              style: TextStyle(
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
                              'ደረሰኙ ግልጽ አይደለም። እባክዎ እንደገና ይላኩ ወይም በቴሌግራም $supportTelegramUsername ያውሩን።',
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
                      label: const Text(
                        'እንደገና ደረሰኝ ላክ',
                        style: TextStyle(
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
                                    ? 'ደረሰኝዎ ከ12 ሰዓት በላይ ሆኖታል። እባክዎ የተመዘገቡበትን ስልክ ቁጥርና ደረሰኝ ይዘው አሁኑኑ በቴሌግራም $supportTelegramUsername ያውሩን።'
                                    : _amharicReviewExplanation,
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
                          child: const Text(
                            'በቴሌግራም ያውሩን: $supportTelegramUsername',
                            style: TextStyle(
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
              title: const Text(
                'ከጋለሪ ምረጥ (Gallery)',
                style: TextStyle(fontWeight: FontWeight.w700),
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
              title: const Text(
                'በካሜራ አንሳ (Camera)',
                style: TextStyle(fontWeight: FontWeight.w700),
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