import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/credential_auth_service.dart';
import '../services/subscription_service.dart';
import '../services/contact_service.dart';
import '../widgets/friendly_error_card.dart';
import 'registration_screen.dart';

/// Upgraded Student Login & Session Verification Screen
/// Powered by RFC-4122 UUID v4 Session Tokens interacting cleanly
/// with the Supabase `students` table.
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
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  bool _showRegisterOption = false;
  bool get _isWelcomeBackMode => widget.isOfflineWelcomeBack;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_fullName') ?? prefs.getString('user_name') ?? '';
    final phone = prefs.getString('user_phoneNumber') ?? prefs.getString('phone_number') ?? '';
    if (mounted) {
      setState(() {
        _nameController.text = name;
        _phoneController.text = phone;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _performLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _showRegisterOption = false;
    });

    final fullName = _nameController.text.trim().isEmpty ? 'Student' : _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text.trim();

    final result = await CredentialAuthService.loginWithPhoneAndPassword(
      fullName: fullName,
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
                  result.message ?? (isAm ? 'በተሳካ ሁኔታ ገብተዋል! ይዘቶች ተከፍተዋል' : 'Login successful! Content unlocked.'),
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
    } else {
      setState(() {
        _errorMessage = result.message;
        if (result.status == CredentialAuthStatus.invalidCredentials) {
          _showRegisterOption = true;
        }
      });

      if (result.status == CredentialAuthStatus.alreadyActiveOnOtherDevice) {
        _showActiveOnOtherDeviceDialog(context, phone);
      }
    }
  }

  void _showActiveOnOtherDeviceDialog(BuildContext context, String phone) {
    final bool isLight = !widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.phonelink_lock_rounded, color: Color(0xFFEF4444), size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isAm ? 'መለያው በሌላ ስልክ ላይ እየሰራ ነው' : 'Account Active on Another Device',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  color: isLight ? const Color(0xFF0F172A) : Colors.white,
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
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isLight ? const Color(0xFFFEF2F2) : const Color(0xFF7F1D1D).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.security_rounded, size: 20, color: Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAm
                          ? 'ይህ ስልክ ቁጥር ($phone) አስቀድሞ በሌላ መሳሪያ/ስልክ ላይ ተከፍቶ Login ሆኖ ነው የሚገኘው።'
                          : 'This phone number ($phone) is already active and logged in on another device.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isLight ? const Color(0xFF991B1B) : const Color(0xFFFCA5A5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isAm
                  ? 'በEthio Concept Center የደህንነት ስርዓት መሰረት አንድ ስልክ ቁጥር በአንድ ጊዜ በአንድ ስልክ ብቻ ነው መጠቀም የሚፈቀደው።\n\nስልክ ከቀየሩ ወይም የቀድሞውን ስልክ ያጡ እንደሆነ እባክዎ ከአስተዳዳሪው (Admin) ጋር ተነጋግረው መለያዎን ያስተካክሉ።'
                  : 'For security and single-device protection, only one device is allowed per account at a time.\n\nIf you changed phones or lost your previous phone, please contact the Admin to reset your active device.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: isLight ? const Color(0xFF475569) : const Color(0xFFCBD5E1),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  ContactService.openTelegram(context);
                },
                icon: const Icon(Icons.send_rounded, size: 18),
                label: Text(
                  isAm ? 'አድሚኑን በቴሌግራም አነጋግር' : 'Contact Admin on Telegram',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  ContactService.callDeveloper(context, isAmharic: isAm);
                },
                icon: const Icon(Icons.phone_in_talk_rounded, size: 18),
                label: Text(
                  isAm ? 'ለአድሚኑ ደውል (+251900297614)' : 'Call Admin Support',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF10B981),
                  side: const BorderSide(color: Color(0xFF10B981)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              isAm ? 'እሺ (ዝጋ)' : 'Close',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Icon & Title
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: (_isWelcomeBackMode ? const Color(0xFF10B981) : const Color(0xFF0284C7))
                        .withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _isWelcomeBackMode ? Icons.verified_user_rounded : Icons.lock_open_rounded,
                    size: 42,
                    color: _isWelcomeBackMode ? const Color(0xFF10B981) : const Color(0xFF0284C7),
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
                    ? 'በተመዘገቡበት ስልክ ቁጥር በቀላሉ በመግባት የትምህርት ይዘቶችን ይክፈቱ'
                    : 'Enter your registered phone number to access all curriculum content',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: textSecondary, height: 1.4),
              ),
              const SizedBox(height: 10),

              // Friendly Actionable Error Card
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
                const SizedBox(height: 12),
              ],

              // Full Name Field (Optional / Auto-filled)
              Text(
                isAm ? 'ሙሉ ስም (አማራጭ)' : 'Full Name (Optional)',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: textPrimary),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: isAm ? 'ለምሳሌ፡ አበበ ከበደ' : 'e.g., Abebe Kebede',
                  filled: true,
                  fillColor: cardBg,
                  prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderColor),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Phone Number Field
              Text(
                isAm ? 'ስልክ ቁጥር (Phone Number)' : 'Phone Number',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: textPrimary),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return isAm ? 'እባክዎ ስልክ ቁጥር ያስገቡ' : 'Please enter your phone number';
                  }
                  final sanitized = SubscriptionService.sanitizeEthiopianPhone(val);
                  if (sanitized.isEmpty || sanitized.length < 9) {
                    return isAm ? 'እባክዎ ትክክለኛ ስልክ ቁጥር ያስገቡ' : 'Please enter a valid phone number';
                  }
                  return null;
                },
                decoration: InputDecoration(
                  hintText: '09xxxxxxxx ወይም 07xxxxxxxx',
                  filled: true,
                  fillColor: cardBg,
                  prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderColor),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Password Field
              Text(
                isAm ? 'የይለፍ ቃል (Password)' : 'Password',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: textPrimary),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return isAm ? 'እባክዎ የይለፍ ቃልዎን ያስገቡ' : 'Please enter your password';
                  }
                  return null;
                },
                decoration: InputDecoration(
                  hintText: isAm ? 'የይለፍ ቃል ያስገቡ' : 'Enter your password',
                  filled: true,
                  fillColor: cardBg,
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderColor),
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Login Button
              SizedBox(
                height: 50,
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
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5),
                        ),
                ),
              ),

              const SizedBox(height: 20),

              const SizedBox(height: 16),

              // Contact Telegram Admin
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF0088CC).withValues(alpha: 0.35)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.support_agent_rounded, size: 20, color: Color(0xFF0088CC)),
                        const SizedBox(width: 8),
                        Text(
                          isAm ? 'አድሚኑን ያግኙ (Contact Admin)' : 'Contact Admin',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAm
                          ? 'የአካውንት ማግበር ወይም እርዳታ ለማግኘት አድሚኑን ያነጋግሩ።'
                          : 'For account activation or instant assistance, contact admin directly.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11.5, color: textSecondary, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final Uri telegramUri = Uri.parse('https://t.me/smart_x_help');
                        if (await canLaunchUrl(telegramUri)) {
                          await launchUrl(telegramUri, mode: LaunchMode.externalApplication);
                        }
                      },
                      icon: const Icon(Icons.send_rounded, size: 16),
                      label: Text(
                        isAm ? 'አድሚኑን ያግኙ (Contact Admin)' : 'Contact Admin',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0088CC),
                        side: const BorderSide(color: Color(0xFF0088CC)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
