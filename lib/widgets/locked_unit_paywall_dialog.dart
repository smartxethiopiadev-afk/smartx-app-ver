// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/video_service.dart';
import '../screens/how_to_start_screen.dart';
import '../screens/login_activation_screen.dart';

/// Locked Unit Paywall Modal Dialog & Action Hub
///
/// Features:
/// 1. Top Header: Clean lock icon, Title & Close button.
/// 2. Middle: Clear explanation text + Prominent "View Price Plan" button
///    (With modern gradient, border-radius, elevation).
/// 3. Below Price Plan:
///    - "How to Start (Video Guide)"
///    - "Send Receipt to Admin"
/// 4. Bottom: "Already have an account? Login" (IN TEXT ONLY, NOT A BUTTON).
/// 5. View Price Plan Bottom Sheet:
///    - Renders HTML and CSS fetched dynamically from the database (`app_tutorials` table).
///    - ZERO hardcoded sample data.
///    - Copyable official bank accounts if provided in database.
///    - Send Receipt via Telegram action.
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
      barrierColor: Colors.black.withValues(alpha: 0.72),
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
  bool _isLoadingPrice = false;
  String? _telegramUrl;

  @override
  void initState() {
    super.initState();
    _fetchPricePlanAndAdmin();
  }

  Future<void> _fetchPricePlanAndAdmin() async {
    setState(() => _isLoadingPrice = true);
    try {
      final data = await VideoService.fetchPricePlanInfo();
      if (mounted) {
        setState(() {
          _pricePlanData = data;
          _isLoadingPrice = false;
          if ((data['telegram_url'] as String).isNotEmpty) {
            _telegramUrl = data['telegram_url'] as String;
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingPrice = false);
      }
    }
  }

  // 1. Action: View Price Plan (Opens interactive sheet with dynamic DB HTML & CSS)
  void _openPricePlanSheet() {
    final bool isAm = widget.languageCode == 'am';
    final bool isDark = widget.isDarkMode;

    final String htmlContent = (_pricePlanData != null && (_pricePlanData!['html'] as String).isNotEmpty)
        ? _pricePlanData!['html'] as String
        : '';

    final String bankInfo = (_pricePlanData != null && (_pricePlanData!['bank_info'] as String).isNotEmpty)
        ? _pricePlanData!['bank_info'] as String
        : '';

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
                        color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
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
                            isAm ? 'የዋጋ ዝርዝር እና ክፍያ' : 'Price Plan & Subscription',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Ethio Concept Center Official',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        color: isDark ? Colors.white70 : Colors.black54,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 20),

              // Dynamic HTML/CSS Body
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Renders HTML & CSS loaded from Database without any hardcoded sample data!
                      HtmlPricePlanRenderer(
                        htmlContent: htmlContent,
                        isDarkMode: isDark,
                        languageCode: widget.languageCode,
                        isLoading: _isLoadingPrice,
                        onContactAdmin: () {
                          Navigator.of(ctx).pop();
                          _sendReceiptToTelegram();
                        },
                      ),

                      // Bank Account Copy Section (Displayed only if set in database)
                      if (bankInfo.trim().isNotEmpty) ...[
                        const SizedBox(height: 20),
                        _buildBankAccountsCard(bankInfo, isDark, isAm),
                      ],

                      const SizedBox(height: 20),

                      // Send Receipt via Telegram Button
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _sendReceiptToTelegram();
                        },
                        icon: const Icon(Icons.send_rounded, size: 20),
                        label: Text(
                          isAm
                              ? 'ደረሰኝ በቴሌግራም ላክ (Send Receipt)'
                              : 'Send Receipt via Telegram',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0088CC),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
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

  // 4. Action: Student Login (Navigates directly to Student Login screen, NOT a button)
  void _openLogin() {
    Navigator.of(context).pop();
    LoginActivationScreen.push(
      context,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      preferredGrade: widget.grade,
      preferredSubject: widget.subject,
    ).then((res) {
      if (res == true && widget.onUnlocked != null) {
        widget.onUnlocked!();
      }
    });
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
    final bool isDark = widget.isDarkMode;

    final Color dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
    final Color borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440),
        decoration: BoxDecoration(
          color: dialogBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.20),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // =================================================================
            // 1. TOP HEADER: Clean Lock Icon, Title & Close Button
            // =================================================================
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.12),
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
                    icon: Icon(
                      Icons.close_rounded,
                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      size: 22,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            Divider(color: borderColor, height: 1),

            // =================================================================
            // 2. MIDDLE TEXT: Explains that this unit is locked
            // =================================================================
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
              child: Text(
                widget.customSubtitle ??
                    (isAm
                        ? 'ይህ ምዕራፍ የተቆለፈ ነው። ሙሉውን የትምህርት ይዘት፣ ቪዲዮዎችንና ፈተናዎችን ለማግኘት የዋጋ ዝርዝሩን ይመልከቱ፡'
                        : 'This unit is locked. Check our flexible price plans to unlock full video lessons, notes, and exams:'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: subColor,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

            // =================================================================
            // 3. MIDDLE PROMINENT BUTTON: "View Price Plan"
            // (With modern gradient, border-radius, elevation)
            // =================================================================
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF0D2353),
                      Color(0xFF1E3A8A),
                      Color(0xFF0284C7),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.38),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _openPricePlanSheet,
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.workspace_premium_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAm ? 'የዋጋ ዝርዝር እይ (View Price Plan)' : 'View Price Plan',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isAm
                                      ? 'ጥቅሎችንና የክፍያ አማራጮችን ይመልከቱ'
                                      : 'See packages, payment info & features',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: Colors.white,
                            size: 15,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // =================================================================
            // 4. BELOW PRICE VIEW: "How to Start" & "Send Receipt to Admin"
            // =================================================================
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    // How to Start
                    _buildSubActionTile(
                      icon: Icons.play_circle_outline_rounded,
                      iconColor: const Color(0xFF8B5CF6),
                      title: isAm ? 'እንዴት እንደሚጀመር (How to Start)' : 'How to Start (Video Guide)',
                      subtitle: isAm
                          ? 'የመተግበሪያውን አጠቃቀም ቪዲዮ መመሪያ ይመልከቱ'
                          : 'Watch app tutorial and start guide',
                      isDark: isDark,
                      onTap: _openHowToStart,
                    ),

                    Divider(color: borderColor, height: 1),

                    // Send Receipt to Admin
                    _buildSubActionTile(
                      icon: Icons.send_rounded,
                      iconColor: const Color(0xFF0088CC),
                      title: isAm ? 'ደረሰኝ ለአድሚን ላክ (Send Receipt)' : 'Send Receipt to Admin',
                      subtitle: isAm
                          ? 'የከፈሉትን ደረሰኝ በቴሌግራም ለአድሚን ይላኩ'
                          : 'Send payment receipt via Telegram',
                      isDark: isDark,
                      onTap: _sendReceiptToTelegram,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 18),

            // =================================================================
            // 5. IN BELOW: "Have account? Login" (IN TEXT ONLY, NOT USE IN BUTTON)
            // =================================================================
            Center(
              child: GestureDetector(
                onTap: _openLogin,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                  child: RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      text: isAm ? 'አካውንት አለዎት? ' : 'Already have an account? ',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
                      ),
                      children: [
                        TextSpan(
                          text: isAm ? 'ይግቡ (Student Login)' : 'Login here',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            color: const Color(0xFF0284C7),
                            fontWeight: FontWeight.w800,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Clean sub-action row (How to Start, Send Receipt)
  Widget _buildSubActionTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7.5),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBankAccountsCard(String bankInfo, bool isDark, bool isAm) {
    final List<String> lines = bankInfo.split('\n').where((l) => l.trim().isNotEmpty).toList();

    return Container(
      padding: const EdgeInsets.all(16),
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
                  const Icon(Icons.account_balance_rounded, color: Color(0xFF0284C7), size: 19),
                  const SizedBox(width: 8),
                  Text(
                    isAm ? 'የባንክ ሂሳብ ቁጥሮች' : 'Official Bank Accounts',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              Text(
                isAm ? 'ቅዳ (Copy)' : 'Copy',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0284C7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...lines.map((line) => _buildBankRow(line, isDark, isAm)),
        ],
      ),
    );
  }

  Widget _buildBankRow(String line, bool isDark, bool isAm) {
    final match = RegExp(r'(\d+)').firstMatch(line);
    final String numberOnly = match != null ? match.group(1)! : line;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                line,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy_rounded, color: Color(0xFF0284C7), size: 17),
              tooltip: isAm ? 'ቁጥሩን ቅዳ' : 'Copy Number',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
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
}

/// Dynamic HTML & CSS Renderer for Price Plan
/// Parses HTML tags, CSS styles, background colors, and border-radiuses
/// without relying on hardcoded sample data!
class HtmlPricePlanRenderer extends StatelessWidget {
  final String htmlContent;
  final bool isDarkMode;
  final String languageCode;
  final bool isLoading;
  final VoidCallback onContactAdmin;

  const HtmlPricePlanRenderer({
    super.key,
    required this.htmlContent,
    required this.isDarkMode,
    required this.languageCode,
    required this.isLoading,
    required this.onContactAdmin,
  });

  @override
  Widget build(BuildContext context) {
    final bool isAm = languageCode == 'am';

    if (isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: CircularProgressIndicator(color: Color(0xFF0284C7)),
        ),
      );
    }

    final trimmed = htmlContent.trim();

    // If database does not yet have price_plan_html, display clean invitation card
    // (NO hardcoded fake pricing or sample academy data!)
    if (trimmed.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDarkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.info_outline_rounded, color: Color(0xFF0284C7), size: 28),
            ),
            const SizedBox(height: 12),
            Text(
              isAm ? 'የዋጋ ዝርዝር መረጃ' : 'Price Plan Details',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: isDarkMode ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isAm
                  ? 'የዋጋ ዝርዝር መረጃዎች በቀጥታ ከዳታቤዝ ውስጥ ይጫናሉ። የቅርብ ጊዜ የክፍያ አማራጮችን ለማግኘት እባክዎ አድሚኑን በቴሌግራም ያነጋግሩ።'
                  : 'Subscription price plans are loaded directly from the database. Please contact the administrator via Telegram for current package options and instant activation.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                height: 1.45,
              ),
            ),
          ],
        ),
      );
    }

    // Parse HTML components dynamically
    final parsedCards = _parseHtmlToCards(trimmed, isDarkMode);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: parsedCards,
    );
  }

  List<Widget> _parseHtmlToCards(String html, bool isDark) {
    final List<Widget> widgets = [];

    // Extract title/header if present (<h1...>, <h2...>, etc.)
    final h1Match = RegExp(r'<h1[^>]*>(.*?)<\/h1>', caseSensitive: false).firstMatch(html);
    if (h1Match != null) {
      final headerText = _stripHtml(h1Match.group(1)!);
      widgets.add(
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            headerText,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    // Extract plan cards or sections (<div class="plan-card"...> or <div class="card"...>)
    final cardMatches = RegExp(
      r'<div[^>]*class=["\x27]([^"\x27]*plan-card[^"\x27]*|[^"\x27]*card[^"\x27]*|[^"\x27]*pricing[^"\x27]*)[^"\x27]*["\x27][^>]*>(.*?)<\/div>',
      caseSensitive: false,
      dotAll: true,
    ).allMatches(html);

    if (cardMatches.isNotEmpty) {
      for (final match in cardMatches) {
        final classAttr = match.group(1) ?? '';
        final innerHtml = match.group(2) ?? '';
        widgets.add(_buildParsedPlanCard(innerHtml, classAttr, isDark));
        widgets.add(const SizedBox(height: 14));
      }
    } else {
      // General HTML block parser: strip script/styles and render clean formatted text blocks
      final clean = html
          .replaceAll(RegExp(r'<style[^>]*>.*?<\/style>', caseSensitive: false, dotAll: true), '')
          .replaceAll(RegExp(r'<script[^>]*>.*?<\/script>', caseSensitive: false, dotAll: true), '');

      final paragraphs = clean
          .split(RegExp(r'<\/?(?:div|p|h\d|li|br)[^>]*>', caseSensitive: false))
          .map((s) => _stripHtml(s).trim())
          .where((s) => s.isNotEmpty)
          .toList();

      widgets.add(
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: paragraphs.map((text) {
              final isBullet = text.startsWith('✓') || text.startsWith('•') || text.startsWith('-');
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isBullet)
                      const Padding(
                        padding: EdgeInsets.only(right: 8, top: 2),
                        child: Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 16),
                      ),
                    Expanded(
                      child: Text(
                        text.replaceAll(RegExp(r'^[✓•\-]\s*'), ''),
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.white70 : const Color(0xFF334155),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      );
    }

    return widgets;
  }

  Widget _buildParsedPlanCard(String cardHtml, String classNames, bool isDark) {
    final bool isFeatured = classNames.toLowerCase().contains('featured');

    // Extract custom CSS background and border-radius from inline styles or classes
    final double? customRadius = _extractBorderRadius(cardHtml);
    final Color? customBg = _extractHexColor(cardHtml);

    // Extract Badge (<div class="badge">...</div> or <span class="badge">)
    String? badgeText;
    Color? badgeBg;
    final badgeMatch = RegExp(r'<[^>]*class=["\x27][^"\x27]*badge[^"\x27]*["\x27][^>]*>(.*?)<\/[^>]+>', caseSensitive: false).firstMatch(cardHtml);
    if (badgeMatch != null) {
      badgeText = _stripHtml(badgeMatch.group(1)!);
      badgeBg = _extractHexColor(badgeMatch.group(0)!);
    }

    // Extract Title (<div class="plan-name">, <h2>, <h3>)
    String? title;
    final titleMatch = RegExp(r'<[^>]*class=["\x27][^"\x27]*(?:plan-name|plan-title|title)[^"\x27]*["\x27][^>]*>(.*?)<\/[^>]+>', caseSensitive: false).firstMatch(cardHtml) ??
        RegExp(r'<h[23][^>]*>(.*?)<\/h[23]>', caseSensitive: false).firstMatch(cardHtml);
    if (titleMatch != null) {
      title = _stripHtml(titleMatch.group(1)!);
    }

    // Extract Price (<div class="price">, <span>...)
    String? price;
    Color? priceColor;
    final priceMatch = RegExp(r'<[^>]*class=["\x27][^"\x27]*price[^"\x27]*["\x27][^>]*>(.*?)<\/[^>]+>', caseSensitive: false).firstMatch(cardHtml);
    if (priceMatch != null) {
      price = _stripHtml(priceMatch.group(1)!);
      priceColor = _extractHexColor(priceMatch.group(0)!);
    }

    // Extract List Items (<li>...</li>)
    final liMatches = RegExp(r'<li[^>]*>(.*?)<\/li>', caseSensitive: false, dotAll: true).allMatches(cardHtml);
    final List<String> features = liMatches.map((m) => _stripHtml(m.group(1)!).trim()).where((s) => s.isNotEmpty).toList();

    // Extract Action Button (<a ...>...</a>, <button ...>...</button>, or <div class="*btn*">)
    final btnMatch = RegExp(r'<(?:a|button|div)[^>]*class=["\x27][^"\x27]*(?:action-btn|btn|button|cta)[^"\x27]*["\x27][^>]*>(.*?)<\/(?:a|button|div)>', caseSensitive: false).firstMatch(cardHtml) ??
        RegExp(r'<button[^>]*>(.*?)<\/button>', caseSensitive: false).firstMatch(cardHtml);

    String? btnText;
    Color? btnBg;
    double? btnRadius;
    if (btnMatch != null) {
      btnText = _stripHtml(btnMatch.group(1)!);
      final rawTag = btnMatch.group(0)!;
      btnBg = _extractHexColor(rawTag);
      btnRadius = _extractBorderRadius(rawTag);
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: customBg ??
            (isFeatured
                ? (isDark ? const Color(0xFF0F2B20) : const Color(0xFFF0FDF4))
                : (isDark ? const Color(0xFF1E293B) : Colors.white)),
        borderRadius: BorderRadius.circular(customRadius ?? 18),
        border: Border.all(
          color: isFeatured
              ? const Color(0xFF10B981)
              : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          width: isFeatured ? 1.6 : 1.2,
        ),
        boxShadow: isFeatured
            ? [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: 0.18),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Badge
          if (badgeText != null && badgeText.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: (badgeBg ?? const Color(0xFF10B981)).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  color: badgeBg ?? const Color(0xFF10B981),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],

          // Title
          if (title != null && title.isNotEmpty)
            Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),

          // Price
          if (price != null && price.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              price,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: priceColor ?? const Color(0xFF0284C7),
              ),
            ),
          ],

          if (features.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(color: isDark ? Colors.white12 : Colors.black12, height: 1),
            const SizedBox(height: 12),
            ...features.map((f) => Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          f.replaceAll(RegExp(r'^[✓•\-]\s*'), ''),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isDark ? Colors.white70 : const Color(0xFF334155),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
          ],

          // Custom Button from HTML/CSS (if defined)
          if (btnText != null && btnText.isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onContactAdmin,
                style: ElevatedButton.styleFrom(
                  backgroundColor: btnBg ?? const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(btnRadius ?? 14),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  btnText,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Color? _extractHexColor(String text) {
    final match = RegExp(r'#(?:[0-9a-fA-F]{3}){1,2}\b').firstMatch(text);
    if (match != null) {
      String hex = match.group(0)!.substring(1);
      if (hex.length == 3) {
        hex = hex.split('').map((c) => '$c$c').join();
      }
      final val = int.tryParse('FF$hex', radix: 16);
      if (val != null) return Color(val);
    }
    return null;
  }

  double? _extractBorderRadius(String text) {
    final match = RegExp(r'border-radius:\s*(\d+(?:\.\d+)?)px', caseSensitive: false).firstMatch(text);
    if (match != null) {
      return double.tryParse(match.group(1)!);
    }
    return null;
  }

  String _stripHtml(String html) {
    return html.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
