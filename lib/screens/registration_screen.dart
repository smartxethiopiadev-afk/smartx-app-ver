import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/credential_auth_service.dart';
import 'home_screen.dart';
import 'login_activation_screen.dart';

/// Upgraded Student Registration Screen
/// Directly provisions students with RFC-4122 UUID v4 Session Tokens
/// recorded cleanly into the Supabase `students` table.
class RegistrationScreen extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleLanguage;

  const RegistrationScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    required this.onToggleTheme,
    required this.onToggleLanguage,
  });

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  int _selectedGrade = 12; // Default Grade 12
  String _selectedStream = 'Natural'; // Default Stream for Grade 11 & 12
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _validationErrorBanner;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _formatEthiopianPhone(String rawPhone) {
    String cleanDigits = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (cleanDigits.startsWith('251') && cleanDigits.length == 12) {
      final localPart = cleanDigits.substring(3);
      if (localPart.startsWith('9') || localPart.startsWith('7')) {
        return '0$localPart';
      }
    } else if (cleanDigits.startsWith('0') && cleanDigits.length == 10) {
      final localPart = cleanDigits.substring(1);
      if (localPart.startsWith('9') || localPart.startsWith('7')) {
        return '0$localPart';
      }
    } else if (cleanDigits.length == 9 && (cleanDigits.startsWith('9') || cleanDigits.startsWith('7'))) {
      return '0$cleanDigits';
    }
    return null;
  }

  Future<void> _handleRegister() async {
    final bool isAm = widget.languageCode == 'am';

    setState(() {
      _validationErrorBanner = null;
    });

    if (!_formKey.currentState!.validate()) {
      setState(() {
        _validationErrorBanner = isAm
            ? 'እባክዎ ከታች የቀረቡትን የተማሪ መረጃዎች በትክክል ይሙሉ'
            : 'Please correct the highlighted inputs below before proceeding.';
      });
      return;
    }

    final fullName = _nameController.text.trim();
    final rawPhone = _phoneController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (password.length < 4) {
      setState(() {
        _validationErrorBanner = isAm
            ? 'የይለፍ ቃል ቢያንስ 4 ፊደላት ወይም ቁጥሮች መሆን አለበት'
            : 'Password must be at least 4 characters long.';
      });
      return;
    }

    if (password != confirmPassword) {
      setState(() {
        _validationErrorBanner = isAm
            ? 'የይለፍ ቃሎቹ አይመሳሰሉም። እባክዎ ደግመው ያረጋግጡ'
            : 'Passwords do not match. Please verify.';
      });
      return;
    }

    if (fullName.length < 3) {
      setState(() {
        _validationErrorBanner = isAm
            ? 'የተማሪ ሙሉ ስም ቢያንስ 3 ፊደላት መሆን አለበት'
            : 'Full Name must be at least 3 characters long.';
      });
      return;
    }

    final formattedPhone = _formatEthiopianPhone(rawPhone);
    if (formattedPhone == null) {
      setState(() {
        _validationErrorBanner = isAm
            ? 'እባክዎ ትክክለኛ የኢትዮጵያ ስልክ ቁጥር ያስገቡ (ለምሳሌ 0911234567 ወይም 0712345678)'
            : 'Invalid Phone Number! Enter a valid Ethiopian phone number (e.g. 0911234567 or 0712345678).';
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final supabase = Supabase.instance.client;
      final String altPhone = formattedPhone.startsWith('0')
          ? '+251${formattedPhone.substring(1)}'
          : formattedPhone;

      // 1. Strict Check: If phone number is already registered in 'students' table, notify student kindly
      try {
        final existing = await supabase
            .from('students')
            .select('unlocked_packages, full_name, session_token')
            .or('phone_number.eq.$formattedPhone,phone_number.eq.$altPhone')
            .maybeSingle()
            .timeout(const Duration(seconds: 7));

        if (existing != null) {
          if (mounted) {
            setState(() => _isLoading = false);
            _showAlreadyRegisteredDialog(formattedPhone);
          }
          return;
        }
      } catch (err) {
        debugPrint('[Registration] Check existing notice: $err');
      }

      // 2. Perform student registration using the upgraded CredentialAuthService with Password
      final authResult = await CredentialAuthService.registerStudent(
        fullName: fullName,
        phoneNumber: formattedPhone,
        password: password,
        grade: _selectedGrade,
        stream: _selectedGrade >= 11 ? _selectedStream : null,
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      if (authResult.isSuccess) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAm ? 'ምዝገባዎ በተሳካ ሁኔታ ተጠናቋል! እንኳን ደህና መጡ!' : 'Registration successful! Welcome!',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 3),
          ),
        );

        _navigateToHome();
      } else {
        setState(() {
          _validationErrorBanner = authResult.message ??
              (isAm ? 'ምዝገባውን ማጠናቀቅ አልተቻለም' : 'Registration failed. Please try again.');
        });
        if (authResult.status == CredentialAuthStatus.alreadyRegistered) {
          _showAlreadyRegisteredDialog(formattedPhone);
        }
      }
    } catch (e) {
      debugPrint('[Registration] Error in student registration: $e');
      setState(() {
        _isLoading = false;
        _validationErrorBanner = isAm
            ? 'የበይነመረብ (Internet) ግንኙነት ችግር አጋጥሟል። እባክዎ ግንኙነትዎን ፈትሸው እንደገና ይሞክሩ።'
            : 'Unable to connect to the server. Please check your internet connection and try again.';
      });
    }
  }

  void _showAlreadyRegisteredDialog(String formattedPhone) {
    final bool isAm = widget.languageCode == 'am';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: !widget.isDarkMode ? Colors.white : const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.info_outline_rounded, color: Color(0xFF0284C7), size: 24),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isAm ? 'አስቀድሞ የተመዘገበ ቁጥር' : 'Already Registered',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: !widget.isDarkMode ? const Color(0xFF0F172A) : Colors.white,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          isAm
              ? 'ይህ ስልክ ቁጥር ($formattedPhone) አስቀድሞ ተመዝግቧል! ወደ መግቢያ ገጽ በማለፍ በቀጥታ መግባት ይችላሉ።'
              : 'This phone number ($formattedPhone) is already registered! Please go to Login to sign in directly.',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            color: !widget.isDarkMode ? const Color(0xFF475569) : const Color(0xFF94A3B8),
            height: 1.5,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final uri = Uri.parse('https://t.me/smart_x_help');
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
            icon: const Icon(Icons.support_agent_rounded, size: 16, color: Color(0xFFEF4444)),
            label: Text(
              isAm ? 'አድሚን ያግኙ (Contact Admin)' : 'Contact Admin',
              style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFEF4444)),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _navigateToLogin();
            },
            child: Text(
              isAm ? 'ወደ መግቢያ ሂድ' : 'Go to Login',
              style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF0284C7)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              isAm ? 'ዝጋ' : 'Dismiss',
              style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToLogin() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (ctx) => HomeScreen(
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          onToggleTheme: widget.onToggleTheme,
          onToggleLanguage: widget.onToggleLanguage,
          initialIndex: 4, // Directly takes to Account page!
          autoOpenUpgradeDialog: true, // Automatically opens verify & login dialog on Account page!
        ),
      ),
    );
  }

  void _navigateToHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        settings: const RouteSettings(name: '/home'),
        pageBuilder: (context, animation, secondaryAnimation) => HomeScreen(
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          onToggleTheme: widget.onToggleTheme,
          onToggleLanguage: widget.onToggleLanguage,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation.drive(CurveTween(curve: Curves.easeOutCubic)),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isLight = !widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';

    final Color bgColor = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardColor = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subtitleColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color inputFillColor = isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final Color borderColor = isLight ? const Color(0xFFCBD5E1) : const Color(0xFF334155);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: SizedBox(
            width: double.infinity,
            height: double.infinity,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 520),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: borderColor, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isLight ? 0.06 : 0.4),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(26.0),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header Branding
                          Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: const Color(0xFF0284C7), width: 1.8),
                                ),
                                child: ClipOval(
                                  child: Image.asset(
                                    'assets/images/app_logo.png',
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.school_rounded,
                                      color: Color(0xFF0284C7),
                                      size: 28,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Ethio Concept Center',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                        color: textColor,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isAm
                                          ? 'የተማሪ ምዝገባ (Student Registration)'
                                          : 'Student Registration',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        color: const Color(0xFF0284C7),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),
                          Divider(height: 1, color: borderColor),
                          const SizedBox(height: 18),

                          // Account Security Banner
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0284C7).withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFF0284C7).withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.shield_outlined, color: Color(0xFF0284C7), size: 22),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isAm ? 'ደህንነቱ የተጠበቀ የተማሪ መለያ' : 'Secure Password Protected Account',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF0284C7),
                                        ),
                                      ),
                                      Text(
                                        isAm
                                            ? 'መለያዎ በይለፍ ቃል (Password) እና በነጠላ ክፍለ-ጊዜ የተጠበቀ ነው'
                                            : 'Your account is secured with encrypted password and single-session safety',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w500,
                                          color: subtitleColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Beautiful Error Banner Display
                          if (_validationErrorBanner != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEF4444).withValues(alpha: 0.2),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 20),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      _validationErrorBanner!,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFFEF4444),
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () {
                                      setState(() {
                                        _validationErrorBanner = null;
                                      });
                                    },
                                    icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFFEF4444)),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],

                          Text(
                            isAm
                                ? 'እንኳን ደህና መጡ! መለያዎን ለመክፈት መረጃዎን ያስገቡ፡'
                                : 'Welcome! Enter your details below to create your student account:',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: subtitleColor,
                            ),
                          ),
                          const SizedBox(height: 20),

                          // 1. Full Name Input
                          Text(
                            isAm ? 'የተማሪ ሙሉ ስም' : 'Student Full Name',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: textColor),
                            decoration: InputDecoration(
                              hintText: isAm ? 'ለምሳሌ፡ ሰላም ታደሰ' : 'e.g. Selam Tadesse',
                              hintStyle: TextStyle(fontSize: 13, color: subtitleColor),
                              filled: true,
                              fillColor: inputFillColor,
                              prefixIcon: const Icon(Icons.person_outline_rounded, size: 22, color: Color(0xFF0284C7)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderColor)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderColor)),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF0284C7), width: 2)),
                              errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5)),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return isAm ? 'ሙሉ ስም ማስገባት ግዴታ ነው' : 'Full Name is required';
                              }
                              if (val.trim().length < 3) {
                                return isAm ? 'ሙሉ ስም ቢያንስ 3 ፊደላት መሆን አለበት' : 'Full Name must be at least 3 characters';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 18),

                          // 2. Phone Number Input
                          Text(
                            isAm ? 'ስልክ ቁጥር' : 'Phone Number',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: textColor),
                            decoration: InputDecoration(
                              hintText: '09xxxxxxxx / 07xxxxxxxx',
                              hintStyle: TextStyle(fontSize: 13, color: subtitleColor),
                              filled: true,
                              fillColor: inputFillColor,
                              prefixIcon: const Icon(Icons.phone_outlined, size: 22, color: Color(0xFF0284C7)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderColor)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderColor)),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF0284C7), width: 2)),
                              errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5)),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return isAm ? 'ስልክ ቁጥር ማስገባት ግዴታ ነው' : 'Phone Number is required';
                              }
                              if (_formatEthiopianPhone(val.trim()) == null) {
                                return isAm
                                    ? 'ትክክለኛ የኢትዮጵያ ስልክ ቁጥር ያስገቡ (ለምሳሌ 0911234567)'
                                    : 'Enter a valid Ethiopian phone number (e.g. 0911234567)';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 18),

                          // 3. Grade Selection
                          Text(
                            isAm ? 'የሚማሩበት ክፍል (Grade)' : 'Grade Level',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [9, 10, 11, 12].map((g) {
                              final bool isSelected = _selectedGrade == g;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedGrade = g;
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    margin: const EdgeInsets.symmetric(horizontal: 3),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    decoration: BoxDecoration(
                                      color: isSelected ? const Color(0xFF0284C7) : inputFillColor,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected ? const Color(0xFF0284C7) : borderColor,
                                        width: isSelected ? 2 : 1,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'Grade $g',
                                        style: TextStyle(
                                          fontSize: 13,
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

                          // Stream Selection for Grade 11 & 12
                          if (_selectedGrade >= 11) ...[
                            const SizedBox(height: 16),
                            Text(
                              isAm ? 'የትምህርት ዘርፍ (Stream)' : 'Academic Stream',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () => setState(() => _selectedStream = 'Natural'),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 11),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: _selectedStream == 'Natural'
                                            ? const Color(0xFF0284C7)
                                            : inputFillColor,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: _selectedStream == 'Natural'
                                              ? const Color(0xFF0284C7)
                                              : borderColor,
                                        ),
                                      ),
                                      child: Text(
                                        isAm ? 'የተፈጥሮ ሳይንስ (Natural)' : 'Natural Science',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                          color: _selectedStream == 'Natural' ? Colors.white : textColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => setState(() => _selectedStream = 'Social'),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 11),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: _selectedStream == 'Social'
                                            ? const Color(0xFF0284C7)
                                            : inputFillColor,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: _selectedStream == 'Social'
                                              ? const Color(0xFF0284C7)
                                              : borderColor,
                                        ),
                                      ),
                                      child: Text(
                                        isAm ? 'የማህበራዊ ሳይንስ (Social)' : 'Social Science',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                          color: _selectedStream == 'Social' ? Colors.white : textColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],

                          const SizedBox(height: 18),

                          // 4. Password Input
                          Text(
                            isAm ? 'የይለፍ ቃል (Password)' : 'Password',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: textColor),
                            decoration: InputDecoration(
                              hintText: isAm ? 'ቢያንስ 4 ፊደላት ወይም ቁጥሮች' : 'At least 4 characters',
                              hintStyle: TextStyle(fontSize: 13, color: subtitleColor),
                              filled: true,
                              fillColor: inputFillColor,
                              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 22, color: Color(0xFF0284C7)),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  color: subtitleColor,
                                  size: 20,
                                ),
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderColor)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderColor)),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF0284C7), width: 2)),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().length < 4) {
                                return isAm ? 'የይለፍ ቃል ቢያንስ 4 ፊደላት ይሁን' : 'Password must be >= 4 chars';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 18),

                          // 5. Confirm Password Input
                          Text(
                            isAm ? 'የይለፍ ቃል ማረጋገጫ' : 'Confirm Password',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _confirmPasswordController,
                            obscureText: _obscureConfirm,
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: textColor),
                            decoration: InputDecoration(
                              hintText: isAm ? 'የይለፍ ቃሉን ደግመው ያስገቡ' : 'Re-enter your password',
                              hintStyle: TextStyle(fontSize: 13, color: subtitleColor),
                              filled: true,
                              fillColor: inputFillColor,
                              prefixIcon: const Icon(Icons.lock_reset_rounded, size: 22, color: Color(0xFF0284C7)),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  color: subtitleColor,
                                  size: 20,
                                ),
                                onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderColor)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: borderColor)),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF0284C7), width: 2)),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return isAm ? 'የይለፍ ቃሉን ደግመው ያስገቡ' : 'Please re-enter password';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 22),

                          // Package Info Box
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.info_outline_rounded, color: Color(0xFF0284C7), size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      isAm ? 'የኢትዮ ኮንሰፕት ሴንተር ፓኬጅ መረጃ' : 'Ethio Concept Center Package Information',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: textColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  isAm
                                      ? '• የሁሉም ክፍሎች እና የትምህርት አይነቶች ምዕራፍ 1 (Unit 1) ለሙከራ 100% ነፃ ነው።\n'
                                        '• ሙሉ የክፍል ፓኬጆችን በመክፈት ከምዕራፍ 2 ጀምሮ ያሉትን ጥያቄዎችና ኖቶች መጠቀም ይችላሉ።\n'
                                        '• ምዝገባዎን ሲያጠናቅቁ በቀጥታ ወደ ትምህርት ገጽ ማለፍ ይችላሉ።'
                                      : '• Unit 1 for all subjects & grades is 100% FREE forever for trial.\n'
                                        '• Full Grade Packages unlock Unit 2+ across all curriculum subjects.\n'
                                        '• Complete your registration to start practicing and learning immediately.',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11.5,
                                    height: 1.45,
                                    fontWeight: FontWeight.w500,
                                    color: subtitleColor,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Submit Action Button
                          SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _handleRegister,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0284C7),
                                foregroundColor: Colors.white,
                                elevation: 2,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                                    )
                                  : Text(
                                      isAm ? 'ምዝገባውን አጠናቅቅና ጀምር' : 'Complete Registration & Get Started',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14.5,
                                      ),
                                    ),
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Switch to Login Button
                          Center(
                            child: TextButton.icon(
                              onPressed: _navigateToLogin,
                              icon: const Icon(Icons.login_rounded, size: 18, color: Color(0xFF0284C7)),
                              label: Text(
                                isAm ? 'አካውንት አለዎት? ይግቡ (Sign In)' : 'Already have an account? Sign In',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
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
            ),
          ),
        ),
      ),
    );
  }
}
