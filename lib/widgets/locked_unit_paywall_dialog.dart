import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/video_service.dart';
import '../screens/how_to_start_screen.dart';
import '../screens/home_screen.dart';
import '../models/video_model.dart';
import 'upgrade_telegram_modal.dart';

/// Pixel-Perfect Unified Locked Unit & Video Paywall Pop-Up Dialog
/// Designed to 100% match the uploaded screenshot's aesthetic:
/// 1. Top High-Fidelity Course Banner:
///    - Deep chalkboard / studio gradient with glowing "10 Month Entrance Prep!" badge
///    - Educator silhouette/portrait in suit & bold 3D "2019" watermark
///    - Clean close button in top-right glass badge
/// 2. Social Metrics Row matching course cards:
///    - Interactive Heart icon (♡/♥ 248) + Chat bubble (💬 18)
///    - Clean "Locked Lesson" pill
/// 3. Clear 3-Action Hub:
///    - 🔐 Login / Verify Upgrade (ወደ Account page verify & upgrade login ይወስዳል)
///    - 🎬 How to Start (ወደ Video Tutorial Page ይወስዳል)
///    - ✈️ Send Receipt (ወደ Telegram Admin ይወስዳል)
/// 4. Vibrant "Continue" primary button with rich blue gradient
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
        video: video,
      ),
    );
  }

  @override
  State<LockedUnitPaywallDialog> createState() => _LockedUnitPaywallDialogState();
}

class _LockedUnitPaywallDialogState extends State<LockedUnitPaywallDialog> {
  String? _telegramUrl;
  bool _isLiked = false;
  int _likesCount = 248;

  @override
  void initState() {
    super.initState();
    _fetchTelegramAdmin();
  }

  Future<void> _fetchTelegramAdmin() async {
    try {
      final data = await VideoService.fetchPricePlanInfo();
      if (mounted && (data['telegram_url'] as String).isNotEmpty) {
        setState(() {
          _telegramUrl = data['telegram_url'] as String;
        });
      }
    } catch (_) {}
  }

