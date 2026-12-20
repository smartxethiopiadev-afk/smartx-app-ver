import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/credential_auth_service.dart';
import '../services/subscription_service.dart';
import '../widgets/friendly_error_card.dart';
import 'register_student_screen.dart';

class LoginStudentScreen extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int? initialGrade;
  final String? initialPhone;
  final VoidCallback? onSuccess;

  const LoginStudentScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.initialGrade,
    this.initialPhone,
    this.onSuccess,
  });

  @override
  State<LoginStudentScreen> createState() => _LoginStudentScreenState();
}

class _LoginStudentScreenState extends State<LoginStudentScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _isDeviceLockedError = false;
  String? _errorMessage;
  ErrorCategory? _errorCategory;

  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  static const String supportTelegramUsername = '@Ethioconcept_centerteam';
  static const String supportTelegramUrl = 'https://t.me/Ethioconcept_centerteam';

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    ));
    _animController.forward();
    _loadSavedPhone();
  }

  Future<void> _loadSavedPhone() async {
    if (widget.initialPhone != null && widget.initialPhone!.trim().isNotEmpty) {
      _phoneController.text = widget.initialPhone!.trim();
      return;
    }
    final phoneHint = await CredentialAuthService.getSavedPhoneHint();
    if (mounted && phoneHint.isNotEmpty) {
      _phoneController.text = phoneHint;
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _openTelegramSupport() async {
    final Uri tgUri = Uri.parse(supportTelegramUrl);
    bool launched = false;
    try {
      if (await canLaunchUrl(tgUri)) {
        launched = await launchUrl(tgUri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      launched = false;
    }

    if (!launched) {
      await Clipboard.setData(const ClipboardData(text: supportTelegramUsername));
      if (mounted) {
        final isAm = widget.languageCode == 'am';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAm
                  ? 'የቴሌግራም አድራሻ ተቀድቷል: $supportTelegramUsername'
                  : 'Telegram username copied: $supportTelegramUsername',
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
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
              ? 'የይለፍ ቃልዎን ለማስመለስ የስልክ ቁጥርዎን እና ሙሉ ስምዎን ለ Support Team በቴሌግራም ($supportTelegramUsername) ይላኩ። ካረጋገጡ በኋላ አዲስ የይለፍ ቃል ይሰጥዎታል።'
              : 'To recover your account, send your phone number and full name to our Support Team on Telegram ($supportTelegramUsername). After verification you will get a new password.',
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
              _openTelegramSupport();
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

  Future<void> _showDeviceBlockedAlert() async {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';
    final Color cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color textSecondary =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.phonelink_lock_rounded,
                color: Color(0xFFEF4444),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isAm ? 'መለያው በሌላ ስልክ ላይ ክፍት ነው' : 'Active on Another Device',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.25),
                ),
              ),
              child: Text(
                CredentialAuthService.deviceBlockedMessage,
                style: GoogleFonts.notoSansEthiopic(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                  height: 1.5,
                ),
              ),
            ),
            if (!isAm) ...[
              const SizedBox(height: 10),
              Text(
                CredentialAuthService.getDeviceBlockedMessage('en'),
                style: TextStyle(
                  fontSize: 12.5,
                  color: textSecondary,
                  height: 1.45,
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _openTelegramSupport();
                },
                icon: const Icon(Icons.send_rounded, size: 18),
                label: Text(
                  isAm
                      ? 'Support Team በቴሌግራም ያውሩ ($supportTelegramUsername)'
                      : 'Contact Support ($supportTelegramUsername)',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0088CC),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              isAm ? 'እሺ (OK)' : 'OK',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static ErrorCategory _categoryForStatus(CredentialAuthStatus? status) {
    switch (status) {
      case CredentialAuthStatus.networkError:
        return ErrorCategory.network;
      case CredentialAuthStatus.serverError:
        return ErrorCategory.serverError;
      case CredentialAuthStatus.invalidCredentials:
        return ErrorCategory.invalidCredentials;
      case CredentialAuthStatus.accountNotFound:
        return ErrorCategory.accountNotFound;
      case CredentialAuthStatus.inactiveAccount:
        return ErrorCategory.inactiveAccount;
      case CredentialAuthStatus.rateLimited:
        return ErrorCategory.rateLimited;
      case CredentialAuthStatus.validationError:
        return ErrorCategory.validation;
      case CredentialAuthStatus.alreadyRegistered:
        return ErrorCategory.alreadyRegistered;
      case CredentialAuthStatus.alreadyActiveOnOtherDevice:
      case CredentialAuthStatus.sessionSuperseded:
        return ErrorCategory.deviceMismatch;
      case CredentialAuthStatus.success:
      case null:
        return ErrorCategory.general;
    }
  }

  Future<void> _goToRegister() async {
    final registered = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => RegisterStudentScreen(
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          initialGrade: widget.initialGrade,
          onSuccess: widget.onSuccess,
        ),
      ),
    );
    if (mounted && registered == true) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _handleVerifyAndLogin() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _isDeviceLockedError = false;
      _errorMessage = null;
      _errorCategory = null;
    });

    final phone = _phoneController.text.trim();
    final password = _passwordController.text.trim();

    try {
      final result = await SubscriptionService.verifyAndUpgradeStudent(
        phoneNumber: phone,
        password: password,
        languageCode: widget.languageCode,
      );

      if (!mounted) return;

      if (result.isSuccess) {
        setState(() => _isLoading = false);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    result.message,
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
      } else if (result.isDeviceMismatch) {
        setState(() {
          _isLoading = false;
          _isDeviceLockedError = true;
          _errorCategory = ErrorCategory.deviceMismatch;
          _errorMessage =
              CredentialAuthService.getDeviceBlockedMessage(widget.languageCode);
        });
        await _showDeviceBlockedAlert();
      } else {
        setState(() {
          _isLoading = false;
          _isDeviceLockedError = false;
          _errorCategory = _categoryForStatus(result.authStatus);
          _errorMessage = result.message;
        });
      }
    } catch (e) {
      debugPrint('[LoginStudentScreen] unexpected login error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isDeviceLockedError = false;
          _errorCategory = ErrorCategory.serverError;
          _errorMessage = widget.languageCode == 'am'
              ? 'መግቢያውን በማረጋገጥ ላይ ያልተጠበቀ የአገልግሎት ችግር አጋጥሟል። እባክዎ እንደገና ይሞክሩ።'
              : 'An unexpected service error occurred while signing in. Please try again.';
        });
      }
    }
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

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: Stack(
        children: [
          // Top ambient gradient backdrop
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 280,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          const Color(0xFF0284C7).withValues(alpha: 0.25),
                          const Color(0xFF10B981).withValues(alpha: 0.10),
                          Colors.transparent,
                        ]
                      : [
                          const Color(0xFF00BFFF).withValues(alpha: 0.18),
                          const Color(0xFF0284C7).withValues(alpha: 0.08),
                          Colors.transparent,
                        ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Row(
                    children: [
                      Material(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          onTap: () => Navigator.of(context).pop(false),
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
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFF0284C7).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.verified_user_rounded,
                              size: 15,
                              color: Color(0xFF0284C7),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isAm ? 'Ethio Concept Center' : 'Student Portal',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0284C7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Main Scrollable Body
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                      child: FadeTransition(
                        opacity: _fadeAnim,
                        child: SlideTransition(
                          position: _slideAnim,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Hero Badge & Title
                                Center(
                                  child: Container(
                                    width: 68,
                                    height: 68,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF0284C7),
                                          Color(0xFF00BFFF),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(22),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF0284C7)
                                              .withValues(alpha: 0.35),
                                          blurRadius: 18,
                                          offset: const Offset(0, 8),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.lock_open_rounded,
                                      color: Colors.white,
                                      size: 32,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  isAm ? 'እንኳን ደህና መጡ!' : 'Welcome Back!',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w900,
                                    color: textColor,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isAm
                                      ? 'በስልክ ቁጥርና በይለፍ ቃልዎ (Password) ገብተው ፓኬጆችዎን ይክፈቱ'
                                      : 'Sign in with your Phone & Password to sync & unlock packages',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: subColor,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 24),

                                // Form Card
                                Container(
                                  padding: const EdgeInsets.all(22),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(26),
                                    border: Border.all(color: borderColor),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: isDark ? 0.32 : 0.06,
                                        ),
                                        blurRadius: 24,
                                        offset: const Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: Form(
                                    key: _formKey,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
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
                                                ? _handleVerifyAndLogin
                                                : null,
                                            actionLabel: _errorCategory ==
                                                    ErrorCategory.accountNotFound
                                                ? (isAm ? 'አሁን ይመዝገቡ' : 'Register Now')
                                                : null,
                                            onAction: _errorCategory ==
                                                    ErrorCategory.accountNotFound
                                                ? _goToRegister
                                                : null,
                                            onDismiss: () => setState(() {
                                              _errorMessage = null;
                                              _errorCategory = null;
                                              _isDeviceLockedError = false;
                                            }),
                                          ),
                                          if (_isDeviceLockedError) ...[
                                            const SizedBox(height: 10),
                                            SizedBox(
                                              width: double.infinity,
                                              child: OutlinedButton.icon(
                                                onPressed: _openTelegramSupport,
                                                icon: const Icon(
                                                  Icons.send_rounded,
                                                  size: 17,
                                                  color: Color(0xFF0088CC),
                                                ),
                                                label: Text(
                                                  isAm
                                                      ? 'Support Team በቴሌግራም ያውሩ ($supportTelegramUsername)'
                                                      : 'Contact Support ($supportTelegramUsername)',
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: Color(0xFF0088CC),
                                                  ),
                                                ),
                                                style: OutlinedButton.styleFrom(
                                                  side: BorderSide(
                                                    color: const Color(0xFF0088CC)
                                                        .withValues(alpha: 0.45),
                                                  ),
                                                  padding: const EdgeInsets.symmetric(
                                                    vertical: 12,
                                                  ),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(14),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 16),
                                        ],

                                        // Phone Number
                                        Text(
                                          isAm
                                              ? 'ስልክ ቁጥር (Phone Number)'
                                              : 'Phone Number',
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
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: '09... / 07...',
                                            hintStyle: TextStyle(
                                              color:
                                                  subColor.withValues(alpha: 0.7),
                                              fontSize: 14,
                                            ),
                                            prefixIcon: const Icon(
                                              Icons.phone_android_rounded,
                                              color: Color(0xFF0284C7),
                                              size: 21,
                                            ),
                                            filled: true,
                                            fillColor: fieldBg,
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              borderSide:
                                                  BorderSide(color: borderColor),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              borderSide:
                                                  BorderSide(color: borderColor),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              borderSide: const BorderSide(
                                                color: Color(0xFF0284C7),
                                                width: 1.8,
                                              ),
                                            ),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 15,
                                            ),
                                          ),
                                          validator: (val) {
                                            final clean = SubscriptionService
                                                .sanitizeEthiopianPhone(val ?? '');
                                            if (clean.isEmpty ||
                                                clean.length < 9) {
                                              return isAm
                                                  ? 'ትክክለኛ ስልክ ቁጥር ያስገቡ'
                                                  : 'Invalid phone number';
                                            }
                                            return null;
                                          },
                                        ),

                                        const SizedBox(height: 16),

                                        // Password
                                        Text(
                                          isAm
                                              ? 'የይለፍ ቃል (Password)'
                                              : 'Password',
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
                                          textInputAction: TextInputAction.done,
                                          onFieldSubmitted: (_) {
                                            if (!_isLoading) {
                                              _handleVerifyAndLogin();
                                            }
                                          },
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: isAm
                                                ? 'የይለፍ ቃልዎን ያስገቡ'
                                                : 'Enter your password',
                                            hintStyle: TextStyle(
                                              color:
                                                  subColor.withValues(alpha: 0.7),
                                              fontSize: 14,
                                            ),
                                            prefixIcon: const Icon(
                                              Icons.lock_outline_rounded,
                                              color: Color(0xFF0284C7),
                                              size: 21,
                                            ),
                                            suffixIcon: IconButton(
                                              icon: Icon(
                                                _obscurePassword
                                                    ? Icons
                                                        .visibility_off_outlined
                                                    : Icons.visibility_outlined,
                                                color: subColor,
                                                size: 21,
                                              ),
                                              onPressed: () => setState(() =>
                                                  _obscurePassword =
                                                      !_obscurePassword),
                                            ),
                                            filled: true,
                                            fillColor: fieldBg,
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              borderSide:
                                                  BorderSide(color: borderColor),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              borderSide:
                                                  BorderSide(color: borderColor),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              borderSide: const BorderSide(
                                                color: Color(0xFF0284C7),
                                                width: 1.8,
                                              ),
                                            ),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 15,
                                            ),
                                          ),
                                          validator: (val) {
                                            if (val == null ||
                                                val.trim().isEmpty) {
                                              return isAm
                                                  ? 'እባክዎ የይለፍ ቃልዎን ያስገቡ'
                                                  : 'Please enter password';
                                            }
                                            return null;
                                          },
                                        ),

                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                            onPressed: _showForgotPassword,
                                            child: Text(
                                              isAm
                                                  ? 'የይለፍ ቃል ረሱ?'
                                                  : 'Forgot password?',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF0088CC),
                                              ),
                                            ),
                                          ),
                                        ),

                                        const SizedBox(height: 10),

                                        // Sign In Button
                                        SizedBox(
                                          width: double.infinity,
                                          height: 52,
                                          child: ElevatedButton(
                                            onPressed: _isLoading
                                                ? null
                                                : _handleVerifyAndLogin,
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  const Color(0xFF0284C7),
                                              foregroundColor: Colors.white,
                                              elevation: 0,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                            ),
                                            child: _isLoading
                                                ? const SizedBox(
                                                    width: 22,
                                                    height: 22,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2.3,
                                                      valueColor:
                                                          AlwaysStoppedAnimation<
                                                              Color>(Colors.white),
                                                    ),
                                                  )
                                                : Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.center,
                                                    children: [
                                                      const Icon(
                                                        Icons.login_rounded,
                                                        size: 20,
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        isAm
                                                            ? 'ግባ (Sign In)'
                                                            : 'Sign In',
                                                        style: const TextStyle(
                                                          fontSize: 15,
                                                          fontWeight:
                                                              FontWeight.w800,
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

                                const SizedBox(height: 18),

                                // Switch to Registration Card
                                Material(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(18),
                                  child: InkWell(
                                    onTap: _goToRegister,
                                    borderRadius: BorderRadius.circular(18),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Icon(
                                            Icons.person_add_alt_1_rounded,
                                            size: 19,
                                            color: Color(0xFF0284C7),
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: Text(
                                              isAm
                                                  ? 'አዲስ ተማሪ ነዎት? እዚህ ይመዝገቡ'
                                                  : 'New student? Create an account',
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF0284C7),
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 10),

                                // Telegram Support Link
                                Center(
                                  child: TextButton.icon(
                                    onPressed: _openTelegramSupport,
                                    icon: const Icon(
                                      Icons.send_rounded,
                                      size: 16,
                                      color: Color(0xFF0088CC),
                                    ),
                                    label: Text(
                                      isAm
                                          ? 'በቴሌግራም ያውሩን: $supportTelegramUsername'
                                          : 'Chat on Telegram: $supportTelegramUsername',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0088CC),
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
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}