import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/credential_auth_service.dart';
import '../services/subscription_service.dart';
import 'account_upgrade_dialog.dart';
import 'friendly_error_card.dart';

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
  final _areaController = TextEditingController();
  String? _selectedRegion;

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
  

  late int _selectedGrade;
  String _selectedStream = 'Natural';
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  bool _isLoading = false;
  String? _errorMessage;
  ErrorCategory? _errorCategory;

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

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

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
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
      debugPrint('[RegisterStudentDialog] unexpected error: $e');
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

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDarkMode;
    final isAmharic = widget.languageCode == 'am';

    final bgColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final cardBorder =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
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
                        child: const Icon(Icons.person_add_rounded,
                            color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAmharic
                                  ? 'አዲስ ተማሪ ምዝገባ'
                                  : 'Student Registration',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isAmharic
                                  ? 'የተማሪ መለያ ይፍጠሩ'
                                  : 'Create your student account',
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
                      category: _errorCategory,
                      onRetry: (_errorCategory == ErrorCategory.network ||
                              _errorCategory == ErrorCategory.serverError)
                          ? _handleRegister
                          : null,
                      actionLabel:
                          _errorCategory == ErrorCategory.alreadyRegistered
                              ? (isAmharic ? 'ወደ መግቢያ ሂድ' : 'Sign In')
                              : null,
                      onAction:
                          _errorCategory == ErrorCategory.alreadyRegistered
                              ? () {
                                  Navigator.of(context).pop(false);
                                  AccountUpgradeDialog.show(
                                    context,
                                    isDarkMode: widget.isDarkMode,
                                    languageCode: widget.languageCode,
                                    initialGrade: widget.initialGrade,
                                    onSuccess: widget.onSuccess,
                                  );
                                }
                              : null,
                      onDismiss: () => setState(() {
                        _errorMessage = null;
                        _errorCategory = null;
                      }),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Full Name
                  Text(
                    isAmharic ? 'ሙሉ ስም (Full Name)' : 'Full Name',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textColor),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _nameController,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText:
                          isAmharic ? 'ምሳሌ፦ አበባው ታደሰ' : 'e.g. Abebaw Tadesse',
                      hintStyle: TextStyle(
                          color: subColor.withValues(alpha: 0.7), fontSize: 13),
                      prefixIcon: const Icon(Icons.badge_outlined,
                          color: Color(0xFF0284C7), size: 20),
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
                        borderSide: const BorderSide(
                            color: Color(0xFF0284C7), width: 1.8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return isAmharic
                            ? 'እባክዎ ሙሉ ስም ያስገቡ'
                            : 'Please enter full name';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  // Phone Number
                  Text(
                    isAmharic ? 'ስልክ ቁጥር (Phone Number)' : 'Phone Number',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textColor),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: '09... ወይም 07...',
                      hintStyle: TextStyle(
                          color: subColor.withValues(alpha: 0.7), fontSize: 13),
                      prefixIcon: const Icon(Icons.phone_android_rounded,
                          color: Color(0xFF0284C7), size: 20),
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
                        borderSide: const BorderSide(
                            color: Color(0xFF0284C7), width: 1.8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                    validator: (val) {
                      final clean =
                          SubscriptionService.sanitizeEthiopianPhone(val ?? '');
                      if (clean.isEmpty || clean.length < 9) {
                        return isAmharic
                            ? 'ትክክለኛ የኢትዮጵያ ስልክ ቁጥር ያስገቡ'
                            : 'Invalid phone number';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  const SizedBox(height: 12),

                  // Region Selection (ክልል / ከተማ አስተዳደር)
                  Text(
                    isAmharic
                        ? 'ክልል / ከተማ አስተዳደር (Region)'
                        : 'Region / City Administration',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textColor),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _selectedRegion,
                    dropdownColor: bgColor,
                    isExpanded: true,
                    style: TextStyle(color: textColor, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: isAmharic ? 'ክልልዎን ይምረጡ' : 'Select your region',
                      hintStyle: TextStyle(
                          color: subColor.withValues(alpha: 0.7), fontSize: 13),
                      prefixIcon: const Icon(Icons.map_outlined,
                          color: Color(0xFF0284C7), size: 20),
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
                        borderSide: const BorderSide(
                            color: Color(0xFF0284C7), width: 1.8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                    items: _ethiopianRegions
                        .map((r) => DropdownMenuItem<String>(
                              value: r,
                              child: Text(r, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (val) => setState(() => _selectedRegion = val),
                    validator: (val) {
                      if (val == null || val.isEmpty) {
                        return isAmharic
                            ? 'እባክዎ ክልል ይምረጡ'
                            : 'Please select your region';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  // Detailed City / Sub-city / Area (ሙሉ አድራሻ)
                  Text(
                    isAmharic
                        ? 'ሙሉ አድራሻ / አካባቢ (ከተማ፣ ክፍለ ከተማ፣ ወረዳ)'
                        : 'City / Sub-city / Woreda / Area',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textColor),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _areaController,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: isAmharic
                          ? 'ምሳሌ፦ ቦሌ ክፍለ ከተማ፣ ወረዳ 03 / አዳማ'
                          : 'e.g. Bole Sub-city, Woreda 03 / Adama',
                      hintStyle: TextStyle(
                          color: subColor.withValues(alpha: 0.7), fontSize: 13),
                      prefixIcon: const Icon(Icons.location_on_outlined,
                          color: Color(0xFF0284C7), size: 20),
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
                        borderSide: const BorderSide(
                            color: Color(0xFF0284C7), width: 1.8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().length < 3) {
                        return isAmharic
                            ? 'እባክዎ የሚኖሩበትን አካባቢ በሙላት ያስገቡ'
                            : 'Please enter your full city/area';
                      }
                      return null;
                    },
                  ),

                  // Grade Selection
                  Text(
                    isAmharic ? 'የትምህርት ክፍል (Grade)' : 'Select Grade',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textColor),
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
                                    : (isDark
                                        ? const Color(0xFF334155)
                                        : const Color(0xFFF1F5F9)),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFF0284C7)
                                      : cardBorder,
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
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: textColor),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () =>
                                setState(() => _selectedStream = 'Natural'),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _selectedStream == 'Natural'
                                    ? const Color(0xFF0284C7)
                                        .withValues(alpha: 0.15)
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
                                isAmharic
                                    ? 'የተፈጥሮ ሳይንስ (Natural)'
                                    : 'Natural Science',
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
                            onTap: () =>
                                setState(() => _selectedStream = 'Social'),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _selectedStream == 'Social'
                                    ? const Color(0xFF0284C7)
                                        .withValues(alpha: 0.15)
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
                                isAmharic
                                    ? 'ማህበራዊ ሳይንስ (Social)'
                                    : 'Social Science',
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
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textColor),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: isAmharic
                          ? 'ቢያንስ 4 ፊደላት ወይም ቁጥሮች'
                          : 'At least 4 characters',
                      hintStyle: TextStyle(
                          color: subColor.withValues(alpha: 0.7), fontSize: 13),
                      prefixIcon: const Icon(Icons.lock_outline_rounded,
                          color: Color(0xFF0284C7), size: 20),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: subColor,
                          size: 20,
                        ),
                        onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword),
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
                        borderSide: const BorderSide(
                            color: Color(0xFF0284C7), width: 1.8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().length < 4) {
                        return isAmharic
                            ? 'የይለፍ ቃል ቢያንስ 4 ፊደላት ይሁን'
                            : 'Password must be >= 4 chars';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  // Confirm Password
                  Text(
                    isAmharic
                        ? 'የይለፍ ቃል ማረጋገጫ (Confirm Password)'
                        : 'Confirm Password',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textColor),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: isAmharic
                          ? 'የይለፍ ቃሉን ደግመው ያስገቡ'
                          : 'Re-enter your password',
                      hintStyle: TextStyle(
                          color: subColor.withValues(alpha: 0.7), fontSize: 13),
                      prefixIcon: const Icon(Icons.lock_reset_rounded,
                          color: Color(0xFF0284C7), size: 20),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: subColor,
                          size: 20,
                        ),
                        onPressed: () => setState(() =>
                            _obscureConfirmPassword = !_obscureConfirmPassword),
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
                        borderSide: const BorderSide(
                            color: Color(0xFF0284C7), width: 1.8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return isAmharic
                            ? 'እባክዎ የይለፍ ቃሉን ደግመው ያስገቡ'
                            : 'Please re-enter password';
                      }
                      return null;
                    },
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
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.how_to_reg_rounded, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  isAmharic
                                      ? 'ተመዝገብ (Create Account)'
                                      : 'Create Account',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop(false);
                        AccountUpgradeDialog.show(
                          context,
                          isDarkMode: widget.isDarkMode,
                          languageCode: widget.languageCode,
                          initialGrade: widget.initialGrade,
                          initialPhone: _phoneController.text.trim().isNotEmpty
                              ? _phoneController.text.trim()
                              : null,
                          onSuccess: widget.onSuccess,
                        );
                      },
                      icon: const Icon(Icons.login_rounded,
                          size: 16, color: Color(0xFF0284C7)),
                      label: Text(
                        isAmharic
                            ? 'አስቀድመው ተመዝግበዋል? እዚህ ይግቡ (Login)'
                            : 'Already registered? Sign in (Login)',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0284C7),
                        ),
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
