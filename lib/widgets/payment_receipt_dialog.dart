import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/payment_receipt_service.dart';

/// Interactive Payment Receipt Submission & Verification Status Dialog
/// Allows students to upload payment screenshots, input transaction codes,
/// copy Telebirr/CBE account numbers, track 'pending', 'approved', 'rejected' statuses,
/// and strictly requires successful database insertion before declaring success!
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

class _PaymentReceiptDialogState extends State<PaymentReceiptDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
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

  List<PaymentSubmissionModel> _mySubmissions = [];
  bool _isLoadingHistory = false;

  static const String telebirrPhone = '0992480372';
  static const String telebirrName = 'Ethio Concept Center';
  static const String cbeAccount = '1000589234821';
  static const String cbeName = 'Ethio Concept Center';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _selectedGrade = widget.defaultGrade;
    _selectedPackage = widget.defaultPackage ?? 'All Subjects Premium Package';
    _loadSavedUserData();
    _loadStudentHistory();
  }

  Future<void> _loadSavedUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString('student_phone') ??
        prefs.getString('registered_phone') ??
        prefs.getString('user_phoneNumber') ??
        '';
    final name = prefs.getString('student_full_name') ??
        prefs.getString('student_name') ??
        prefs.getString('user_fullName') ??
        '';
    if (mounted) {
      setState(() {
        if (phone.isNotEmpty) _phoneController.text = phone;
        if (name.isNotEmpty) _nameController.text = name;
      });
    }
  }

  Future<void> _loadStudentHistory() async {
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

    if (_selectedImageBytes == null) {
      setState(() {
        _errorMessage = widget.languageCode == 'am'
            ? 'እባክዎ የክፍያ ስክሪንሾት ፎቶ ይጫኑ (Upload screenshot)'
            : 'Please upload a payment screenshot image';
      });
      return;
    }

    setState(() {
      _isUploading = true;
      _errorMessage = null;
    });

    final phone = _phoneController.text.trim();
    final name = _nameController.text.trim();
    final txRef = _txRefController.text.trim();
    final amount = double.tryParse(_amountController.text.trim()) ?? 350.0;

    // Call service that STRICTLY enforces database insertion
    final result = await PaymentReceiptService.submitPaymentReceipt(
      userPhone: phone,
      studentName: name.isNotEmpty ? name : 'Student ($phone)',
      grade: _selectedGrade,
      packageType: _selectedPackage,
      paymentMethod: _paymentMethod,
      transactionRef: txRef.isNotEmpty ? txRef : 'SCREENSHOT_${DateTime.now().millisecondsSinceEpoch}',
      amountPaid: amount,
      imageBytes: _selectedImageBytes,
      fileExtension: _selectedFileName?.split('.').last ?? 'jpg',
    );

    if (!mounted) return;
    setState(() => _isUploading = false);

    // CRITICAL: ወደ data base ሳይገባ successful አይባልም!
    if (result.success && result.submission != null) {
      _showSuccessDialog(result.submission!);
      _loadStudentHistory();
      _tabController.animateTo(1); // switch to history tab
    } else {
      setState(() {
        _errorMessage = result.message;
      });
    }
  }

  void _showSuccessDialog(PaymentSubmissionModel submission) {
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
              isAm ? 'ደረሰኝዎ በዳታቤዝ ተመዝግቧል!' : 'Logged in Database Successfully!',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: widget.isDarkMode ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.hourglass_top_rounded, color: Color(0xFFF59E0B), size: 14),
                  const SizedBox(width: 4),
                  Text(
                    isAm ? 'ሁኔታ፡ በመጠባበቅ ላይ (PENDING)' : 'Status: PENDING',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFD97706)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isAm
                  ? 'የላኩት የክፍያ ስክሪንሾት በትክክል ወደ Supabase ዳታቤዝ ገብቷል። አድሚኑ በጥቂት ደቂቃዎች ውስጥ አረጋግጦ (Approved) ያደርግልዎታል።'
                  : 'Your payment receipt was verified and written to the database. The admin will review and approve your submission shortly.',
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
                  backgroundColor: const Color(0xFF2563EB),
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
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 720),
        child: Column(
          children: [
            // Header with Close Button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.receipt_long_rounded, color: Color(0xFF2563EB), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAm ? 'የክፍያ ደረሰኝ ማረጋገጫ' : 'Payment Verification',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                          ),
                        ),
                        Text(
                          isAm ? 'ስክሪንሾት ይጫኑ • ዳታቤዝ ይገባል' : 'Upload screenshot to database',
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
            ),

            // Tab Bar: 1. Submit Receipt, 2. My Submissions & Status
            TabBar(
              controller: _tabController,
              labelColor: const Color(0xFF2563EB),
              unselectedLabelColor: subColor,
              indicatorColor: const Color(0xFF2563EB),
              indicatorWeight: 3,
              labelStyle: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w800),
              unselectedLabelStyle: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w600),
              tabs: [
                Tab(text: isAm ? '📤 ደረሰኝ ላክ' : '📤 Upload Receipt'),
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(isAm ? '📜 የኔ ሁኔታ' : '📜 My Status'),
                      if (_mySubmissions.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_mySubmissions.length}',
                            style: const TextStyle(fontSize: 9.5, color: Colors.white, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),

            const Divider(height: 1),

            // Tab View
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: Submit Form
                  _buildUploadForm(isDark, isAm, textColor, subColor, borderColor),

                  // Tab 2: My Submissions List with Pending / Approved / Rejected Badges
                  _buildHistoryView(isDark, isAm, textColor, subColor, borderColor),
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
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Error Banner if Database Insert Failed
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Color(0xFFDC2626), fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),

            // Payment Account Selection (Telebirr / CBE)
            Text(
              isAm ? '1. ክፍያ የሚፈጽሙበትን አካውንት ይምረጡ' : '1. Select Account & Transfer',
              style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w800, color: textColor),
            ),
            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _paymentMethod = 'telebirr'),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _paymentMethod == 'telebirr'
                            ? const Color(0xFF0284C7).withValues(alpha: 0.15)
                            : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC)),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _paymentMethod == 'telebirr' ? const Color(0xFF0284C7) : borderColor,
                          width: _paymentMethod == 'telebirr' ? 1.8 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _paymentMethod == 'telebirr' ? Icons.radio_button_checked : Icons.radio_button_off,
                            color: const Color(0xFF0284C7),
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          const Text('Telebirr (ቴሌብር)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5)),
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
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _paymentMethod == 'cbe'
                            ? const Color(0xFF8B5CF6).withValues(alpha: 0.15)
                            : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC)),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _paymentMethod == 'cbe' ? const Color(0xFF8B5CF6) : borderColor,
                          width: _paymentMethod == 'cbe' ? 1.8 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _paymentMethod == 'cbe' ? Icons.radio_button_checked : Icons.radio_button_off,
                            color: const Color(0xFF8B5CF6),
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          const Text('CBE (ንግድ ባንክ)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Account Number Copy Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _paymentMethod == 'telebirr' ? 'Telebirr: $telebirrPhone' : 'CBE Account: $cbeAccount',
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          color: _paymentMethod == 'telebirr' ? const Color(0xFF0284C7) : const Color(0xFF8B5CF6),
                        ),
                      ),
                      Text(
                        _paymentMethod == 'telebirr' ? telebirrName : cbeName,
                        style: TextStyle(fontSize: 10.5, color: subColor),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 14),
                    label: Text(isAm ? 'ቅዳ' : 'Copy', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                    onPressed: () {
                      if (_paymentMethod == 'telebirr') {
                        _copyToClipboard(telebirrPhone, 'Telebirr');
                      } else {
                        _copyToClipboard(cbeAccount, 'CBE Account');
                      }
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Screenshot Upload Section
            Text(
              isAm ? '2. የክፍያ ስክሪንሾት (Screenshot) ይጫኑ *' : '2. Upload Payment Screenshot *',
              style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w800, color: textColor),
            ),
            const SizedBox(height: 8),

            InkWell(
              onTap: () => _showImageSourcePicker(),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _selectedImageBytes != null ? const Color(0xFF10B981) : const Color(0xFF2563EB).withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                ),
                child: _selectedImageBytes != null
                    ? Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              _selectedImageBytes!,
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedFileName ?? 'screenshot.jpg',
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: textColor),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'ስክሪንሾት ተመርጧል (Tap to change)',
                                  style: TextStyle(color: Color(0xFF10B981), fontSize: 10.5, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 22),
                        ],
                      )
                    : Column(
                        children: [
                          const Icon(Icons.add_photo_alternate_rounded, color: Color(0xFF2563EB), size: 36),
                          const SizedBox(height: 8),
                          Text(
                            isAm ? 'የክፍያ ስክሪንሾት እዚህ ይጫኑ' : 'Tap to upload screenshot',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: textColor,
                            ),
                          ),
                          Text(
                            isAm ? 'ከጋለሪ (Gallery) ወይም ካሜራ' : 'From Gallery or Camera (JPG, PNG)',
                            style: TextStyle(fontSize: 10.5, color: subColor),
                          ),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 16),

            // Form Inputs (Phone & Student Name)
            Text(
              isAm ? '3. የተማሪ መረጃ' : '3. Student Information',
              style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w800, color: textColor),
            ),
            const SizedBox(height: 8),

            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              style: TextStyle(fontSize: 13, color: textColor),
              decoration: InputDecoration(
                labelText: isAm ? 'ስልክ ቁጥር (የተከፈለው ስልክ)' : 'Phone Number (Used for payment)',
                prefixIcon: const Icon(Icons.phone_rounded, size: 18),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
              validator: (v) => (v == null || v.trim().length < 9)
                  ? (isAm ? 'እባክዎ ትክክለኛ ስልክ ቁጥር ያስገቡ' : 'Valid phone required')
                  : null,
            ),
            const SizedBox(height: 10),

            TextFormField(
              controller: _nameController,
              style: TextStyle(fontSize: 13, color: textColor),
              decoration: InputDecoration(
                labelText: isAm ? 'የተማሪ ሙሉ ስም' : 'Student Full Name',
                prefixIcon: const Icon(Icons.person_rounded, size: 18),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
            ),
            const SizedBox(height: 10),

            TextFormField(
              controller: _txRefController,
              style: TextStyle(fontSize: 13, color: textColor),
              decoration: InputDecoration(
                labelText: isAm ? 'የትራንዛክሽን ቁጥር (Transaction Code / Ref)' : 'Transaction Code / Ref (Optional)',
                prefixIcon: const Icon(Icons.tag_rounded, size: 18),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
            ),

            const SizedBox(height: 20),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isUploading ? null : _submitReceipt,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                ),
                child: _isUploading
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
                          SizedBox(width: 10),
                          Text('ወደ ዳታቤዝ በመመዝገብ ላይ...', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                        ],
                      )
                    : Text(
                        isAm ? 'ደረሰኙን ወደ ዳታቤዝ ላክ 🚀' : 'Submit Receipt to Database 🚀',
                        style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w900, fontSize: 14),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// History Tab showing Pending, Approved, and Rejected Submissions
  Widget _buildHistoryView(
    bool isDark,
    bool isAm,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    if (_isLoadingHistory) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF2563EB)));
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
                isAm ? 'እስካሁን የተላከ ደረሰኝ የለም' : 'No submitted receipts yet',
                style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, fontSize: 14, color: textColor),
              ),
              const SizedBox(height: 4),
              Text(
                isAm ? 'ደረሰኝዎን በመጀመሪያው ታብ ላይ መላክ ይችላሉ' : 'You can submit your screenshot in the first tab',
                style: TextStyle(fontSize: 12, color: subColor),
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
          final isPending = item.status == 'pending';
          final isApproved = item.status == 'approved';
          final isRejected = item.status == 'rejected';

          Color statusColor = const Color(0xFFF59E0B);
          String statusAm = 'በመጠባበቅ ላይ ⏳';
          String statusEn = 'Pending ⏳';

          if (isApproved) {
            statusColor = const Color(0xFF10B981);
            statusAm = 'የተፈቀደ/አክቲቭ ✅';
            statusEn = 'Approved ✅';
          } else if (isRejected) {
            statusColor = const Color(0xFFEF4444);
            statusAm = 'ውድቅ ተደርጓል ❌';
            statusEn = 'Rejected ❌';
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isApproved
                    ? const Color(0xFF10B981).withValues(alpha: 0.4)
                    : (isRejected ? const Color(0xFFEF4444).withValues(alpha: 0.4) : borderColor),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${item.amountPaid.toStringAsFixed(0)} ETB • ${item.paymentMethod.toUpperCase()}',
                      style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w900, fontSize: 13, color: textColor),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        isAm ? statusAm : statusEn,
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: statusColor),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${isAm ? 'ጥቅል' : 'Package'}: ${item.packageType} (Grade ${item.grade})',
                  style: TextStyle(fontSize: 11.5, color: subColor),
                ),
                Text(
                  '${isAm ? 'ትራንዛክሽን' : 'TxRef'}: ${item.transactionRef}',
                  style: TextStyle(fontSize: 11, fontFamily: 'monospace', color: subColor),
                ),
                if (item.adminNotes != null && item.adminNotes!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isApproved
                          ? const Color(0xFF10B981).withValues(alpha: 0.1)
                          : const Color(0xFFEF4444).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${isAm ? 'የአድሚን ምላሽ' : 'Admin Note'}: ${item.adminNotes}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isApproved ? const Color(0xFF059669) : const Color(0xFFDC2626),
                      ),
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: Color(0xFF2563EB)),
              title: const Text('ከጋለሪ ምረጥ (Gallery)', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: Color(0xFF10B981)),
              title: const Text('በካሜራ አንሳ (Camera)', style: TextStyle(fontWeight: FontWeight.w700)),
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
