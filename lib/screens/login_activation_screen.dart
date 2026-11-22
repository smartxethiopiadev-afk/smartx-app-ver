import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/credential_auth_service.dart';
import '../services/subscription_service.dart';
import '../widgets/friendly_error_card.dart';
import 'registration_screen.dart';

/// Clean Student Login Screen (Phone Number & Password Auth)
///
/// Security & UI Rules:
/// 1. Phone Number & Password login only (no Upload Receipt button).
/// 2. Strict Single-Device Lock: if active on Device A, blocks Device B with clear alert
///    ("Account active on another device. Please log out from your previous device first").
/// 3. Clean "Support: +251 992 480 372" contact link at the bottom of the page.
class LoginActivationScreen extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int preferredGrade;
  final String? preferredSubject;
  final bool isOfflineWelcomeBack;

  const LoginActivationScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.preferredGrade = 12,
    this.preferredSubject,
    this.isOfflineWelcomeBack = false,
  });

  static Future<bool?> push(
    BuildContext context, {
    required bool isDarkMode,
    required String languageCode,
    int preferredGrade = 12,
    String? preferredSubject,
    bool isOfflineWelcomeBack = false,
  }) async {
    return Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (ctx) => LoginActivationScreen(
          isDarkMode: isDarkMode,
          languageCode: languageCode,
          preferredGrade: preferredGrade,
          preferredSubject: preferredSubject,
          isOfflineWelcomeBack: isOfflineWelcomeBack,
        ),
      ),
    );
  }

  @override
  State<LoginActivationScreen> createState() => _LoginActivationScreenState();
}

class _LoginActivationScreenState extends State<LoginActivationScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  bool _showRegisterOption = false;

  static const String supportPhoneDisplay = '+251 992 480 372';
  static const String supportPhoneDial = '+251992480372';

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString('user_phoneNumber') ?? prefs.getString('phone_number') ?? '';
    if (mounted) {
      setState(() {
        _phoneController.text = phone;
      });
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
          TextButton(
            onPressed: _callSupport,
            child: const Text(
              'Support',
              style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0284C7)),
            ),
          ),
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

  Future<void> _performLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _showRegisterOption = false;
    });

    final phone = _phoneController.text.trim();
    final password = _passwordController.text.trim();

    final result = await CredentialAuthService.loginWithPhoneAndPassword(
      phoneNumber: phone,
      password: password,
      grade: widget.preferredGrade,
    );

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });

    if (result.isSuccess) {
      final bool isAm = widget.languageCode == 'am';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isAm ? 'በተሳካ ሁኔታ ገብተዋል! ይዘቶች ተከፍተዋል' : 'Login successful! Content unlocked.',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop(true);
    } else if (result.status == CredentialAuthStatus.alreadyActiveOnOtherDevice) {
      setState(() {
        _errorMessage = CredentialAuthService.deviceBlockedMessage;
      });
      await _showDeviceBlockedAlert();
    } else {
      setState(() {
        _errorMessage = result.message;
        if (result.status == CredentialAuthStatus.invalidCredentials) {
          _showRegisterOption = true;
        }
      });
    }
  }

  void _navigateToRegistration() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => RegistrationScreen(
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          onToggleTheme: () {},
          onToggleLanguage: () {},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isLight = !widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';

    final Color bgColor = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    final Color textPrimary = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color textSecondary = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: textPrimary, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isAm ? 'የተማሪ መግቢያ (Student Login)' : 'Student Login',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.account_circle_rounded,
                      size: 44,
                      color: Color(0xFF0284C7),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  isAm ? 'እንኳን ደህና መጡ! ይግቡ' : 'Welcome Back! Sign In',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isAm
                      ? 'በስልክ ቁጥርዎ እና የይለፍ ቃልዎ በመግባት የተከፈቱ ትምህርቶችን ያግኙ'
                      : 'Sign in with your phone number and password to access your account',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: textSecondary, height: 1.4),
                ),
                const SizedBox(height: 24),

                if (_errorMessage != null) ...[
                  FriendlyErrorCard(
                    errorMessage: _errorMessage!,
                    isDarkMode: widget.isDarkMode,
                    languageCode: widget.languageCode,
                    onRetry: _performLogin,
                    onDismiss: () {
                      setState(() {
                        _errorMessage = null;
                      });
                    },
                  ),
                  if (_showRegisterOption) ...[
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: _navigateToRegistration,
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: Text(
                        isAm ? 'አዲስ ተማሪ ነዎት? አሁኑኑ ይመዝገቡ' : 'New Student? Register Now',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                ],

                Text(
                  isAm ? 'ስልክ ቁጥር (Phone Number)' : 'Phone Number',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: textPrimary),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  style: TextStyle(color: textPrimary, fontSize: 14.5),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return isAm ? 'እባክዎ ስልክ ቁጥር ያስገቡ' : 'Please enter your phone number';
                    }
                    final sanitized = SubscriptionService.sanitizeEthiopianPhone(val);
                    if (sanitized.isEmpty || sanitized.length < 9) {
                      return isAm
                          ? 'እባክዎ ትክክለኛ ስልክ ቁጥር ያስገቡ (ለምሳሌ፡ 09...)'
                          : 'Please enter a valid phone number';
                    }
                    return null;
                  },
                  decoration: InputDecoration(
                    hintText: '09xxxxxxxx / 07xxxxxxxx',
                    filled: true,
                    fillColor: cardBg,
                    prefixIcon: const Icon(Icons.phone_android_rounded, size: 20, color: Color(0xFF0284C7)),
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
                  ),
                ),

                const SizedBox(height: 18),

                Text(
                  isAm ? 'የይለፍ ቃል (Password)' : 'Password',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: textPrimary),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  style: TextStyle(color: textPrimary, fontSize: 14.5),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return isAm ? 'እባክዎ የይለፍ ቃልዎን ያስገቡ' : 'Please enter your password';
                    }
                    if (val.trim().length < 4) {
                      return isAm
                          ? 'የይለፍ ቃል ቢያንስ 4 ፊደላት/ቁጥሮች መሆን አለበት'
                          : 'Password must be at least 4 characters';
                    }
                    return null;
                  },
                  decoration: InputDecoration(
                    hintText: isAm ? 'የይለፍ ቃልዎን ያስገቡ' : 'Enter your password',
                    filled: true,
                    fillColor: cardBg,
                    prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20, color: Color(0xFF0284C7)),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        size: 20,
                        color: textSecondary,
                      ),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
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
                  ),
                ),

                const SizedBox(height: 24),

                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _performLogin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                          )
                        : Text(
                            isAm ? 'ግባና ቀጥል (Login)' : 'Login & Continue',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                          ),
                  ),
                ),

                const SizedBox(height: 18),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isAm ? 'አዲስ ተማሪ ነዎት? ' : 'New student? ',
                      style: TextStyle(color: textSecondary, fontSize: 13),
                    ),
                    GestureDetector(
                      onTap: _navigateToRegistration,
                      child: Text(
                        isAm ? 'ይመዝገቡ (Register)' : 'Register Here',
                        style: const TextStyle(
                          color: Color(0xFF0284C7),
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                // Clean bottom Support contact link/button
                Center(
                  child: TextButton.icon(
                    onPressed: _callSupport,
                    icon: const Icon(Icons.support_agent_rounded, size: 18, color: Color(0xFF0284C7)),
                    label: Text(
                      'Support: $supportPhoneDisplay',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0284C7),
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: borderColor),
                      ),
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
