import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/credential_auth_service.dart';
import '../services/subscription_service.dart';
import 'friendly_error_card.dart';
import 'register_student_dialog.dart';

class AccountUpgradeDialog extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int? initialGrade;
  final int initialTabIndex; // Kept for interface backward compatibility
  final String? initialPhone;
  final VoidCallback? onSuccess;

  const AccountUpgradeDialog({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.initialGrade,
    this.initialTabIndex = 0,
    this.initialPhone,
    this.onSuccess,
  });

  static Future<bool?> show(
    BuildContext context, {
    bool isDarkMode = false,
    String languageCode = 'am',
    int? initialGrade,
    int initialTabIndex = 0,
    String? initialPhone,
    VoidCallback? onSuccess,
  }) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AccountUpgradeDialog(
        isDarkMode: isDarkMode,
        languageCode: languageCode,
        initialGrade: initialGrade,
        initialTabIndex: initialTabIndex,
        initialPhone: initialPhone,
        onSuccess: onSuccess,
      ),
    );
  }

  @override
  State<AccountUpgradeDialog> createState() => _AccountUpgradeDialogState();
}

class _AccountUpgradeDialogState extends State<AccountUpgradeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;
  ErrorCategory? _errorCategory;

  static const String supportPhoneDisplay = '+251 992 480 372';
  static const String supportPhoneDial = '+251992480372';

  @override
  void initState() {
    super.initState();
    _loadSavedPhone();
  }

  Future<void> _loadSavedPhone() async {
    if (widget.initialPhone != null && widget.initialPhone!.trim().isNotEmpty) {
      _phoneController.text = widget.initialPhone!.trim();
      return;
    }
    final isAuth = await CredentialAuthService.isAuthenticated();
    if (!isAuth) return;
    final creds = await CredentialAuthService.getCachedCredentials();
    if (mounted && creds['phoneNumber'] != null && creds['phoneNumber']!.isNotEmpty) {
      _phoneController.text = creds['phoneNumber']!;
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _callSupport() async {
    final Uri telUri = Uri(scheme: 'tel', path: supportPhoneDial);
    bool launched = false;
    try {
      if (await canLaunchUrl(telUri)) {
        launched = await launchUrl(telUri);
      }
    } catch (_) {
      launched = false;
    }

    if (!launched) {
      await Clipboard.setData(const ClipboardData(text: supportPhoneDisplay));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Support phone copied: $supportPhoneDisplay'),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _showDeviceBlockedAlert() async {
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';
    final Color cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.phonelink_lock_rounded, color: Color(0xFFEF4444), size: 22),
            ),
            const SizedBox(width: 10),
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
            Text(
              CredentialAuthService.deviceBlockedMessage,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFEF4444),
                height: 1.45,
              ),
            ),
            if (isAm) ...[
              const SizedBox(height: 8),
              Text(
                'ይህ መለያ በሌላ ስልክ ላይ ንቁ ነው። እባክዎ መጀመሪያ ከቀድሞው ስልክዎ ላይ ከመለያው ይውጡ (Log out)።',
                style: TextStyle(fontSize: 12.5, color: textSecondary, height: 1.45),
              ),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('OK', style: TextStyle(fontWeight: FontWeight.w800)),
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

  Future<void> _handleVerifyAndLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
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
          _errorCategory = ErrorCategory.deviceMismatch;
          _errorMessage = widget.languageCode == 'am'
              ? 'ይህ መለያ በሌላ ስልክ ላይ ክፍት ነው። እባክዎ መጀመሪያ ከቀድሞው ስልክዎ ላይ ከመለያው ይውጡ (Log out)።'
              : CredentialAuthService.deviceBlockedMessage;
        });
        await _showDeviceBlockedAlert();
      } else {
        setState(() {
          _isLoading = false;
          _errorCategory = _categoryForStatus(result.authStatus);
          _errorMessage = result.message;
        });
      }
    } catch (e) {
      debugPrint('[AccountUpgradeDialog] unexpected login error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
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
    final isDark = widget.isDarkMode;
    final isAm = widget.languageCode == 'am';

    final bgColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final cardBorder = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final fieldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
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
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF0284C7), Color(0xFF38BDF8)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0284C7).withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.lock_open_rounded, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAm ? 'በመለያ ይግቡ (Login)' : 'Student Login',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isAm
                                  ? 'በስልክ ቁጥርና በይለፍ ቃል (Password) ይግቡ'
                                  : 'Sign in with Phone & Password',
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

                  const SizedBox(height: 18),

                  if (_errorMessage != null) ...[
                    FriendlyErrorCard(
                      errorMessage: _errorMessage!,
                      isDarkMode: isDark,
                      languageCode: widget.languageCode,
                      category: _errorCategory,
                      onRetry: (_errorCategory == ErrorCategory.network ||
                              _errorCategory == ErrorCategory.serverError)
                          ? _handleVerifyAndLogin
                          : null,
                      actionLabel: _errorCategory == ErrorCategory.accountNotFound
                          ? (isAm ? 'አሁን ይመዝገቡ' : 'Register Now')
                          : null,
                      onAction: _errorCategory == ErrorCategory.accountNotFound
                          ? () {
                              final navigator = Navigator.of(context);
                              navigator.pop(false);
                              RegisterStudentDialog.show(
                                navigator.context,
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

                  Text(
                    isAm ? 'ስልክ ቁጥር (Phone Number)' : 'Phone Number',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textColor),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: '09... / 07...',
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
                        return isAm ? 'ትክክለኛ ስልክ ቁጥር ያስገቡ' : 'Invalid phone number';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 14),

                  Text(
                    isAm ? 'የይለፍ ቃል (Password)' : 'Password',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textColor),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: isAm ? 'የይለፍ ቃልዎን ያስገቡ' : 'Enter your password',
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
                      if (val == null || val.trim().isEmpty) {
                        return isAm ? 'እባክዎ የይለፍ ቃልዎን ያስገቡ' : 'Please enter password';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleVerifyAndLogin,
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
                                const Icon(Icons.login_rounded, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  isAm ? 'ግባ (Sign In)' : 'Sign In',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        final navigator = Navigator.of(context);
                        navigator.pop(false);
                        RegisterStudentDialog.show(
                          navigator.context,
                          isDarkMode: widget.isDarkMode,
                          languageCode: widget.languageCode,
                          initialGrade: widget.initialGrade,
                          onSuccess: widget.onSuccess,
                        );
                      },
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 16, color: Color(0xFF0284C7)),
                      label: Text(
                        isAm ? 'አዲስ ተማሪ ነዎት? እዚህ ይመዝገቡ (Register)' : 'New student? Register here',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  Center(
                    child: TextButton.icon(
                      onPressed: _callSupport,
                      icon: const Icon(Icons.support_agent_rounded, size: 16, color: Color(0xFF64748B)),
                      label: Text(
                        'Support: $supportPhoneDisplay',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: subColor,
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
