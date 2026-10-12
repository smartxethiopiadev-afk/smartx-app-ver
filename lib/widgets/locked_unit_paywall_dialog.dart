import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/video_service.dart';
import '../screens/how_to_start_screen.dart';
import '../screens/home_screen.dart';
import 'account_upgrade_dialog.dart';

/// Locked Unit Paywall Modal Dialog & Action Hub
/// 1. 🔐 Login / Verify Upgrade (ወደ Account page verify & upgrade login dialog ይወስዳል)
/// 2. 🎬 How to Start (ወደ Video Tutorial Page ይወስዳል)
/// 3. ✈️ Send Receipt (ወደ Telegram Admin ይወስዳል)
/// * Note: All hardcoded / static pricing (499 ETB, price cards) has been completely removed as requested.
class LockedUnitPaywallDialog extends StatefulWidget {
  final int grade;
  final String subject;
  final int unitNumber;
  final String? customTitle;
  final String? customSubtitle;
  final bool isDarkMode;
  final String languageCode;
  final VoidCallback? onUnlocked;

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
  });

  /// Presents the Locked Unit Action Hub Dialog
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
  }) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.78),
      builder: (ctx) => LockedUnitPaywallDialog(
        grade: grade,
        subject: subject,
        unitNumber: unitNumber,
        customTitle: customTitle,
        customSubtitle: customSubtitle,
        isDarkMode: isDarkMode,
        languageCode: languageCode,
        onUnlocked: onUnlocked,
      ),
    );
  }

  @override
  State<LockedUnitPaywallDialog> createState() => _LockedUnitPaywallDialogState();
}

class _LockedUnitPaywallDialogState extends State<LockedUnitPaywallDialog> {
  String? _telegramUrl;

  @override
  void initState() {
    super.initState();
    _fetchTelegramAdmin();
  }

  Future<void> _fetchTelegramAdmin() async {
    try {
      final data = await VideoService.fetchPricePlanInfo();
      if (mounted && data != null && (data['telegram_url'] as String).isNotEmpty) {
        setState(() {
          _telegramUrl = data['telegram_url'] as String;
        });
      }
    } catch (_) {}
  }

  // 1. Action: Direct to Account Page Verify and Upgrade Login
  // "login የሙለውን ሲነካ pop up ላይ ወደ account page verify and upgrade login ይውሰደው እንጂ አሁን ያለው page ድጥፋ"
  void _openLogin() {
    Navigator.of(context).pop();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (ctx) => HomeScreen(
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          onToggleTheme: () {},
          onToggleLanguage: () {},
          initialIndex: 4, // Directly takes student to the beautiful Account page!
          autoOpenUpgradeDialog: true, // Prompt verify & upgrade directly on the Account page!
        ),
      ),
      (route) => false,
    );
  }

  // 2. Action: How to Start (Video Tutorial Page)
  void _openHowToStart() {
    Navigator.of(context).pop();
    HowToStartScreen.open(
      context,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      initialCategory: 'how_to_start',
    );
  }

  // 3. Action: Send Receipt to Telegram Admin
  void _sendReceiptToTelegram() {
    final String targetUrl = (_telegramUrl != null && _telegramUrl!.isNotEmpty)
        ? _telegramUrl!
        : 'https://t.me/habtamuyifiru';

    _launchTelegramLink(targetUrl);
  }

  Future<void> _launchTelegramLink(String urlStr) async {
    final uri = Uri.parse(urlStr);
    bool launched = false;
    try {
      if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!launched) {
        launched = await launchUrl(uri);
      }
    } catch (_) {
      try {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';

    // The user strictly requested: Clean, pure white dialog styling
    const Color dialogBg = Colors.white;
    const Color textColor = Color(0xFF0F172A);
    const Color subColor = Color(0xFF475569);
    const Color borderColor = Color(0xFFE2E8F0);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 450),
        decoration: BoxDecoration(
          color: dialogBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: borderColor, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Modern Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lock_rounded,
                      color: Color(0xFF0284C7),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ethio Concept Center',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0284C7),
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.customTitle ??
                              'Grade ${widget.grade} ${widget.subject} - Unit ${widget.unitNumber}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B), size: 22),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            const Divider(color: borderColor, height: 1),

            // 2. Subtitle Description
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Text(
                widget.customSubtitle ??
                    (isAm
                        ? 'ይህ ምዕራፍ የተቆለፈ ነው። ለመክፈት ከታች ካሉት አማራጮች አንዱን ይምረጡ፡'
                        : 'This unit is locked. Select one of the options below to unlock and continue:'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  color: subColor,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

            // 3. Text-Based Action Options
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  // Option 1: Student Login / Verify Upgrade (Directly to Account Upgrade/Login)
                  _buildTextActionItem(
                    icon: Icons.login_rounded,
                    iconColor: const Color(0xFF0284C7),
                    title: isAm ? 'መለያ ይግቡ / ፈቃድ ያረጋግጡ' : 'Login / Verify Upgrade',
                    subtitle: isAm
                        ? 'በስልክ ቁጥርና በይለፍ ቃል በመግባት የተፈቀደልዎትን ይዘት ይክፈቱ'
                        : 'Sign in with Phone & Password to verify and unlock',
                    onTap: _openLogin,
                  ),
                  const Divider(color: Color(0xFFF1F5F9), height: 1),

                  // Option 2: How to Start Guide
                  _buildTextActionItem(
                    icon: Icons.play_circle_outline_rounded,
                    iconColor: const Color(0xFF8B5CF6),
                    title: isAm ? 'እንዴት እንደሚጀመር (How to Start)' : 'How to Start (Video Guide)',
                    subtitle: isAm
                        ? 'የመተግበሪያውን አጠቃቀም ቪዲዮ መመሪያ ይመልከቱ'
                        : 'Watch app tutorial and start guide',
                    onTap: _openHowToStart,
                  ),
                  const Divider(color: Color(0xFFF1F5F9), height: 1),

                  // Option 3: Send Receipt via Telegram
                  _buildTextActionItem(
                    icon: Icons.send_rounded,
                    iconColor: const Color(0xFF0088CC),
                    title: isAm ? 'ደረሰኝ ላክ (Send Receipt)' : 'Send Receipt to Admin',
                    subtitle: isAm
                        ? 'የከፈሉትን ደረሰኝ በቴሌግራም ለአድሚን ይላኩ'
                        : 'Send payment receipt via Telegram',
                    onTap: _sendReceiptToTelegram,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // 4. Prominent Continue Button (Directs to Account Verify & Login)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.38),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _openLogin,
                    borderRadius: BorderRadius.circular(16),
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isAm ? 'ቀጥል (Continue)' : 'Continue',
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 14.5,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  /// Clean, text-styled action item (Replaces bulky button box with elegant text tile)
  Widget _buildTextActionItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF94A3B8),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
