import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/credential_auth_service.dart';
import '../services/subscription_service.dart';
import '../widgets/friendly_error_card.dart';
import 'login_student_screen.dart';
import 'price_plans_screen.dart';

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

  int _currentStep = 0; // 0..4 (5 Steps)
  bool _goingForward = true;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  String? _errorMessage;
  ErrorCategory? _errorCategory;

  static const int _totalSteps = 5;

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
  String _stepTitle(int step, bool isAm) {
    switch (step) {
      case 0:
        return isAm ? 'ሙሉ ስምዎን ያስገቡ' : 'What is your full name?';
      case 1:
        return isAm ? 'የስልክ ቁጥርዎን ያስገቡ' : 'Enter your phone number';
      case 2:
        return isAm ? 'የመኖሪያ አካባቢዎ' : 'Where are you located?';
      case 3:
        return isAm ? 'ክፍል እና ዘርፍ ይምረጡ' : 'Select Grade & Stream';
      case 4:
      default:
        return isAm ? 'የይለፍ ቃል ይፍጠሩ' : 'Create your password';
    }
  }

  String _stepSubtitle(int step, bool isAm) {
    switch (step) {
      case 0:
        return isAm
            ? 'በመለያዎ እና በውጤት ሰርተፊኬት ላይ የሚታየውን ትክክለኛ ስም ያስገቡ።'
            : 'Enter your real name as it should appear on your learning profile.';
      case 1:
        return isAm
            ? 'መለያዎን ለማረጋገጥ እና ፓኬጆችን ለማመሳሰል የሚያገለግል ንቁ ስልክ ቁጥር ያስገቡ።'
            : 'Used to verify your account and sync your unlocked packages.';
      case 2:
        return isAm
            ? 'የሚኖሩበትን ክልል እና ከተማ/ክፍለ ከተማ ይምረጡ።'
            : 'Select your region and enter your city or local area.';
      case 3:
        return isAm
            ? 'የትምህርት ክፍልዎን ይምረጡ፤ ለ11ኛ እና 12ኛ ክፍል ዘርፍ ይጨምሩ።'
            : 'Pick your grade level. Grades 11 & 12 include stream selection.';
      case 4:
      default:
        return isAm
            ? 'መለያዎን ለመጠበቅ የሚያስታውሱትን ጠንካራ የይለፍ ቃል ያስገቡ።'
            : 'Set a secure password (at least 4 characters) you can easily remember.';
    }
  }

  IconData _stepIcon(int step) {
    switch (step) {
      case 0:
        return Icons.badge_rounded;
      case 1:
        return Icons.phone_android_rounded;
      case 2:
        return Icons.location_on_rounded;
      case 3:
        return Icons.school_rounded;
      case 4:
      default:
        return Icons.lock_rounded;
    }
  }

  InputDecoration _fieldDecoration({
    required String hintText,
    required IconData prefixIcon,
    required Color fieldBg,
    required Color borderColor,
    required Color subColor,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(
        color: subColor.withValues(alpha: 0.7),
        fontSize: 14,
      ),
      prefixIcon: Icon(prefixIcon, color: const Color(0xFF0284C7), size: 21),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: fieldBg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.8),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';

    final Color scaffoldBg =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
    final Color cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color fieldBg =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    final double progress = (_currentStep + 1) / _totalSteps;

    return PopScope(
  canPop: _currentStep == 0,
  onPopInvokedWithResult: (didPop, result) {
    if (!didPop && _currentStep > 0) {
      _goBackStep();
    }
  },
  child: Scaffold(
        backgroundColor: scaffoldBg,
        body: Stack(
          children: [
            // Ambient top gradient
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 260,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [
                            const Color(0xFF0284C7).withValues(alpha: 0.25),
                            const Color(0xFF10B981).withValues(alpha: 0.12),
                            Colors.transparent,
                          ]
                        : [
                            const Color(0xFF00BFFF).withValues(alpha: 0.18),
                            const Color(0xFF10B981).withValues(alpha: 0.08),
                            Colors.transparent,
                          ],
                  ),
                ),
              ),
            ),

            SafeArea(
              child: Column(
                children: [
                  // Top Bar + Step Counter
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      children: [
                        Material(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            onTap: _goBackStep,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: borderColor),
                              ),
                              child: Icon(
                                Icons.arrow_back_ios_new_rounded,
                                size: 18,
                                color: textColor,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAm ? 'አዲስ ተማሪ ምዝገባ' : 'Student Registration',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                isAm
                                    ? 'ደረጃ ${_currentStep + 1} ከ $_totalSteps'
                                    : 'Step ${_currentStep + 1} of $_totalSteps',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: subColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF0284C7).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFF0284C7)
                                  .withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            '${(progress * 100).round()}%',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF0284C7),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Animated Step Indicator Dots + Progress Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        Row(
                          children: List.generate(_totalSteps, (idx) {
                            final bool isCompleted = idx < _currentStep;
                            final bool isActive = idx == _currentStep;
                            return Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOutCubic,
                                height: 6,
                                margin: EdgeInsets.only(
                                  right: idx == _totalSteps - 1 ? 0 : 6,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(99),
                                  gradient: (isActive || isCompleted)
                                      ? LinearGradient(
                                          colors: isCompleted
                                              ? const [
                                                  Color(0xFF10B981),
                                                  Color(0xFF34D399),
                                                ]
                                              : const [
                                                  Color(0xFF0284C7),
                                                  Color(0xFF00BFFF),
                                                ],
                                        )
                                      : null,
                                  color: (isActive || isCompleted)
                                      ? null
                                      : (isDark
                                          ? const Color(0xFF334155)
                                          : const Color(0xFFCBD5E1)),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),

                  // Full-screen wizard body (content scrolls, actions pinned)
                  Expanded(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding:
                                  const EdgeInsets.fromLTRB(22, 22, 22, 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                      // Step Header Badge
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(11),
                                            decoration: BoxDecoration(
                                              gradient: const LinearGradient(
                                                colors: [
                                                  Color(0xFF0284C7),
                                                  Color(0xFF00BFFF),
                                                ],
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                            ),
                                            child: Icon(
                                              _stepIcon(_currentStep),
                                              color: Colors.white,
                                              size: 24,
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  _stepTitle(
                                                      _currentStep, isAm),
                                                  style: GoogleFonts
                                                      .plusJakartaSans(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w900,
                                                    color: textColor,
                                                  ),
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  _stepSubtitle(
                                                      _currentStep, isAm),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: subColor,
                                                    height: 1.4,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),

                                      const SizedBox(height: 20),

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
                                                  ErrorCategory
                                                      .alreadyRegistered
                                              ? (isAm ? 'ወደ መግቢያ ሂድ' : 'Sign In')
                                              : null,
                                          onAction: _errorCategory ==
                                                  ErrorCategory
                                                      .alreadyRegistered
                                              ? _goToLogin
                                              : null,
                                          onDismiss: () => setState(() {
                                            _errorMessage = null;
                                            _errorCategory = null;
                                          }),
                                        ),
                                        const SizedBox(height: 16),
                                      ],

                                      // Smooth Animated Step Content
                                      AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 300),
                                        switchInCurve: Curves.easeOutCubic,
                                        switchOutCurve: Curves.easeInCubic,
                                        transitionBuilder: (child, anim) {
                                          final offsetBegin = _goingForward
                                              ? const Offset(0.14, 0)
                                              : const Offset(-0.14, 0);
                                          return SlideTransition(
                                            position: Tween<Offset>(
                                              begin: offsetBegin,
                                              end: Offset.zero,
                                            ).animate(anim),
                                            child: FadeTransition(
                                              opacity: anim,
                                              child: child,
                                            ),
                                          );
                                        },
                                        child: KeyedSubtree(
                                          key: ValueKey<int>(_currentStep),
                                          child: _buildCurrentStepBody(
                                            isDark: isDark,
                                            isAm: isAm,
                                            cardBg: cardBg,
                                            fieldBg: fieldBg,
                                            textColor: textColor,
                                            subColor: subColor,
                                            borderColor: borderColor,
                                          ),
                                        ),
                                      ),
                                  if (_currentStep == _totalSteps - 1) ...[
                                    const SizedBox(height: 18),
                                    _buildHelpCard(
                                      isAm: isAm,
                                      cardBg: cardBg,
                                      textColor: textColor,
                                      subColor: subColor,
                                      borderColor: borderColor,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.fromLTRB(
                                20, 12, 20, MediaQuery.of(context).padding.bottom > 0 ? 6 : 12),
                            decoration: BoxDecoration(
                              color: cardBg,
                              border: Border(top: BorderSide(color: borderColor)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                      // Navigation Action Row
                                      Row(
                                        children: [
                                          if (_currentStep > 0) ...[
                                            Expanded(
                                              flex: 2,
                                              child: SizedBox(
                                                height: 50,
                                                child: OutlinedButton.icon(
                                                  onPressed: _isLoading
                                                      ? null
                                                      : _goBackStep,
                                                  icon: const Icon(
                                                    Icons.arrow_back_rounded,
                                                    size: 18,
                                                  ),
                                                  label: Text(
                                                    isAm ? 'ተመለስ' : 'Back',
                                                    style: const TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                    foregroundColor: textColor,
                                                    side: BorderSide(
                                                        color: borderColor),
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              14),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                          ],
                                          Expanded(
                                            flex: 3,
                                            child: SizedBox(
                                              height: 50,
                                              child: ElevatedButton(
                                                onPressed: _isLoading
                                                    ? null
                                                    : _goNextStep,
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: _currentStep ==
                                                          _totalSteps - 1
                                                      ? const Color(0xFF10B981)
                                                      : const Color(0xFF0284C7),
                                                  foregroundColor: Colors.white,
                                                  elevation: 0,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            14),
                                                  ),
                                                ),
                                                child: _isLoading
                                                    ? const SizedBox(
                                                        width: 22,
                                                        height: 22,
                                                        child:
                                                            CircularProgressIndicator(
                                                          strokeWidth: 2.2,
                                                          valueColor:
                                                              AlwaysStoppedAnimation<
                                                                      Color>(
                                                                  Colors.white),
                                                        ),
                                                      )
                                                    : Row(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        children: [
                                                          if (_currentStep ==
                                                              _totalSteps -
                                                                  1) ...[
                                                            const Icon(
                                                              Icons
                                                                  .how_to_reg_rounded,
                                                              size: 20,
                                                            ),
                                                            const SizedBox(
                                                                width: 8),
                                                            Flexible(
                                                              child: Text(
                                                                isAm
                                                                    ? 'መለያ ፍጠር (Create Account)'
                                                                    : 'Create Account',
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize: 14,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                ),
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                              ),
                                                            ),
                                                          ] else ...[
                                                            Text(
                                                              isAm
                                                                  ? 'ቀጣይ (Next)'
                                                                  : 'Next',
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 14.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                                width: 6),
                                                            const Icon(
                                                              Icons
                                                                  .arrow_forward_rounded,
                                                              size: 19,
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                const SizedBox(height: 6),
                                TextButton.icon(
                                  onPressed: _isLoading ? null : _goToLogin,
                                  icon: const Icon(Icons.login_rounded,
                                      size: 17, color: Color(0xFF0284C7)),
                                  label: Text(
                                    isAm
                                        ? 'አስቀድመው ተመዝግበዋል? ይግቡ'
                                        : 'Already registered? Sign in',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0284C7),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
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

  void _showForgotPassword() {
    final bool isAm = widget.languageCode == 'am';
    final bool isDark = widget.isDarkMode;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isAm ? 'የይለፍ ቃል ረሱ?' : 'Forgot your password?',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        content: Text(
          isAm
              ? 'የይለፍ ቃልዎን ለማስመለስ የስልክ ቁጥርዎን እና ሙሉ ስምዎን ለ Support Team በቴሌግራም ($_supportUser) ይላኩ። ካረጋገጡ በኋላ አዲስ የይለፍ ቃል ይሰጥዎታል።'
              : 'To recover your account, send your phone number and full name to our Support Team on Telegram ($_supportUser). After verification you will get a new password.',
          style: TextStyle(
            height: 1.45,
            color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isAm ? 'ዝጋ' : 'Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              _openSupportTelegram();
            },
            icon: const Icon(Icons.send_rounded, size: 16),
            label: Text(isAm ? 'Support ያውሩ' : 'Contact Support'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0088CC),
              foregroundColor: Colors.white,
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpCard({
    required bool isAm,
    required Color cardBg,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
  }) {
    const tg = Color(0xFF0088CC);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tg.withValues(alpha: widget.isDarkMode ? 0.10 : 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tg.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.support_agent_rounded, color: tg, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAm ? 'የድጋፍ ቡድን (Support Team)' : 'Support Team',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                  ),
                ),
              ),
              TextButton(
                onPressed: _showForgotPassword,
                child: Text(
                  isAm ? 'የይለፍ ቃል ረሱ?' : 'Forgot password?',
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: tg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isAm
                ? 'ክፍያ ከላኩ በኋላ ደረሰኙን ለ Support Team በቴሌግራም ($_supportUser) ይላኩ።'
                : 'After you send your payment, send the receipt to our Support Team on Telegram ($_supportUser).',
            style: TextStyle(fontSize: 12, color: subColor, height: 1.4),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: _openSupportTelegram,
                    icon: const Icon(Icons.send_rounded, size: 16, color: tg),
                    label: const Text(
                      'Telegram',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: tg, fontSize: 13),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: tg.withValues(alpha: 0.5)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: () => PricePlansScreen.open(
                      context,
                      grade: _selectedGrade,
                      isLight: !widget.isDarkMode,
                      languageCode: widget.languageCode,
                    ),
                    icon: const Icon(Icons.shopping_bag_rounded, size: 18),
                    label: Text(
                      isAm ? 'ፓኬጅዎን ይጀምሩ' : 'Start your package',
                      style: const TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentStepBody({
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
            Text(
              isAm ? 'ሙሉ ስም (Full Name)' : 'Full Name',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              onFieldSubmitted: (_) => _goNextStep(),
              style: TextStyle(
                color: textColor,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              decoration: _fieldDecoration(
                hintText: isAm ? 'ምሳሌ፦ አበባው ታደሰ' : 'e.g. Abebaw Tadesse',
                prefixIcon: Icons.badge_outlined,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
              ),
              validator: (val) {
                if (val == null || val.trim().length < 2) {
                  return isAm
                      ? 'እባክዎ ሙሉ ስምዎን ያስገቡ (ቢያንስ 2 ፊደላት)'
                      : 'Please enter your full name (min 2 characters)';
                }
                return null;
              },
            ),
          ],
        );

      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAm ? 'ስልክ ቁጥር (Phone Number)' : 'Phone Number',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              onFieldSubmitted: (_) => _goNextStep(),
              style: TextStyle(
                color: textColor,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              decoration: _fieldDecoration(
                hintText: isAm ? '09... ወይም 07...' : '09... or 07...',
                prefixIcon: Icons.phone_android_rounded,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
              ),
              validator: (val) {
                final clean =
                    SubscriptionService.sanitizeEthiopianPhone(val ?? '');
                if (clean.isEmpty || clean.length < 9) {
                  return isAm
                      ? 'ትክክለኛ የኢትዮጵያ ስልክ ቁጥር ያስገቡ'
                      : 'Invalid Ethiopian phone number';
                }
                return null;
              },
            ),
          ],
        );

      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAm
                  ? 'ክልል / ከተማ አስተዳደር (Region)'
                  : 'Region / City Administration',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedRegion,
              dropdownColor: cardBg,
              isExpanded: true,
              style: TextStyle(
                color: textColor,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              decoration: _fieldDecoration(
                hintText: isAm ? 'ክልልዎን ይምረጡ' : 'Select your region',
                prefixIcon: Icons.map_outlined,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
              ),
              items: _ethiopianRegions
                  .map(
                    (r) => DropdownMenuItem<String>(
                      value: r,
                      child: Text(r, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (val) => setState(() => _selectedRegion = val),
              validator: (val) {
                if (val == null || val.isEmpty) {
                  return isAm ? 'እባክዎ ክልል ይምረጡ' : 'Please select your region';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            Text(
              isAm
                  ? 'ሙሉ አድራሻ / አካባቢ (ከተማ፣ ክፍለ ከተማ፣ ወረዳ)'
                  : 'City / Sub-city / Woreda / Area',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _areaController,
              textInputAction: TextInputAction.next,
              onFieldSubmitted: (_) => _goNextStep(),
              style: TextStyle(
                color: textColor,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
              decoration: _fieldDecoration(
                hintText: isAm
                    ? 'ምሳሌ፦ ቦሌ ክፍለ ከተማ፣ ወረዳ 03 / አዳማ'
                    : 'e.g. Bole Sub-city, Woreda 03 / Adama',
                prefixIcon: Icons.location_on_outlined,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
              ),
              validator: (val) {
                if (val == null || val.trim().length < 3) {
                  return isAm
                      ? 'እባክዎ የሚኖሩበትን አካባቢ በሙላት ያስገቡ'
                      : 'Please enter your full city/area';
                }
                return null;
              },
            ),
          ],
        );

      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAm ? 'የትምህርት ክፍል (Grade)' : 'Select Grade',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.3,
              children: [9, 10, 11, 12].map((g) {
                final bool isSelected = _selectedGrade == g;
                return InkWell(
                  onTap: () => setState(() => _selectedGrade = g),
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    decoration: BoxDecoration(
                      gradient: isSelected
                          ? const LinearGradient(
                              colors: [Color(0xFF0284C7), Color(0xFF00BFFF)],
                            )
                          : null,
                      color: isSelected ? null : fieldBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF0284C7)
                            : borderColor,
                        width: isSelected ? 1.8 : 1,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        isAm ? '$gኛ ክፍል' : 'Grade $g',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: isSelected ? Colors.white : textColor,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            if (_selectedGrade >= 11) ...[
              const SizedBox(height: 18),
              Text(
                isAm ? 'የትምህርት ዘርፍ (Stream)' : 'Academic Stream',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _selectedStream = 'Natural'),
                      borderRadius: BorderRadius.circular(14),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          vertical: 13,
                          horizontal: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _selectedStream == 'Natural'
                              ? const Color(0xFF0284C7).withValues(alpha: 0.14)
                              : fieldBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _selectedStream == 'Natural'
                                ? const Color(0xFF0284C7)
                                : borderColor,
                            width: _selectedStream == 'Natural' ? 1.8 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.science_rounded,
                              size: 20,
                              color: _selectedStream == 'Natural'
                                  ? const Color(0xFF0284C7)
                                  : subColor,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isAm ? 'ተፈጥሮ (Natural)' : 'Natural Science',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: _selectedStream == 'Natural'
                                    ? const Color(0xFF0284C7)
                                    : subColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _selectedStream = 'Social'),
                      borderRadius: BorderRadius.circular(14),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          vertical: 13,
                          horizontal: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _selectedStream == 'Social'
                              ? const Color(0xFF0284C7).withValues(alpha: 0.14)
                              : fieldBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _selectedStream == 'Social'
                                ? const Color(0xFF0284C7)
                                : borderColor,
                            width: _selectedStream == 'Social' ? 1.8 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.public_rounded,
                              size: 20,
                              color: _selectedStream == 'Social'
                                  ? const Color(0xFF0284C7)
                                  : subColor,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isAm ? 'ማህበራዊ (Social)' : 'Social Science',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: _selectedStream == 'Social'
                                    ? const Color(0xFF0284C7)
                                    : subColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );

      case 4:
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAm ? 'የይለፍ ቃል (Password)' : 'Password',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.next,
              style: TextStyle(
                color: textColor,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              decoration: _fieldDecoration(
                hintText: isAm
                    ? 'ቢያንስ 4 ፊደላት ወይም ቁጥሮች'
                    : 'At least 4 characters',
                prefixIcon: Icons.lock_outline_rounded,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: subColor,
                    size: 20,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: (val) {
                if (val == null || val.trim().length < 4) {
                  return isAm
                      ? 'የይለፍ ቃል ቢያንስ 4 ፊደላት ይሁን'
                      : 'Password must be >= 4 chars';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            Text(
              isAm
                  ? 'የይለፍ ቃል ማረጋገጫ (Confirm Password)'
                  : 'Confirm Password',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _confirmPasswordController,
              obscureText: _obscureConfirmPassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) {
                if (!_isLoading) _goNextStep();
              },
              style: TextStyle(
                color: textColor,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              decoration: _fieldDecoration(
                hintText:
                    isAm ? 'የይለፍ ቃሉን ደግመው ያስገቡ' : 'Re-enter your password',
                prefixIcon: Icons.lock_reset_rounded,
                fieldBg: fieldBg,
                borderColor: borderColor,
                subColor: subColor,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureConfirmPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: subColor,
                    size: 20,
                  ),
                  onPressed: () => setState(
                    () => _obscureConfirmPassword = !_obscureConfirmPassword,
                  ),
                ),
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return isAm
                      ? 'እባክዎ የይለፍ ቃሉን ደግመው ያስገቡ'
                      : 'Please re-enter password';
                }
                if (val.trim() != _passwordController.text.trim()) {
                  return isAm
                      ? 'የይለፍ ቃሎቹ አይመሳሰሉም'
                      : 'Passwords do not match';
                }
                return null;
              },
            ),
          ],
        );
    }
  }
}