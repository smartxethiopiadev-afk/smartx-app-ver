import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../services/credential_auth_service.dart';
import '../services/payment_receipt_service.dart';
import '../services/subscription_service.dart';
import 'friendly_error_card.dart';
import 'payment_receipt_dialog.dart';

class RegisterStudentDialog extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int? initialGrade;
  final VoidCallback? onSuccess;

  const RegisterStudentDialog({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.initialGrade,
    this.onSuccess,
  });

  static Future<bool?> show(
    BuildContext context, {
    bool isDarkMode = false,
    String languageCode = 'am',
    int? initialGrade,
    VoidCallback? onSuccess,
  }) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => RegisterStudentDialog(
        isDarkMode: isDarkMode,
        languageCode: languageCode,
        initialGrade: initialGrade,
        onSuccess: onSuccess,
      ),
    );
  }

  @override
  State<RegisterStudentDialog> createState() => _RegisterStudentDialogState();
}

class _RegisterStudentDialogState extends State<RegisterStudentDialog> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // Integrated optional payment receipt upload controllers
  final _amountController = TextEditingController();
  final _txRefController = TextEditingController();

  late int _selectedGrade;
  String _selectedStream = 'Natural';
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  bool _attachReceipt = false;
  late AvailablePackageOption _selectedPackage;
  String _paymentMethod = 'telebirr';
  Uint8List? _receiptBytes;
  String? _receiptFileName;

  bool _isLoading = false;
  String? _errorMessage;

  static const String _telebirrPhone = '0992480372';
  static const String _cbeAccount = '1000589234821';

  @override
  void initState() {
    super.initState();
    _selectedGrade = (widget.initialGrade != null && [9, 10, 11, 12].contains(widget.initialGrade))
        ? widget.initialGrade!
        : 9;
    _selectedPackage = _selectedGrade == 12
        ? kStandardPackages.firstWhere((p) => p.id == 'exam_mode_12', orElse: () => kStandardPackages.first)
        : kStandardPackages.first;
    _amountController.text = _selectedPackage.price.toStringAsFixed(0);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _amountController.dispose();
    _txRefController.dispose();
    super.dispose();
  }

  Future<void> _pickReceiptImage(ImageSource source) async {
    try {
      final XFile? file = await PaymentReceiptService.pickReceiptImage(source: source);
      if (file != null) {
        final bytes = await file.readAsBytes();
        if (mounted) {
          setState(() {
            _receiptBytes = bytes;
            _receiptFileName = file.name;
            _errorMessage = null;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'ስክሪንሾት መምረጥ አልተቻለም፡ $e');
      }
    }
  }

  void _showImagePickerSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: Color(0xFF2563EB)),
              title: Text(
                widget.languageCode == 'am' ? 'ከጋለሪ ምረጥ (Gallery)' : 'Choose from Gallery',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _pickReceiptImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: Color(0xFF10B981)),
              title: Text(
                widget.languageCode == 'am' ? 'በካሜራ አንሳ (Camera)' : 'Take Photo',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _pickReceiptImage(ImageSource.camera);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    final pass = _passwordController.text.trim();
    final confirmPass = _confirmPasswordController.text.trim();

    if (pass != confirmPass) {
      setState(() {
        _errorMessage = widget.languageCode == 'am'
            ? 'የይለፍ ቃሎቹ አይመሳሰሉም። እባክዎ ደግመው ያረጋግጡ።'
            : 'Passwords do not match. Please verify.';
      });
      return;
    }

    if (_attachReceipt && _receiptBytes == null) {
      setState(() {
        _errorMessage = widget.languageCode == 'am'
            ? 'ደረሰኝ ለማያያዝ እባክዎ የክፍያ ስክሪንሾት ፎቶ ይምረጡ (ወይም ማብሪያውን ያጥፉ)።'
            : 'Please pick a payment receipt screenshot (or turn off receipt upload).';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    try {
      final result = await CredentialAuthService.registerStudent(
        fullName: name,
        phoneNumber: phone,
        password: pass,
        grade: _selectedGrade,
        stream: _selectedGrade >= 11 ? _selectedStream : null,
      );

      if (!mounted) return;

      if (result.isSuccess) {
        String receiptStatusMsg = '';
        if (_attachReceipt && _receiptBytes != null) {
          final String pkgLabel = widget.languageCode == 'am'
              ? _selectedPackage.titleAm
              : _selectedPackage.titleEn;
          final double amt = double.tryParse(_amountController.text.trim()) ?? _selectedPackage.price;
          final submitRes = await PaymentReceiptService.submitPaymentReceipt(
            userPhone: result.phoneNumber ?? phone,
            studentName: name,
            grade: _selectedGrade,
            packageType: _selectedPackage.id == 'exam_mode_12' ? 'exam_mode_12' : pkgLabel,
            paymentMethod: _paymentMethod,
            transactionRef: _txRefController.text.trim(),
            amountPaid: amt,
            imageBytes: _receiptBytes,
            fileExtension: _receiptFileName?.split('.').last ?? 'jpg',
          );
          if (submitRes.success) {
            receiptStatusMsg = widget.languageCode == 'am'
                ? ' እና ደረሰኝዎ በተሳካ ሁኔታ ተልኳል!'
                : ' & receipt uploaded for verification!';
          } else {
            receiptStatusMsg = widget.languageCode == 'am'
                ? ' (ደረሰኝ መላክ አልተሳካም፤ ከመለያ ገጽ ላይ እንደገና ይሞክሩ)'
                : ' (Receipt upload deferred — retry from Account tab)';
          }
        }

        if (!mounted) return;
        setState(() => _isLoading = false);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    (widget.languageCode == 'am'
                            ? 'እንኳን ደስ አለዎት! ምዝገባዎ በተሳካ ሁኔታ ተጠናቋል'
                            : 'Registration successful! Welcome to Ethio Concept Center') +
                        receiptStatusMsg,
                    style: GoogleFonts.notoSansEthiopic(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 4),
          ),
        );

        widget.onSuccess?.call();
        Navigator.of(context).pop(true);
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = result.message ?? (widget.languageCode == 'am'
              ? 'ምዝገባው አልተሳካም። እባክዎ ደግመው ይሞክሩ።'
              : 'Registration failed.');
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'ስህተት: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDarkMode;
    final isAmharic = widget.languageCode == 'am';

    final bgColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final cardBorder = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final fieldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 490),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: cardBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.15),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(22.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Dialog Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF0284C7), Color(0xFF0EA5E9)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.person_add_rounded, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAmharic ? 'አዲስ ተማሪ ምዝገባ' : 'Student Registration',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isAmharic
                                  ? 'መለያ ይፍጠሩ እና ከፈለጉ የክፍያ ደረሰኝ አብረው ይላኩ'
                                  : 'Create account & optionally attach payment receipt',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: subColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        icon: Icon(Icons.close_rounded, color: subColor),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  if (_errorMessage != null) ...[
                    FriendlyErrorCard(
                      errorMessage: _errorMessage!,
                      isDarkMode: isDark,
                      languageCode: widget.languageCode,
                      onDismiss: () => setState(() => _errorMessage = null),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Full Name
                  Text(
                    isAmharic ? 'ሙሉ ስም (Full Name)' : 'Full Name',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textColor),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _nameController,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: isAmharic ? 'ምሳሌ፦ አበባው ታደሰ' : 'e.g. Abebaw Tadesse',
                      hintStyle: TextStyle(color: subColor.withValues(alpha: 0.7), fontSize: 13),
                      prefixIcon: const Icon(Icons.badge_outlined, color: Color(0xFF0284C7), size: 20),
                      filled: true,
                      fillColor: fieldBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return isAmharic ? 'እባክዎ ሙሉ ስም ያስገቡ' : 'Please enter full name';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  // Phone Number
                  Text(
                    isAmharic ? 'ስልክ ቁጥር (Phone Number)' : 'Phone Number',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textColor),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: '09... ወይም 07...',
                      hintStyle: TextStyle(color: subColor.withValues(alpha: 0.7), fontSize: 13),
                      prefixIcon: const Icon(Icons.phone_android_rounded, color: Color(0xFF0284C7), size: 20),
                      filled: true,
                      fillColor: fieldBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    validator: (val) {
                      final clean = SubscriptionService.sanitizeEthiopianPhone(val ?? '');
                      if (clean.isEmpty || clean.length < 9) {
                        return isAmharic ? 'ትክክለኛ የኢትዮጵያ ስልክ ቁጥር ያስገቡ' : 'Invalid phone number';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  // Grade Selection
                  Text(
                    isAmharic ? 'የትምህርት ክፍል (Grade)' : 'Select Grade',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textColor),
                  ),
                  const SizedBox(height: 8),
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
                                if (g == 12) {
                                  _selectedPackage = kStandardPackages.firstWhere(
                                    (p) => p.id == 'exam_mode_12',
                                    orElse: () => kStandardPackages.first,
                                  );
                                  _amountController.text = _selectedPackage.price.toStringAsFixed(0);
                                }
                              });
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFF0284C7)
                                    : (isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected ? const Color(0xFF0284C7) : cardBorder,
                                ),
                              ),
                              child: Text(
                                '$g',
                                style: TextStyle(
                                  fontSize: 14,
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

                  // Stream selection for 11 & 12
                  if (_selectedGrade >= 11) ...[
                    const SizedBox(height: 12),
                    Text(
                      isAmharic ? 'የትምህርት ዘርፍ (Stream)' : 'Academic Stream',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textColor),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => _selectedStream = 'Natural'),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _selectedStream == 'Natural'
                                    ? const Color(0xFF0284C7).withValues(alpha: 0.15)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _selectedStream == 'Natural'
                                      ? const Color(0xFF0284C7)
                                      : cardBorder,
                                  width: _selectedStream == 'Natural' ? 1.5 : 1,
                                ),
                              ),
                              child: Text(
                                isAmharic ? 'የተፈጥሮ ሳይንስ (Natural)' : 'Natural Science',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: _selectedStream == 'Natural'
                                      ? const Color(0xFF0284C7)
                                      : subColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => _selectedStream = 'Social'),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _selectedStream == 'Social'
                                    ? const Color(0xFF0284C7).withValues(alpha: 0.15)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _selectedStream == 'Social'
                                      ? const Color(0xFF0284C7)
                                      : cardBorder,
                                  width: _selectedStream == 'Social' ? 1.5 : 1,
                                ),
                              ),
                              child: Text(
                                isAmharic ? 'ማህበራዊ ሳይንስ (Social)' : 'Social Science',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: _selectedStream == 'Social'
                                      ? const Color(0xFF0284C7)
                                      : subColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 12),

                  // Password
                  Text(
                    isAmharic ? 'የይለፍ ቃል (Password)' : 'Password',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textColor),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: isAmharic ? 'ቢያንስ 4 ፊደላት ወይም ቁጥሮች' : 'At least 4 characters',
                      hintStyle: TextStyle(color: subColor.withValues(alpha: 0.7), fontSize: 13),
                      prefixIcon: const Icon(Icons.lock_outline_rounded, color: Color(0xFF0284C7), size: 20),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: subColor,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                      filled: true,
                      fillColor: fieldBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().length < 4) {
                        return isAmharic ? 'የይለፍ ቃል ቢያንስ 4 ፊደላት ይሁን' : 'Password must be >= 4 chars';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  // Confirm Password
                  Text(
                    isAmharic ? 'የይለፍ ቃል ማረጋገጫ (Confirm Password)' : 'Confirm Password',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textColor),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: isAmharic ? 'የይለፍ ቃሉን ደግመው ያስገቡ' : 'Re-enter your password',
                      hintStyle: TextStyle(color: subColor.withValues(alpha: 0.7), fontSize: 13),
                      prefixIcon: const Icon(Icons.lock_reset_rounded, color: Color(0xFF0284C7), size: 20),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: subColor,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                      ),
                      filled: true,
                      fillColor: fieldBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return isAmharic ? 'እባክዎ የይለፍ ቃሉን ደግመው ያስገቡ' : 'Please re-enter password';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Integrated Payment Receipt Attachment Section (Optional during registration)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _attachReceipt
                          ? const Color(0xFF2563EB).withValues(alpha: isDark ? 0.14 : 0.05)
                          : fieldBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _attachReceipt ? const Color(0xFF2563EB) : cardBorder,
                        width: _attachReceipt ? 1.4 : 1.0,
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
                                color: const Color(0xFF2563EB).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.receipt_long_rounded, color: Color(0xFF2563EB), size: 18),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAmharic
                                        ? 'የክፍያ ደረሰኝ አብረው ይላኩ (አማራጭ)'
                                        : 'Upload Receipt With Registration',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: textColor,
                                    ),
                                  ),
                                  Text(
                                    isAmharic
                                        ? 'ክፍያ ከፈጸሙ ስክሪንሾት አሁኑኑ ያያይዙ'
                                        : 'Attach screenshot now for fast activation',
                                    style: TextStyle(fontSize: 10.5, color: subColor),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: _attachReceipt,
                              activeThumbColor: const Color(0xFF2563EB),
                              onChanged: (v) => setState(() => _attachReceipt = v),
                            ),
                          ],
                        ),

                        if (_attachReceipt) ...[
                          const SizedBox(height: 12),
                          // Package dropdown
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: cardBorder),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<AvailablePackageOption>(
                                isExpanded: true,
                                value: _selectedPackage,
                                dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                                items: kStandardPackages.map((pkg) {
                                  return DropdownMenuItem<AvailablePackageOption>(
                                    value: pkg,
                                    child: Text(
                                      isAmharic ? pkg.titleAm : pkg.titleEn,
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textColor),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
                                onChanged: (pkg) {
                                  if (pkg != null) {
                                    setState(() {
                                      _selectedPackage = pkg;
                                      _amountController.text = pkg.price.toStringAsFixed(0);
                                    });
                                  }
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          // Bank selector + Amount row
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() => _paymentMethod = 'telebirr'),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: _paymentMethod == 'telebirr'
                                          ? const Color(0xFF0284C7).withValues(alpha: 0.14)
                                          : (isDark ? const Color(0xFF1E293B) : Colors.white),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: _paymentMethod == 'telebirr'
                                            ? const Color(0xFF0284C7)
                                            : cardBorder,
                                      ),
                                    ),
                                    child: Text(
                                      'Telebirr',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: _paymentMethod == 'telebirr' ? const Color(0xFF0284C7) : textColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() => _paymentMethod = 'cbe'),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: _paymentMethod == 'cbe'
                                          ? const Color(0xFF7C3AED).withValues(alpha: 0.14)
                                          : (isDark ? const Color(0xFF1E293B) : Colors.white),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: _paymentMethod == 'cbe' ? const Color(0xFF7C3AED) : cardBorder,
                                      ),
                                    ),
                                    child: Text(
                                      'CBE Bank',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: _paymentMethod == 'cbe' ? const Color(0xFF7C3AED) : textColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 96,
                                child: TextFormField(
                                  controller: _amountController,
                                  keyboardType: TextInputType.number,
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: textColor),
                                  decoration: InputDecoration(
                                    suffixText: 'ETB',
                                    suffixStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF10B981)),
                                    filled: true,
                                    fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Copyable bank account box
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: cardBorder),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _paymentMethod == 'telebirr'
                                        ? 'Telebirr: $_telebirrPhone'
                                        : 'CBE: $_cbeAccount',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: _paymentMethod == 'telebirr'
                                          ? const Color(0xFF0284C7)
                                          : const Color(0xFF7C3AED),
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: () {
                                    final target = _paymentMethod == 'telebirr' ? _telebirrPhone : _cbeAccount;
                                    Clipboard.setData(ClipboardData(text: target));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('$target ተገልብጧል (Copied)'),
                                        backgroundColor: const Color(0xFF10B981),
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      isAmharic ? 'ቅዳ' : 'Copy',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF2563EB)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _txRefController,
                            style: TextStyle(fontSize: 12.5, color: textColor),
                            decoration: InputDecoration(
                              hintText: isAmharic ? 'የትራንዛክሽን ቁጥር (TxRef - አማራጭ)' : 'Transaction Reference (Optional)',
                              hintStyle: TextStyle(fontSize: 11.5, color: subColor),
                              filled: true,
                              fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            ),
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: _showImagePickerSheet,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _receiptBytes != null
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF2563EB).withValues(alpha: 0.5),
                                  width: 1.3,
                                ),
                              ),
                              child: _receiptBytes != null
                                  ? Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: Image.memory(_receiptBytes!, width: 42, height: 42, fit: BoxFit.cover),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            _receiptFileName ?? 'receipt.jpg',
                                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textColor),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 20),
                                      ],
                                    )
                                  : Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.add_photo_alternate_rounded, color: Color(0xFF2563EB), size: 22),
                                        const SizedBox(width: 8),
                                        Text(
                                          isAmharic ? 'የደረሰኝ ስክሪንሾት ይምረጡ *' : 'Select Receipt Screenshot *',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF2563EB),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleRegister,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.how_to_reg_rounded, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  _attachReceipt
                                      ? (isAmharic ? 'ተመዝገብና ደረሰኝ ላክ' : 'Register & Submit Receipt')
                                      : (isAmharic ? 'ተመዝገብ (Create Account)' : 'Create Account'),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