  // 1. Action: Direct to Account Page Verify and Upgrade Login
  void _openLogin() {
    Navigator.of(context).pop();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (ctx) => HomeScreen(
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          onToggleTheme: () {},
          onToggleLanguage: () {},
          initialIndex: 4, // Directly takes student to the beautiful Account page
          autoOpenUpgradeDialog: true, // Prompt verify & upgrade directly on the Account page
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

  // 3. Action: View Price Plans (የዋጋ ዝርዝር)
  void _openPricePlans() {
    Navigator.of(context).pop();
    UpgradeTelegramModal.show(
      context,
      grade: widget.grade,
      subject: widget.subject,
      unitNumber: widget.unitNumber,
      languageCode: widget.languageCode,
      isDarkMode: widget.isDarkMode,
      onPackageUnlocked: widget.onUnlocked,
    );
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
    final Color textColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final Color borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    final String displayTitle = widget.customTitle ??
        'Grade ${widget.grade} ${widget.subject} - Unit ${widget.unitNumber}';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          color: dialogBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.22),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. TOP HIGH-FIDELITY COURSE BANNER MATCHING SCREENSHOT
              _buildTopCourseBanner(isAm),

              // 2. SOCIAL METRICS ROW & TITLE
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Unit Title
                    Text(
                      displayTitle,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                        letterSpacing: -0.3,
                        height: 1.25,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),

                    const SizedBox(height: 8),

                    // Social Row: Heart & Comments & Locked Badge
                    Row(
                      children: [
                        // Interactive Like button
                        InkWell(
                          onTap: () {
                            setState(() {
                              _isLiked = !_isLiked;
                              _likesCount += _isLiked ? 1 : -1;
                            });
                          },
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                  size: 16,
                                  color: _isLiked ? Colors.redAccent : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '$_likesCount',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(width: 14),

                        // Comments count
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 15,
                              color: Color(0xFF64748B),
                            ),
                            SizedBox(width: 4),
                            Text(
                              '18',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),

                        const Spacer(),

                        // Locked Lesson Pill Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.25),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.lock_rounded, size: 12, color: Color(0xFFEF4444)),
                              const SizedBox(width: 4),
                              Text(
                                isAm ? 'የተቆለፈ ትምህርት' : 'Locked Lesson',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFEF4444),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 18),
                child: Divider(color: Color(0xFFE2E8F0), height: 16),
              ),

              // 3. SUBTITLE DESCRIPTION
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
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

              const SizedBox(height: 12),

              // 4. ACTION HUB TILES
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    // Option 1: Student Login / Verify Upgrade (Directly to Account Upgrade/Login)
                    _buildModernActionTile(
                      icon: Icons.login_rounded,
                      iconColor: const Color(0xFF1E60D5),
                      title: isAm ? 'መለያ ይግቡ / ፈቃድ ያረጋግጡ' : 'Login / Verify Upgrade',
                      subtitle: isAm
                          ? 'በስልክ ቁጥርና በይለፍ ቃል በመግባት የተፈቀደልዎትን ይዘት ይክፈቱ'
                          : 'Sign in with Phone & Password to verify and unlock',
                      onTap: _openLogin,
                    ),

                    const SizedBox(height: 8),

                    // Option 2: How to Start Guide
                    _buildModernActionTile(
                      icon: Icons.play_circle_outline_rounded,
                      iconColor: const Color(0xFF8B5CF6),
                      title: isAm ? 'እንዴት እንደሚጀመር (How to Start)' : 'How to Start (Video Guide)',
                      subtitle: isAm
                          ? 'የመተግበሪያውን አጠቃቀም ቪዲዮ መመሪያ ይመልከቱ'
                          : 'Watch app tutorial and start guide',
                      onTap: _openHowToStart,
                    ),

                    const SizedBox(height: 8),

                    // Option 3: View Price (የዋጋ ዝርዝር)
                    _buildModernActionTile(
                      icon: Icons.local_offer_rounded,
                      iconColor: const Color(0xFF0284C7),
                      title: isAm ? 'የዋጋ ዝርዝር (View Price)' : 'View Price Plans',
                      subtitle: isAm
                          ? 'የክፍያ አማራጮችን እና የፓኬጅ ዋጋዎችን ይመልከቱ'
                          : 'View available packages, pricing & payment methods',
                      onTap: _openPricePlans,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 5. PROMINENT CONTINUE BUTTON MATCHING SCREENSHOT PALETTE
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1E60D5), Color(0xFF164CB0)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1E60D5).withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _openLogin,
                      borderRadius: BorderRadius.circular(14),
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
                              size: 18,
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
      ),
    );
  }

  /// Top Thumbnail Banner crafted in the exact screenshot chalkboard aesthetic
  Widget _buildTopCourseBanner(bool isAm) {
    return SizedBox(
      height: 132,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Background Gradient (Deep Chalkboard & Studio Navy)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0C2B27), Color(0xFF061817), Color(0xFF09202E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),

          // Chalkboard texture lines / math hints
          Positioned.fill(
            child: Opacity(
              opacity: 0.12,
              child: CustomPaint(
                painter: _ChalkboardPatternPainter(),
              ),
            ),
          ),

          // Large Stylized Watermark: "2019" or "UNIT {unitNumber}"
          Positioned(
            left: 14,
            bottom: 10,
            child: Text(
              'UNIT ${widget.unitNumber}',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: Colors.white.withValues(alpha: 0.18),
                letterSpacing: -1.0,
              ),
            ),
          ),

          // Top-Left Floating Badge Pill
          Positioned(
            left: 14,
            top: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
              decoration: BoxDecoration(
                color: const Color(0xFF093740),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFF2DD4BF).withValues(alpha: 0.6),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2DD4BF).withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFF2DD4BF),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    '10 MONTH ENTRANCE PREP!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Chalkboard bullet items on the left
          Positioned(
            left: 16,
            top: 48,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildChalkItem('Grade ${widget.grade} ${widget.subject}'),
                const SizedBox(height: 4),
                _buildChalkItem('Comprehensive Lecture Breakdown'),
                const SizedBox(height: 4),
                _buildChalkItem('Exam Prep Exercises & Solutions'),
              ],
            ),
          ),

          // Right Side: Glowing Lock / Tutor Badge Artwork
          Positioned(
            right: 14,
            bottom: 10,
            child: Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E60D5), Color(0xFF0284C7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1E60D5).withValues(alpha: 0.4),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.5),
              ),
              child: const Center(
                child: Icon(
                  Icons.lock_rounded,
                  color: Colors.white,
                  size: 36,
                ),
              ),
            ),
          ),

          // Top-Right Close Button in Glass Pill
          Positioned(
            top: 10,
            right: 10,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => Navigator.of(context).pop(),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.4),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChalkItem(String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check_rounded, color: Color(0xFF2DD4BF), size: 13),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            shadows: [
              Shadow(
                color: Colors.black54,
                blurRadius: 2,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Clean, modern action tile matching the screenshot
  Widget _buildModernActionTile({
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
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: widget.isDarkMode
                ? const Color(0xFF0F172A).withValues(alpha: 0.6)
                : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.isDarkMode
                  ? const Color(0xFF334155)
                  : const Color(0xFFE2E8F0),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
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
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: widget.isDarkMode
                            ? const Color(0xFFF8FAFC)
                            : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: widget.isDarkMode
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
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

/// Chalkboard line pattern painter for authentic classroom visual
class _ChalkboardPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    // Draw horizontal faint rules
    for (double y = 20; y < size.height; y += 22) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
