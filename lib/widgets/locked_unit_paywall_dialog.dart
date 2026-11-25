import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../screens/how_to_start_screen.dart';
import '../screens/home_screen.dart';
import '../models/video_model.dart';
import '../services/offline_manager.dart';
import '../screens/price_plans_screen.dart';

/// Clean, Modern Locked Unit & Video Paywall Pop-Up Dialog
/// Exactly matches the "New design pop up" reference from the user
class LockedUnitPaywallDialog extends StatefulWidget {
  final int grade;
  final String subject;
  final int unitNumber;
  final String? customTitle;
  final String? customSubtitle;
  final bool isDarkMode;
  final String languageCode;
  final VoidCallback? onUnlocked;
  final VideoModel? video;

  const LockedUnitPaywallDialog({
    super.key,
    required this.grade,
    required this.subject,
    required this.unitNumber,
    this.customTitle,
    this.customSubtitle,
    required this.isDarkMode,
    required this.languageCode,
    this.onUnlocked,
    this.video,
  });

  /// Presents the Unified Locked Unit Action Hub Dialog
  static Future<void> show(
    BuildContext context, {
    required int grade,
    required String subject,
    required int unitNumber,
    String? customTitle,
    String? customSubtitle,
    required bool isDarkMode,
    required String languageCode,
    VoidCallback? onUnlocked,
    VideoModel? video,
  }) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (ctx) => LockedUnitPaywallDialog(
        grade: grade,
        subject: subject,
        unitNumber: unitNumber,
        customTitle: customTitle,
        customSubtitle: customSubtitle,
        isDarkMode: isDarkMode,
        languageCode: languageCode,
        onUnlocked: onUnlocked,
        video: video,
      ),
    );
  }

  @override
  State<LockedUnitPaywallDialog> createState() => _LockedUnitPaywallDialogState();
}

class _LockedUnitPaywallDialogState extends State<LockedUnitPaywallDialog> {
  // Action: Direct to Account Page Login / Verify Upgrade
  void _openLogin() {
    Navigator.of(context).pop();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (ctx) => HomeScreen(
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          onToggleTheme: () {},
          onToggleLanguage: () {},
          initialIndex: 4, // Directly takes student to the Account page
          autoOpenUpgradeDialog: true, // Prompt verify & upgrade directly
        ),
      ),
      (route) => false,
    );
  }

  // Action: How to Start (Video Tutorial Page)
  void _openHowToStart() {
    Navigator.of(context).pop();
    HowToStartScreen.open(
      context,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      initialCategory: 'how_to_start',
    );
  }

  // Action: View Price Plans (የዋጋ ዝርዝር)
  Future<void> _openPricePlans() async {
    final bool hasNet = await OfflineManager.isNetworkAvailable();
    if (!mounted) return;
    if (!hasNet) {
      _showOfflineAlert();
      return;
    }

    Navigator.of(context).pop();
    PricePlansScreen.open(
      context,
      grade: widget.grade,
      subject: widget.subject,
      unitNumber: widget.unitNumber,
      isLight: !widget.isDarkMode,
      languageCode: widget.languageCode,
    );
  }

  void _showOfflineAlert() {
    final bool isAm = widget.languageCode == 'am';
    final bool isDark = widget.isDarkMode;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Color(0xFFFEE2E2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.wifi_off_rounded, color: Color(0xFFDC2626), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isAm ? 'ዳታ (ኢንተርኔት) ያብሩ' : 'Turn On Mobile Data',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ),
          ],
        ),
        content: Text(
          isAm
              ? 'የጥቅል ዋጋዎችን ከዳታቤዝ ለማምጣት እና አድሚኑን ለማግኘት እባክዎ የሞባይል ዳታ ወይም ዋይፋይ (Wi-Fi) ያብሩ።'
              : 'An active internet connection is required to fetch real-time pricing plans from the database. Please turn on Mobile Data or Wi-Fi.',
          style: TextStyle(
            fontSize: 13,
            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
              PricePlansScreen.open(
                context,
                grade: widget.grade,
                subject: widget.subject,
                unitNumber: widget.unitNumber,
                isLight: !widget.isDarkMode,
                languageCode: widget.languageCode,
              );
            },
            child: Text(
              isAm ? 'ገጹን ክፈት (የተቀመጠ ዋጋ)' : 'Open Page Anyway',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              isAm ? 'እሺ (ገባኝ)' : 'Got It',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isDark = widget.isDarkMode;

    final Color dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final String displayTitle = widget.customTitle ??
        'Grade ${widget.grade} ${widget.subject} - Unit ${widget.unitNumber}';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 390),
        decoration: BoxDecoration(
          color: dialogBg,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.18),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Right Close Button
            Align(
              alignment: Alignment.topRight,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    color: subColor,
                    size: 20,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 2),

            // Centered Title
            Text(
              displayTitle,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: textColor,
                letterSpacing: -0.2,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),

            const SizedBox(height: 14),

            // Description Paragraph matching screenshot
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                widget.customSubtitle ??
                    (isAm
                        ? 'የክፍል ${widget.grade} ${widget.subject} ምዕራፍ ${widget.unitNumber}ን ይጀምሩ። አካውንትዎን በፍጥነት በመፍጠር እና የትምህርት ግብዓቶችን ለማግኘት ከታች ያለውን አጭር መመሪያ ይመልከቱ። ለመቀጠል ዋጋ ይመልከቱ ወይም ይግቡ።'
                        : 'Get started with Grade ${widget.grade} ${widget.subject} Unit ${widget.unitNumber}. Watch the brief guide below to quickly create your account and access your course resources. View pricing or login to continue.'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
                  height: 1.45,
                  fontWeight: FontWeight.w400,
                ),
                textAlign: TextAlign.center,
              ),
            ),

            const SizedBox(height: 22),

            // 1. PRIMARY BUTTON: "View Pricing and Subscribe" (Solid Green Pill)
            Container(
              height: 50,
              decoration: BoxDecoration(
                color: const Color(0xFF16A34A),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF16A34A).withValues(alpha: 0.32),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _openPricePlans,
                  borderRadius: BorderRadius.circular(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.local_offer_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isAm ? 'የዋጋ ዝርዝር እይና ተመዝገብ' : 'View Pricing and Subscribe',
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // 2. SECONDARY BUTTON: "Have an account? Login here"
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0F172A).withValues(alpha: 0.7)
                    : const Color(0xFFF0FDF4).withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFBAE6FD),
                  width: 1.2,
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _openLogin,
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RichText(
                        textAlign: TextAlign.center,
                        text: TextSpan(
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF0F766E),
                          ),
                          children: [
                            TextSpan(text: isAm ? 'መለያ አለዎት? ' : 'Have an account? '),
                            TextSpan(
                              text: isAm ? 'እዚህ ይግቡ' : 'Login here',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isAm
                            ? 'በነበረዎት ስልክ ቁጥርና የይለፍ ቃል ይግቡ'
                            : 'Sign in with your phone number & password',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // 3. BOTTOM LINK: "How to start with the app"
            Center(
              child: InkWell(
                onTap: _openHowToStart,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Text(
                    isAm ? 'መተግበሪያውን እንዴት መጀመር ይቻላል' : 'How to start with the app',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0F766E),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
