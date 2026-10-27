import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/payment_receipt_service.dart';

/// Interactive Payment Receipt Submission Dialog
/// Allows students to upload payment screenshots, input transaction codes,
/// copy Telebirr/CBE account numbers, and save records to Supabase.
class PaymentReceiptDialog extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int defaultGrade;
  final String? defaultPackage;

  const PaymentReceiptDialog({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.defaultGrade = 9,
    this.defaultPackage,
  });

  static Future<bool?> show(
    BuildContext context, {
    required bool isDarkMode,
    required String languageCode,
    int defaultGrade = 9,
    String? defaultPackage,
  }) async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => PaymentReceiptDialog(
        isDarkMode: isDarkMode,
        languageCode: languageCode,
        defaultGrade: defaultGrade,
        defaultPackage: defaultPackage,
      ),
    );
  }

  @override
  State<PaymentReceiptDialog> createState() => _PaymentReceiptDialogState();
}

class _PaymentReceiptDialogState extends State<PaymentReceiptDialog> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _nameController = TextEditingController();
  final _txRefController = TextEditingController();
  final _amountController = TextEditingController(text: '350');

  String _paymentMethod = 'telebirr'; // 'telebirr', 'cbe'
  late int _selectedGrade;
  late String _selectedPackage;

  Uint8List? _selectedImageBytes;
  String? _selectedFileName;
  bool _isUploading = false;
  String? _errorMessage;

  static const String telebirrPhone = '0992480372';
  static const String telebirrName = 'Ethio Concept Center';
  static const String cbeAccount = '1000589234821';
  static const String cbeName = 'Ethio Concept Center';

  @override
  void initState() {
    super.initState();
    _selectedGrade = widget.defaultGrade;
    _selectedPackage = widget.defaultPackage ?? 'All Subjects Premium Package';
    _loadSavedUserData();
  }

  Future<void> _loadSavedUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString('student_phone') ?? prefs.getString('registered_phone') ?? '';
    final name = prefs.getString('student_full_name') ?? prefs.getString('student_name') ?? '';
    if (mounted) {
      setState(() {
        if (phone.isNotEmpty) _phoneController.text = phone;
        if (name.isNotEmpty) _nameController.text = name;
      });
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _nameController.dispose();
    _txRefController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? file = await PaymentReceiptService.pickReceiptImage(source: source);
      if (file != null) {
        final bytes = await file.readAsBytes();
        setState(() {
          _selectedImageBytes = bytes;
          _selectedFileName = file.name;
          _errorMessage = null;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'ስክሪንሾት መምረጥ አልተቻለም፡ $e';
      });
    }
  }

  Future<void> _submitReceipt() async {
    if (!_formKey.currentState!.validate()) return;

    if (_txRefController.text.trim().isEmpty && _selectedImageBytes == null) {
      setState(() {
        _errorMessage = widget.languageCode == 'am'
            ? 'እባክዎ የግብይት ቁጥር (Transaction Ref) ወይም የስክሪንሾት ፎቶ ያያይዙ'
            : 'Please enter transaction reference or attach a screenshot image';
      });
      return;
    }

    setState(() {
      _isUploading = true;
      _errorMessage = null;
    });

    final phone = _phoneController.text.trim();
    final name = _nameController.text.trim();
    final txRef = _txRefController.text.trim().toUpperCase();
    final amount = double.tryParse(_amountController.text.trim()) ?? 350.0;

    final success = await PaymentReceiptService.submitPaymentReceipt(
      userPhone: phone,
      studentName: name.isNotEmpty ? name : 'Student',
      grade: _selectedGrade,
      packageType: _selectedPackage,
      paymentMethod: _paymentMethod,
      transactionRef: txRef.isNotEmpty ? txRef : 'TXN_${DateTime.now().millisecondsSinceEpoch}',
      amountPaid: amount,
      imageBytes: _selectedImageBytes,
      fileExtension: _selectedFileName?.split('.').last ?? 'jpg',
    );

    if (!mounted) return;
    setState(() => _isUploading = false);

    if (success) {
      Navigator.pop(context, true);
      _showSuccessDialog();
    } else {
      setState(() {
        _errorMessage = widget.languageCode == 'am'
            ? 'ደረሰኝ መላክ አልተቻለም። እባክዎ ኢንተርኔትዎን አረጋግጠው እንደገና ይሞክሩ።'
            : 'Failed to submit receipt. Please check your connection and retry.';
      });
    }
  }

  void _showSuccessDialog() {
    final bool isAm = widget.languageCode == 'am';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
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
              child: const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 48),
            ),
            const SizedBox(height: 16),
            Text(
              isAm ? 'ደረሰኝዎ በተሳካ ሁኔታ ተልኳል!' : 'Receipt Submitted Successfully!',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: widget.isDarkMode ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isAm
                  ? 'የላኩት የክፍያ ስክሪንሾት እና የግብይት ቁጥር በዳታቤዝ ውስጥ ተመዝግቧል። አድሚኑ በጥቂት ደቂቃዎች ውስጥ አረጋግጦ አካውንትዎን ያሻሽልልዎታል።'
                  : 'Your payment receipt and transaction code have been logged in the database. The admin will verify and activate your courses shortly.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: widget.isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(isAm ? 'እሺ (OK)' : 'OK', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label: $text ተገልብጧል (Copied)'),
        backgroundColor: const Color(0xFF10B981),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';
    final Color bgColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    return Dialog(
      backgroundColor: bgColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E60D5).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.receipt_long_rounded, color: Color(0xFF1E60D5), size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAm ? 'የክፍያ ስክሪንሾት መላኪያ' : 'Submit Payment Receipt',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                            ),
                          ),
                          Text(
                            isAm ? 'ደረሰኝዎን በመላክ አካውንትዎን ያሻሽሉ' : 'Upload screenshot for instant unlock',
                            style: TextStyle(fontSize: 11, color: subColor),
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

                const SizedBox(height: 16),

                // Error Message if any
                if (_errorMessage != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(color: Colors.redAccent, fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  ),

                // 1. Account Details to Pay (Telebirr & CBE)
                Text(
                  isAm ? '1. የክፍያ አካውንቶች (ቴሌብር እና ንግድ ባንክ)' : '1. Payment Accounts',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: textColor),
                ),
                const SizedBox(height: 8),

                // Method Selector: Telebirr / CBE
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _paymentMethod = 'telebirr'),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                          decoration: BoxDecoration(
                            color: _paymentMethod == 'telebirr'
                                ? const Color(0xFF0284C7).withValues(alpha: 0.15)
                                : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC)),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _paymentMethod == 'telebirr'
                                  ? const Color(0xFF0284C7)
                                  : borderColor,
                              width: _paymentMethod == 'telebirr' ? 1.6 : 1.0,
                            ),
                          ),
                          child: Column(
                            children: [
                              const Icon(Icons.phone_android_rounded, color: Color(0xFF0284C7), size: 20),
                              const SizedBox(height: 4),
                              const Text('Telebirr (ቴሌብር)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5)),
                              Text(telebirrPhone, style: TextStyle(fontSize: 11, color: subColor, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _paymentMethod = 'cbe'),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                          decoration: BoxDecoration(
                            color: _paymentMethod == 'cbe'
                                ? const Color(0xFF8B5CF6).withValues(alpha: 0.15)
                                : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC)),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _paymentMethod == 'cbe'
                                  ? const Color(0xFF8B5CF6)
                                  : borderColor,
                              width: _paymentMethod == 'cbe' ? 1.6 : 1.0,
                            ),
                          ),
                          child: Column(
                            children: [
                              const Icon(Icons.account_balance_rounded, color: Color(0xFF8B5CF6), size: 20),
                              const SizedBox(height: 4),
                              const Text('CBE (ንግድ ባንክ)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5)),
                              Text(cbeAccount, style: TextStyle(fontSize: 10.5, color: subColor, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Quick Copy Box
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _paymentMethod == 'telebirr'
                            ? '$telebirrPhone ($telebirrName)'
                            : '$cbeAccount ($cbeName)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _paymentMethod == 'telebirr' ? const Color(0xFF0284C7) : const Color(0xFF8B5CF6),
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          if (_paymentMethod == 'telebirr') {
                            _copyToClipboard(telebirrPhone, 'Telebirr');
                          } else {
                            _copyToClipboard(cbeAccount, 'CBE Account');
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.copy_rounded, size: 12, color: Color(0xFF10B981)),
                              const SizedBox(width: 4),
                              Text(
                                isAm ? 'ኮፒ' : 'Copy',
                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF10B981)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 2. Screenshot Upload Box
                Text(
                  isAm ? '2. የስክሪንሾት ፎቶ ያያይዙ (Attach Screenshot)' : '2. Attach Receipt Screenshot',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: textColor),
                ),
                const SizedBox(height: 8),

                InkWell(
                  onTap: () => _pickImage(ImageSource.gallery),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: double.infinity,
                    height: 110,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _selectedImageBytes != null ? const Color(0xFF10B981) : borderColor,
                        width: _selectedImageBytes != null ? 1.8 : 1.0,
                      ),
                    ),
                    child: _selectedImageBytes != null
                        ? Row(
                            children: [
                              ClipRRect(
                                borderRadius: const BorderRadius.horizontal(left: Radius.circular(13)),
                                child: Image.memory(
                                  _selectedImageBytes!,
                                  width: 100,
                                  height: 110,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 16),
                                        SizedBox(width: 4),
                                        Text('ደረሰኝ ተመርጧል', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF10B981))),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _selectedFileName ?? 'screenshot.jpg',
                                      style: TextStyle(fontSize: 11, color: subColor),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 6),
                                    InkWell(
                                      onTap: () => setState(() {
                                        _selectedImageBytes = null;
                                        _selectedFileName = null;
                                      }),
                                      child: const Text('አስወግድ (Remove)', style: TextStyle(fontSize: 10.5, color: Colors.redAccent, fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_photo_alternate_rounded, size: 32, color: const Color(0xFF1E60D5).withValues(alpha: 0.8)),
                              const SizedBox(height: 6),
                              Text(
                                isAm ? 'የክፍያ ስክሪንሾት እዚህ ይጫኑ' : 'Tap to upload payment screenshot',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAm ? 'ከጋለሪ (Gallery) ወይም ካሜራ' : 'JPG, PNG receipts supported',
                                style: TextStyle(fontSize: 10, color: subColor),
                              ),
                            ],
                          ),
                  ),
                ),

                const SizedBox(height: 14),

                // 3. Transaction Reference Code
                Text(
                  isAm ? '3. የግብይት ቁጥር / Transaction Reference' : '3. Transaction Reference',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: textColor),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _txRefController,
                  textCapitalization: TextCapitalization.characters,
                  style: TextStyle(color: textColor, fontSize: 13, fontWeight: FontWeight.w700),
                  decoration: InputDecoration(
                    hintText: 'ለምሳሌ፡ FT24098... ወይም TXN109...',
                    hintStyle: TextStyle(color: subColor.withValues(alpha: 0.6), fontSize: 11.5),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: borderColor)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    prefixIcon: const Icon(Icons.confirmation_number_rounded, size: 18, color: Color(0xFF1E60D5)),
                  ),
                ),

                const SizedBox(height: 14),

                // 4. Student Phone & Name
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isAm ? 'የተማሪ ስልክ ቁጥር' : 'Phone Number', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: textColor)),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            style: TextStyle(color: textColor, fontSize: 12.5),
                            validator: (val) => val == null || val.trim().length < 9 ? (isAm ? 'ስልክ ያስገቡ' : 'Required') : null,
                            decoration: InputDecoration(
                              hintText: '09...',
                              filled: true,
                              fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: borderColor)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isAm ? 'ክፍል (Grade)' : 'Grade', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: textColor)),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<int>(
                            value: _selectedGrade,
                            dropdownColor: bgColor,
                            style: TextStyle(color: textColor, fontSize: 12.5, fontWeight: FontWeight.w700),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: borderColor)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            items: const [
                              DropdownMenuItem(value: 9, child: Text('Grade 9')),
                              DropdownMenuItem(value: 10, child: Text('Grade 10')),
                              DropdownMenuItem(value: 11, child: Text('Grade 11')),
                              DropdownMenuItem(value: 12, child: Text('Grade 12')),
                            ],
                            onChanged: (val) => setState(() => _selectedGrade = val ?? 9),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Submit Button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _isUploading ? null : _submitReceipt,
                    icon: _isUploading
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.send_rounded, size: 18),
                    label: Text(
                      _isUploading
                          ? (isAm ? 'ደረሰኝ በመላክ ላይ...' : 'Submitting Receipt...')
                          : (isAm ? 'ደረሰኝ ላክ (Submit Payment)' : 'Submit Payment Receipt'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E60D5),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
