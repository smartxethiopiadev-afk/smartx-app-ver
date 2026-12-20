import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/credential_auth_service.dart';
import '../services/subscription_service.dart';
import '../widgets/friendly_error_card.dart';
import 'login_student_screen.dart';

class RegisterStudentScreen extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int? initialGrade;
  final VoidCallback? onSuccess;

  const RegisterStudentScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.initialGrade,
    this.onSuccess,
  });

  @override
  State<RegisterStudentScreen> createState() => _RegisterStudentScreenState();
}

class _RegisterStudentScreenState extends State<RegisterStudentScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _areaController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String? _selectedRegion;
  late int _selectedGrade;
  String _selectedStream = 'Natural';

  int _currentStep = 0; // 0..2 (3 easy steps)
  bool _goingForward = true;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  String? _errorMessage;
  ErrorCategory? _errorCategory;

  static const int _totalSteps = 3;

  static const List<String> _ethiopianRegions = [
    'Addis Ababa (አዲስ አበባ)',
    'Oromia (ኦሮሚያ)',
    'Amhara (አማራ)',
    'Tigray (ትግራይ)',
    'Sidama (ሲዳማ)',
    'Central Ethiopia (ማዕከላዊ ኢትዮጵያ)',
    'South Ethiopia (ደቡብ ኢትዮጵያ)',
    'South West Ethiopia (ደቡብ ምዕራብ ኢትዮጵያ)',
    'Somali (ሶማሌ)',
    'Afar (አፋር)',
    'Benishangul-Gumuz (ቤኒሻንጉል ጉሙዝ)',
    'Gambela (ጋምቤላ)',
    'Harari (ሐረሪ)',
    'Dire Dawa (ድሬዳዋ)',
  ];

  @override
  void initState() {
    super.initState();
    _selectedGrade = (widget.initialGrade != null &&
            [9, 10, 11, 12].contains(widget.initialGrade))
        ? widget.initialGrade!
        : 9;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _areaController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  static ErrorCategory _categoryForStatus(CredentialAuthStatus status) {
    switch (status) {
      case CredentialAuthStatus.networkError:
        return ErrorCategory.network;
      case CredentialAuthStatus.serverError:
        return ErrorCategory.serverError;
      case CredentialAuthStatus.alreadyRegistered:
        return ErrorCategory.alreadyRegistered;
      case CredentialAuthStatus.rateLimited:
        return ErrorCategory.rateLimited;
      case CredentialAuthStatus.validationError:
        return ErrorCategory.validation;
      case CredentialAuthStatus.invalidCredentials:
        return ErrorCategory.invalidCredentials;
      case CredentialAuthStatus.accountNotFound:
        return ErrorCategory.accountNotFound;
      case CredentialAuthStatus.inactiveAccount:
        return ErrorCategory.inactiveAccount;
      case CredentialAuthStatus.alreadyActiveOnOtherDevice:
      case CredentialAuthStatus.sessionSuperseded:
        return ErrorCategory.deviceMismatch;
      case CredentialAuthStatus.success:
        return ErrorCategory.general;
    }
  }

  void _goBackStep() {
    if (_isLoading) return;
    if (_currentStep > 0) {
      FocusScope.of(context).unfocus();
      setState(() {
        _goingForward = false;
        _currentStep--;
        _errorMessage = null;
        _errorCategory = null;
      });
    } else {
      Navigator.of(context).pop(false);
    }
  }

  void _goNextStep() {
    if (_isLoading) return;
    setState(() {
      _errorMessage = null;
      _errorCategory = null;
    });

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    if (_currentStep < _totalSteps - 1) {
      setState(() {
        _goingForward = true;
        _currentStep++;
      });
    } else {
      _handleRegister();
    }
  }

  Future<void> _goToLogin() async {
    final phone = _phoneController.text.trim();
    final loggedIn = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => LoginStudentScreen(
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          initialGrade: widget.initialGrade,
          initialPhone: phone.isNotEmpty ? phone : null,
          onSuccess: widget.onSuccess,
        ),
      ),
    );
    if (mounted && loggedIn == true) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _handleRegister() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final pass = _passwordController.text.trim();
    final confirmPass = _confirmPasswordController.text.trim();

    if (pass != confirmPass) {
      setState(() {
        _errorCategory = ErrorCategory.validation;
        _errorMessage = widget.languageCode == 'am'
            ? 'የይለፍ ቃሎቹ አይመሳሰሉም። እባክዎ ደግመው ያረጋግጡ።'
            : 'Passwords do not match. Please verify.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _errorCategory = null;
    });

    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final location = '$_selectedRegion - ${_areaController.text.trim()}';

    try {
      final result = await CredentialAuthService.registerStudent(
        fullName: name,
        phoneNumber: phone,
        password: pass,
        grade: _selectedGrade,
        stream: _selectedGrade >= 11 ? _selectedStream : null,
        location: location,
        languageCode: widget.languageCode,
      );

      if (!mounted) return;

      if (result.isSuccess) {
        setState(() => _isLoading = false);

        final messenger = ScaffoldMessenger.of(context);
        final navigator = Navigator.of(context);

        messenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.languageCode == 'am'
                        ? 'ምዝገባዎ ተሳክቷል! መለያዎ በንቃት ተከፍቷል።'
                        : 'Registration successful! Your student session is now active.',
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
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            duration: const Duration(seconds: 4),
          ),
        );

        widget.onSuccess?.call();
        navigator.pop(true);
      } else {
        setState(() {
          _isLoading = false;
          _errorCategory = _categoryForStatus(result.status);
          _errorMessage = result.message ??
              (widget.languageCode == 'am'
                  ? 'ምዝገባው አልተሳካም። እባክዎ መረጃዎን አረጋግጠው እንደገና ይሞክሩ።'
                  : 'Registration failed. Please check your details and try again.');
        });
      }
    } catch (e) {
      debugPrint('[RegisterStudentScreen] unexpected error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorCategory = ErrorCategory.serverError;
          _errorMessage = widget.languageCode == 'am'
              ? 'ምዝገባውን በማጠናቀቅ ላይ ያልተጠበቀ የአገልግሎት ችግር አጋጥሟል። እባክዎ እንደገና ይሞክሩ።'
              : 'An unexpected service error occurred while creating your account. Please try again.';
        });
      }
    }
  }
  static const String _supportUser = '@Ethioconcept_centerteam';
  static const String _supportUrl = 'https://t.me/Ethioconcept_centerteam';

  Future<void> _openSupportTelegram() async {
    bool ok = false;
    try {
      ok = await launchUrl(Uri.parse(_supportUrl),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      await Clipboard.setData(const ClipboardData(text: _supportUser));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.languageCode == 'am'
              ? 'የቴሌግራም አድራሻ ተቀድቷል: $_supportUser'
              : 'Telegram username copied: $_supportUser'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ---------------------------------------------------------------- texts
  String _stepTitle(int step, bool isAm) {
    switch (step) {
      case 0:
        return isAm ? 'ስምዎን እና ስልክዎን ያስገቡ' : 'Your name & phone';
      case 1:
        return isAm ? 'ክፍል እና አካባቢ' : 'Grade & location';
      default:
        return isAm ? 'የይለፍ ቃል ይፍጠሩ' : 'Create your password';
    }
  }

  String _stepSubtitle(int step, bool isAm) {
    switch (step) {
      case 0:
        return isAm
            ? 'ትክክለኛ ስምዎን እና ንቁ ስልክ ቁጥርዎን ያስገቡ።'
            : 'Use your real name and an active phone number.';
      case 1:
        return isAm
            ? 'የትምህርት ክፍልዎን እና የሚኖሩበትን አካባቢ ይምረጡ።'
            : 'Pick your grade and where you live.';
      default:
        return isAm
            ? 'የሚያስታውሱት የይለፍ ቃል (ቢያንስ 4 ፊደል/ቁጥር) ያስገቡ።'
            : 'Choose a password you will remember (min 4 characters).';
    }
  }

  IconData _stepIcon(int step) {
    switch (step) {
      case 0:
        return Icons.badge_rounded;
      case 1:
        return Icons.school_rounded;
      default:
        return Icons.lock_rounded;
    }
  }

  // --------------------------------------------------------------- styling
  static const Color _brand = Color(0xFF0284C7);
  static const Color _brandLight = Color(0xFF00BFFF);

  InputDecoration _deco({
    required String hint,
    required IconData icon,
    required Color fieldBg,
    required Color borderColor,
    required Color subColor,
    Widget? suffix,
  }) {
    OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: c, width: w),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle:
          TextStyle(color: subColor.withValues(alpha: 0.75), fontSize: 14.5),
      prefixIcon: Icon(icon, color: _brand, size: 22),
      suffixIcon: suffix,
      filled: true,
      fillColor: fieldBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 17),
      border: b(borderColor),
      enabledBorder: b(borderColor),
      focusedBorder: b(_brand, 1.8),
      errorBorder: b(const Color(0xFFEF4444)),
      focusedErrorBorder: b(const Color(0xFFEF4444), 1.8),
    );
  }

  Widget _label(String t, Color c) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 2),
        child: Text(
          t,
          style: GoogleFonts.notoSansEthiopic(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: c,
          ),
        ),
      );

  TextStyle _inputStyle(Color c) =>
      TextStyle(color: c, fontSize: 16, fontWeight: FontWeight.w700);

  Widget _choiceTile({
    required String text,
    required bool selected,
    required VoidCallback onTap,
    required Color fieldBg,
    required Color borderColor,
    required Color textColor,
    IconData? icon,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(colors: [_brand, _brandLight])
              : null,
          color: selected ? null : fieldBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? _brand : borderColor,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19, color: selected ? Colors.white : _brand),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.notoSansEthiopic(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  color: selected ? Colors.white : textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- steps
  Widget _stepBody({
    required bool isDark,
    required bool isAm,
    required Color cardBg,
    required Color fieldBg,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
  }) {
    switch (_currentStep) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label(isAm ? 'ሙሉ ስም' : 'Full Name', textColor),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: _inputStyle(textColor),
              decoration: _deco(
                hint: isAm ? 'ምሳሌ፦ አበባው ታደሰ' : 'e.g. Abebaw Tadesse',
                icon: Icons.badge_outlined,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
              ),
              validator: (v) => (v == null || v.trim().length < 2)
                  ? (isAm
                      ? 'እባክዎ ሙሉ ስምዎን ያስገቡ'
                      : 'Please enter your full name')
                  : null,
            ),
            const SizedBox(height: 18),
            _label(isAm ? 'ስልክ ቁጥር' : 'Phone Number', textColor),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _goNextStep(),
              style: _inputStyle(textColor),
              decoration: _deco(
                hint: isAm ? '09... ወይም 07...' : '09... or 07...',
                icon: Icons.phone_android_rounded,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
              ),
              validator: (v) {
                final clean =
                    SubscriptionService.sanitizeEthiopianPhone(v ?? '');
                return clean.length < 9
                    ? (isAm
                        ? 'ትክክለኛ የኢትዮጵያ ስልክ ቁጥር ያስገቡ'
                        : 'Invalid Ethiopian phone number')
                    : null;
              },
            ),
          ],
        );

      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label(isAm ? 'የትምህርት ክፍል' : 'Grade', textColor),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.25,
              children: [9, 10, 11, 12]
                  .map((g) => _choiceTile(
                        text: '$g',
                        selected: _selectedGrade == g,
                        onTap: () => setState(() => _selectedGrade = g),
                        fieldBg: fieldBg,
                        borderColor: borderColor,
                        textColor: textColor,
                      ))
                  .toList(),
            ),
            if (_selectedGrade >= 11) ...[
              const SizedBox(height: 16),
              _label(isAm ? 'የትምህርት ዘርፍ' : 'Stream', textColor),
              Row(
                children: [
                  Expanded(
                    child: _choiceTile(
                      text: isAm ? 'ተፈጥሮ' : 'Natural',
                      icon: Icons.science_rounded,
                      selected: _selectedStream == 'Natural',
                      onTap: () => setState(() => _selectedStream = 'Natural'),
                      fieldBg: fieldBg,
                      borderColor: borderColor,
                      textColor: textColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _choiceTile(
                      text: isAm ? 'ማህበራዊ' : 'Social',
                      icon: Icons.public_rounded,
                      selected: _selectedStream == 'Social',
                      onTap: () => setState(() => _selectedStream = 'Social'),
                      fieldBg: fieldBg,
                      borderColor: borderColor,
                      textColor: textColor,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            _label(isAm ? 'ክልል' : 'Region', textColor),
            DropdownButtonFormField<String>(
              initialValue: _selectedRegion,
              dropdownColor: cardBg,
              isExpanded: true,
              style: _inputStyle(textColor).copyWith(fontSize: 14.5),
              decoration: _deco(
                hint: isAm ? 'ክልልዎን ይምረጡ' : 'Select your region',
                icon: Icons.map_outlined,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
              ),
              items: _ethiopianRegions
                  .map((r) => DropdownMenuItem<String>(
                        value: r,
                        child: Text(r, overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _selectedRegion = v),
              validator: (v) => (v == null || v.isEmpty)
                  ? (isAm ? 'እባክዎ ክልል ይምረጡ' : 'Please select your region')
                  : null,
            ),
            const SizedBox(height: 14),
            _label(isAm ? 'ከተማ / ክፍለ ከተማ / ወረዳ' : 'City / Sub-city / Woreda',
                textColor),
            TextFormField(
              controller: _areaController,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _goNextStep(),
              style: _inputStyle(textColor).copyWith(fontSize: 15),
              decoration: _deco(
                hint: isAm ? 'ምሳሌ፦ ቦሌ፣ ወረዳ 03' : 'e.g. Bole, Woreda 03',
                icon: Icons.location_on_outlined,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
              ),
              validator: (v) => (v == null || v.trim().length < 3)
                  ? (isAm
                      ? 'እባክዎ አካባቢዎን ያስገቡ'
                      : 'Please enter your city/area')
                  : null,
            ),
          ],
        );

      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label(isAm ? 'የይለፍ ቃል' : 'Password', textColor),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.next,
              style: _inputStyle(textColor),
              decoration: _deco(
                hint: isAm ? 'ቢያንስ 4 ፊደላት ወይም ቁጥሮች' : 'At least 4 characters',
                icon: Icons.lock_outline_rounded,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
                suffix: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: subColor,
                    size: 21,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: (v) => (v == null || v.trim().length < 4)
                  ? (isAm
                      ? 'የይለፍ ቃል ቢያንስ 4 ፊደላት ይሁን'
                      : 'Password must be at least 4 characters')
                  : null,
            ),
            const SizedBox(height: 18),
            _label(isAm ? 'የይለፍ ቃል ያረጋግጡ' : 'Confirm Password', textColor),
            TextFormField(
              controller: _confirmPasswordController,
              obscureText: _obscureConfirmPassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) {
                if (!_isLoading) _goNextStep();
              },
              style: _inputStyle(textColor),
              decoration: _deco(
                hint: isAm ? 'የይለፍ ቃሉን ደግመው ያስገቡ' : 'Re-enter your password',
                icon: Icons.lock_reset_rounded,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
                suffix: IconButton(
                  icon: Icon(
                    _obscureConfirmPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: subColor,
                    size: 21,
                  ),
                  onPressed: () => setState(
                      () => _obscureConfirmPassword = !_obscureConfirmPassword),
                ),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return isAm
                      ? 'እባክዎ የይለፍ ቃሉን ደግመው ያስገቡ'
                      : 'Please re-enter password';
                }
                if (v.trim() != _passwordController.text.trim()) {
                  return isAm ? 'የይለፍ ቃሎቹ አይመሳሰሉም' : 'Passwords do not match';
                }
                return null;
              },
            ),
          ],
        );
    }
  }

  // ---------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';

    final Color bgTop =
        isDark ? const Color(0xFF0B2A3F) : const Color(0xFFC9EBFA);
    final Color bgBottom =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
    final Color cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color fieldBg =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    final bool isLast = _currentStep == _totalSteps - 1;
    final int percent = (((_currentStep + 1) / _totalSteps) * 100).round();

    return PopScope(
      canPop: _currentStep == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _currentStep > 0) _goBackStep();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: bgBottom,
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [bgTop, bgBottom, bgBottom],
              stops: const [0.0, 0.40, 1.0],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                // ---------- header ----------
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Material(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: _goBackStep,
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Icon(Icons.arrow_back_ios_new_rounded,
                                    size: 19, color: textColor),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAm ? 'የተማሪ ምዝገባ' : 'Student Registration',
                                  style: GoogleFonts.notoSansEthiopic(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: textColor,
                                  ),
                                ),
                                Text(
                                  isAm
                                      ? 'ደረጃ ${_currentStep + 1} ከ $_totalSteps'
                                      : 'Step ${_currentStep + 1} of $_totalSteps',
                                  style: GoogleFonts.notoSansEthiopic(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: _brand.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                  color: _brand.withValues(alpha: 0.35)),
                            ),
                            child: Text(
                              '$percent%',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: _brand,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: List.generate(_totalSteps, (i) {
                          return Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              height: 6,
                              margin: EdgeInsets.only(
                                  right: i == _totalSteps - 1 ? 0 : 8),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                gradient: i <= _currentStep
                                    ? const LinearGradient(
                                        colors: [_brand, _brandLight])
                                    : null,
                                color: i <= _currentStep
                                    ? null
                                    : borderColor,
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),

                // ---------- body (fills the whole middle) ----------
                Expanded(
                  child: Form(
                    key: _formKey,
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(22, 26, 22, 16),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: Offset(_goingForward ? 0.06 : -0.06, 0),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: Column(
                          key: ValueKey<int>(_currentStep),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 62,
                                  height: 62,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [_brand, _brandLight],
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: _brand.withValues(alpha: 0.30),
                                        blurRadius: 16,
                                        offset: const Offset(0, 8),
                                      ),
                                    ],
                                  ),
                                  child: Icon(_stepIcon(_currentStep),
                                      color: Colors.white, size: 30),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _stepTitle(_currentStep, isAm),
                                        style: GoogleFonts.notoSansEthiopic(
                                          fontSize: 21,
                                          height: 1.2,
                                          fontWeight: FontWeight.w900,
                                          color: textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _stepSubtitle(_currentStep, isAm),
                                        style: GoogleFonts.notoSansEthiopic(
                                          fontSize: 13,
                                          height: 1.4,
                                          color: subColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 26),
                            if (_errorMessage != null) ...[
                              FriendlyErrorCard(
                                errorMessage: _errorMessage!,
                                isDarkMode: isDark,
                                languageCode: widget.languageCode,
                                category: _errorCategory,
                                onRetry: (_errorCategory ==
                                            ErrorCategory.network ||
                                        _errorCategory ==
                                            ErrorCategory.serverError)
                                    ? _handleRegister
                                    : null,
                                actionLabel: _errorCategory ==
                                        ErrorCategory.alreadyRegistered
                                    ? (isAm ? 'ግባ (Sign in)' : 'Sign in instead')
                                    : null,
                                onAction: _errorCategory ==
                                        ErrorCategory.alreadyRegistered
                                    ? _goToLogin
                                    : null,
                                onDismiss: () => setState(() {
                                  _errorMessage = null;
                                  _errorCategory = null;
                                }),
                              ),
                              const SizedBox(height: 16),
                            ],
                            _stepBody(
                              isDark: isDark,
                              isAm: isAm,
                              cardBg: cardBg,
                              fieldBg: fieldBg,
                              textColor: textColor,
                              subColor: subColor,
                              borderColor: borderColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // ---------- pinned bottom actions ----------
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
                  decoration: BoxDecoration(
                    color: cardBg,
                    border: Border(top: BorderSide(color: borderColor)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 58,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [_brand, Color(0xFF0369A1)]),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: _brand.withValues(alpha: 0.30),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _goNextStep,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              disabledBackgroundColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.6, color: Colors.white),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        isLast
                                            ? (isAm ? 'መዝግብ' : 'Create Account')
                                            : (isAm ? 'ቀጥል' : 'Next'),
                                        style: GoogleFonts.notoSansEthiopic(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Icon(
                                        isLast
                                            ? Icons.check_circle_outline_rounded
                                            : Icons.arrow_forward_rounded,
                                        size: 22,
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton.icon(
                            onPressed: _isLoading ? null : _goToLogin,
                            icon: const Icon(Icons.login_rounded,
                                size: 18, color: _brand),
                            label: Text(
                              isAm ? 'ተመዝግበዋል? ይግቡ' : 'Already registered? Sign in',
                              style: GoogleFonts.notoSansEthiopic(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: _brand,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Telegram',
                            onPressed: _openSupportTelegram,
                            icon: const Icon(Icons.send_rounded,
                                size: 20, color: _brand),
                          ),
                        ],
                      ),
                    ],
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
