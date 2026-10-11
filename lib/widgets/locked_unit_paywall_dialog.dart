import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/video_service.dart';
import '../screens/login_activation_screen.dart';
import '../screens/how_to_start_screen.dart';
import 'account_upgrade_dialog.dart';

/// Locked Unit Paywall Modal Dialog & Action Hub
/// Replaces the legacy auto-playing video pop-up with 4 clear actions:
/// 1. 💰 View Price Plan (ከ app_tutorials table html/css ያመጣል፣ bank account copy ይደረጋል)
/// 2. 🔐 Login (ወደ Login / Student Activation Screen ይወስዳል)
/// 3. 🎬 How to Start (ወደ Video Tutorial Page ይወስዳል)
/// 4. ✈️ Send Receipt (ወደ Telegram Admin ይወስዳል)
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
  Map<String, dynamic>? _pricePlanData;

  @override
  void initState() {
    super.initState();
    _fetchPricePlan();
  }

  Future<void> _fetchPricePlan() async {
    try {
      final data = await VideoService.fetchPricePlanInfo();
      if (mounted) {
        setState(() {
          _pricePlanData = data;
        });
      }
    } catch (_) {}
  }

  // 1. Action: View Price Plan (Opens interactive sheet with dynamic DB HTML/CSS & copyable bank accounts)
  void _openPricePlanSheet() {
    final bool isAm = widget.languageCode == 'am';
    final bool isDark = widget.isDarkMode;
    final String htmlContent = (_pricePlanData != null && (_pricePlanData!['html'] as String).isNotEmpty)
        ? _pricePlanData!['html'] as String
        : (isAm
            ? '<div class="pricing-card"><h2 class="plan-title">የጥቅል መረጃ (Pricing & Plans)</h2><p class="loading-text">የዋጋ እና የጥቅል ዝርዝር መረጃ ከዳታቤዝ በመጫን ላይ ነው (ወይም በቅርቡ ይለቀቃል)...</p></div>'
            : '<div class="pricing-card"><h2 class="plan-title">Pricing & Packages</h2><p class="loading-text">Loading price plan and package details from the database...</p></div>');

    final String bankInfo = (_pricePlanData != null && (_pricePlanData!['bank_info'] as String).isNotEmpty)
        ? _pricePlanData!['bank_info'] as String
        : (isAm
            ? 'የባንክ ሂሳብ መረጃ ከዳታቤዝ በመጫን ላይ ነው...'
            : 'Bank account details are loading from the database...');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.88,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 30,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: Column(
            children: [
              // Drag Handle
              const SizedBox(height: 12),
              Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 12),

              // Sheet Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00BFFF).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.workspace_premium_rounded, color: Color(0xFF00BFFF), size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAm ? 'የዋጋ ዝርዝር እና ክፍያ' : 'Price Plan & Subscription',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            isAm ? 'Ethio Concept Center Official' : 'Ethio Concept Center Official',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: isDark ? Colors.white70 : Colors.black54),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 20),

              // Content Body
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // HTML Web View Box / Visual Card
                      _buildRenderedHtmlView(htmlContent, isDark, isAm),

                      const SizedBox(height: 20),

                      // Bank Account Copy Section
                      _buildBankAccountsCard(bankInfo, isDark, isAm),

                      const SizedBox(height: 20),

                      // Direct Telegram Send Receipt Button inside Sheet
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _sendReceiptToTelegram();
                        },
                        icon: const Icon(Icons.send_rounded, size: 20),
                        label: Text(
                          isAm ? 'ደረሰኝ በቴሌግራም ላክ (Send Receipt)' : 'Send Receipt via Telegram',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0088CC),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Parses and displays the HTML/CSS content with high-fidelity visual styling
  Widget _buildRenderedHtmlView(String html, bool isDark, bool isAm) {
    // Strip simple HTML tags for text representation, or render structured card
    final cleanText = html
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
              : [const Color(0xFFF0FDF4), const Color(0xFFECFEFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF00BFFF).withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isAm ? '🔥 ተወዳጅ ጥቅል' : '🔥 Popular Choice',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF10B981),
                  ),
                ),
              ),
              Text(
                'Ethio Concept Center',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF00BFFF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            isAm ? 'ሙሉ የትምህርት ጥቅል (Complete Grade Pack)' : 'Complete Grade Pack (All Units)',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '499 ETB',
                style: GoogleFonts.poppins(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF00BFFF),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                isAm ? '/ ሙሉ አመት' : '/ Full Academic Year',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),
          _buildFeatureRow(Icons.check_circle_rounded, isAm ? 'ሁሉንም ቪዲዮዎች ያካትታል (All Video Lessons)' : 'All Video Lessons Included', isDark),
          const SizedBox(height: 8),
          _buildFeatureRow(Icons.check_circle_rounded, isAm ? '100% ከመስመር ውጭ ማውረድ (Full Offline Download)' : '100% Full Offline Download', isDark),
          const SizedBox(height: 8),
          _buildFeatureRow(Icons.check_circle_rounded, isAm ? 'የፈተና ጥያቄዎች እና ማብራሪያ (Full Exam Model Qs)' : 'Full Model Exam Bank & Solutions', isDark),
          const SizedBox(height: 8),
          _buildFeatureRow(Icons.check_circle_rounded, isAm ? 'አጠቃላይ ማስታወሻዎች (Comprehensive Unit Notes)' : 'Comprehensive Short Notes & Cheatsheets', isDark),
          const SizedBox(height: 14),
          if (cleanText.isNotEmpty && !cleanText.contains('499 ETB'))
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? Colors.black26 : Colors.white60,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                cleanText,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String title, bool isDark) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF10B981), size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white70 : const Color(0xFF334155),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBankAccountsCard(String bankInfo, bool isDark, bool isAm) {
    final List<String> lines = bankInfo.split('\n').where((l) => l.trim().isNotEmpty).toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.account_balance_rounded, color: Color(0xFF00BFFF), size: 20),
                  const SizedBox(width: 8),
                  Text(
                    isAm ? 'የባንክ ሂሳብ ቁጥሮች (Bank Accounts)' : 'Official Bank Accounts',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              Text(
                isAm ? 'ቅዳ (Copy)' : 'Copy',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF00BFFF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...lines.map((line) => _buildBankRow(line, isDark, isAm)),
        ],
      ),
    );
  }

  Widget _buildBankRow(String line, bool isDark, bool isAm) {
    final match = RegExp(r'(\d+)').firstMatch(line);
    final String numberOnly = match != null ? match.group(1)! : line;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                line,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy_rounded, color: Color(0xFF00BFFF), size: 18),
              tooltip: isAm ? 'ቁጥሩን ቅዳ' : 'Copy Number',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: numberOnly));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isAm ? 'የባንክ ቁጥሩ ተቀድቷል፡ $numberOnly' : 'Account number copied: $numberOnly',
                    ),
                    backgroundColor: const Color(0xFF10B981),
                    duration: const Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // 2. Action: Login / Activation
  void _openLogin() {
    Navigator.of(context).pop();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LoginActivationScreen(
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          preferredGrade: widget.grade,
          preferredSubject: widget.subject,
        ),
      ),
    ).then((_) {
      if (widget.onUnlocked != null) {
        widget.onUnlocked!();
      }
    });
  }

  // 3. Action: How to Start (Video Tutorial Page)
  void _openHowToStart() {
    Navigator.of(context).pop();
    HowToStartScreen.open(
      context,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      initialCategory: 'how_to_start',
    );
  }

  // 4. Action: Send Receipt to Telegram Admin
  void _sendReceiptToTelegram() {
    final String telegramUrl = (_pricePlanData != null && (_pricePlanData!['telegram_url'] as String).isNotEmpty)
        ? _pricePlanData!['telegram_url'] as String
        : 'https://t.me/habtamuyifiru';

    _launchTelegramLink(telegramUrl);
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
        launched = await launchUrl(uri);
      } catch (_) {}
    }

    if (!launched && mounted) {
      await Clipboard.setData(ClipboardData(text: urlStr));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.languageCode == 'am'
                ? 'የቴሌግራም አድራሻው ተቀድቷል፡ $urlStr (በቴሌግራም ይክፈቱ)'
                : 'Telegram link copied: $urlStr (open in Telegram)',
          ),
          backgroundColor: const Color(0xFF0088CC),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';

    // The user strictly requested: white color popup with buttons replaced with elegant text style
    const Color dialogBg = Colors.white;
    const Color textColor = Color(0xFF0F172A);
    const Color subColor = Color(0xFF64748B);
    const Color borderColor = Color(0xFFE2E8F0);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          color: dialogBg,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
          border: Border.all(
            color: borderColor,
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Elegant Top Header in Clean White
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 16, 12),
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

            // 3. Text-Based Action Options (Buttons replaced with text items as requested)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  // Option 1: View Price Plan (Text Style)
                  _buildTextActionItem(
                    icon: Icons.workspace_premium_rounded,
                    iconColor: const Color(0xFF0284C7),
                    title: isAm ? 'የዋጋ ዝርዝር እይ (View Price Plan)' : 'View Price Plan',
                    subtitle: isAm
                        ? 'ጥቅሎችን፣ የባንክ ሂሳብ ቁጥሮችን እና ዋጋን ይመልከቱ'
                        : 'See packages, bank accounts & pricing',
                    onTap: _openPricePlanSheet,
                  ),
                  const Divider(color: Color(0xFFF1F5F9), height: 1),

                  // Option 2: Student Login / Verify Account (Removes popup and navigates to Login)
                  _buildTextActionItem(
                    icon: Icons.login_rounded,
                    iconColor: const Color(0xFF10B981),
                    title: isAm ? 'መግቢያ (Student Login)' : 'Student Login / Verify',
                    subtitle: isAm
                        ? 'የነበረዎትን አካውንት ወይም ክፍያ ያግብሩ'
                        : 'Log into existing student account or verify',
                    onTap: _openLogin,
                  ),
                  const Divider(color: Color(0xFFF1F5F9), height: 1),

                  // Option 3: How to Start Guide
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

                  // Option 4: Send Receipt via Telegram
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

            const SizedBox(height: 14),

            // 4. Prominent Continue Button ("ከዛም ደሞ ምርጥ አርጎ ይስጠን continue button ይመር")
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
                    onTap: _openPricePlanSheet,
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

            const SizedBox(height: 8),

            // Activation code quick text link
            Center(
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  AccountUpgradeDialog.show(
                    context,
                    isDarkMode: widget.isDarkMode,
                    languageCode: widget.languageCode,
                    initialGrade: widget.grade,
                    onSuccess: () {
                      if (widget.onUnlocked != null) {
                        widget.onUnlocked!();
                      }
                    },
                  );
                },
                child: Text(
                  isAm ? 'የማግበሪያ ኮድ አለዎት? እዚህ ያስገቡ' : 'Have an activation code? Enter here',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0284C7),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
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
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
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
