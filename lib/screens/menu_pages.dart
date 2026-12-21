import '../widgets/modern_app_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/content_support_service.dart';
import 'feedback_report_screen.dart';
import 'price_plans_screen.dart';

const String _kAppVersion = 'v1.0.17 (17)';
const String _kSupportTelegramUrl = 'https://t.me/Ethioconcept_centerteam';

/// Dedicated full-screen Developer Profile & Direct Contact page.
class DeveloperProfilePage extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;

  const DeveloperProfilePage({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  State<DeveloperProfilePage> createState() => _DeveloperProfilePageState();
}

class _DeveloperProfilePageState extends State<DeveloperProfilePage> {
  static const String _developerName = 'Habtamu Yifiru';
  static const String _developerPhone = '0980684388';
  static const String _developerTelegramHandle = '@HabIT_Dev';
  static const String _developerTelegramUrl = 'https://t.me/HabIT_Dev';

  SupportContactConfig _contact = const SupportContactConfig();

  @override
  void initState() {
    super.initState();
    _loadContact();
  }

  Future<void> _loadContact() async {
    final cfg = await ContactService.fetchSupportContact();
    if (!mounted) return;
    setState(() {
      _contact = cfg;
    });
  }

  Future<void> _copyValue(String value, String labelAm, String labelEn) async {
    final isAm = widget.languageCode == 'am';
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAm ? '$labelAm ተቀድቷል፡ $value' : '$labelEn copied: $value',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: const Color(0xFF0F766E),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

    final Color bgColor =
        isLight ? const Color(0xFFF4F7FB) : const Color(0xFF0B1120);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    const Color primaryBlue = Color(0xFF2563EB);
    const Color telegramBlue = Color(0xFF0284C7);
    const Color phoneGreen = Color(0xFF059669);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: buildModernAppBar(
        context,
        isLight: isLight,
        title: isAm ? 'ስለ ገንቢው (Developer)' : 'Developer Profile',
        subtitle: 'Ethio Concept Center',
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ---------------------------------------------------------------
              // 1. HERO PROFILE CARD
              // ---------------------------------------------------------------
              Container(
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF0D2353),
                      Color(0xFF1D4ED8),
                      Color(0xFF4F46E5),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: primaryBlue.withValues(alpha: 0.30),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -30,
                      top: -34,
                      child: Container(
                        width: 140,
                        height: 140,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -38,
                      bottom: -40,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
                      child: Column(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 92,
                                height: 92,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: 0.16),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.55),
                                    width: 2.5,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'HY',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: Colors.white,
                                      fontSize: 32,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFF1D4ED8),
                                      width: 2.6,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.verified_rounded,
                                    size: 15,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _developerName,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isAm
                                  ? 'የመተግበሪያው ዋና ገንቢ'
                                  : 'Lead Developer • Ethio Concept Center',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.95),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            isAm
                                ? 'ለ9ኛ እስከ 12ኛ ክፍል ኢትዮጵያውያን ተማሪዎች ፈጣን፣ ዘመናዊ እና ያለ ኢንተርኔትም (Offline) በቀላሉ የሚሰራ የጥናት እና የፈተና መዘጋጃ መተግበሪያ።'
                                : 'Crafting a fast, modern, and offline-friendly digital study and national exam preparation platform for Ethiopian Grade 9–12 students.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.notoSansEthiopic(
                              fontSize: 13,
                              height: 1.6,
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: _HeroStat(
                                  icon: Icons.new_releases_rounded,
                                  value: _kAppVersion.split(' ').first,
                                  label: isAm ? 'ስሪት' : 'Version',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _HeroStat(
                                  icon: Icons.layers_rounded,
                                  value: '9–12',
                                  label: isAm ? 'ክፍሎች' : 'Grades',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _HeroStat(
                                  icon: Icons.wifi_off_rounded,
                                  value: 'Offline',
                                  label: isAm ? 'ጥናት' : 'Study',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // ---------------------------------------------------------------
              // 2. QUICK DIRECT ACTIONS (CALL & TELEGRAM)
              // ---------------------------------------------------------------
              Row(
                children: [
                  Expanded(
                    child: _QuickConnectButton(
                      icon: Icons.call_rounded,
                      label: isAm ? 'ቀጥታ ይደውሉ' : 'Call Now',
                      sublabel: _developerPhone,
                      color: phoneGreen,
                      onTap: () => ContactService.callSupport(
                        context,
                        phone: _developerPhone,
                        isAmharic: isAm,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _QuickConnectButton(
                      icon: Icons.send_rounded,
                      label: isAm ? 'በቴሌግራም ያግኙን' : 'Telegram Chat',
                      sublabel: _developerTelegramHandle,
                      color: telegramBlue,
                      onTap: () => ContactService.openTelegram(
                        context,
                        customUrl: _developerTelegramUrl,
                        isAmharic: isAm,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 26),

              // ---------------------------------------------------------------
              // 3. DETAILED CONTACT CARD
              // ---------------------------------------------------------------
              _SectionHeading(
                text: isAm ? 'የገንቢው መገናኛ መረጃ' : 'CONTACT DETAILS',
                accent: primaryBlue,
                textColor: subColor,
              ),
              const SizedBox(height: 12),

              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: borderColor),
                  boxShadow: isLight
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ]
                      : null,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    _DeveloperContactTile(
                      icon: Icons.person_rounded,
                      iconColor: primaryBlue,
                      label: isAm ? 'ሙሉ ስም' : 'Developer Name',
                      value: _developerName,
                      textColor: textColor,
                      subColor: subColor,
                      onTap: () => _copyValue(
                        _developerName,
                        'የገንቢው ስም',
                        'Developer name',
                      ),
                      onCopy: () => _copyValue(
                        _developerName,
                        'የገንቢው ስም',
                        'Developer name',
                      ),
                    ),
                    Divider(color: borderColor, height: 1, indent: 68),
                    _DeveloperContactTile(
                      icon: Icons.phone_in_talk_rounded,
                      iconColor: phoneGreen,
                      label: isAm ? 'ስልክ ቁጥር' : 'Phone Number',
                      value: _developerPhone,
                      textColor: textColor,
                      subColor: subColor,
                      showLaunchArrow: true,
                      onTap: () => ContactService.callSupport(
                        context,
                        phone: _developerPhone,
                        isAmharic: isAm,
                      ),
                      onCopy: () => _copyValue(
                        _developerPhone,
                        'የስልክ ቁጥር',
                        'Phone number',
                      ),
                    ),
                    Divider(color: borderColor, height: 1, indent: 68),
                    _DeveloperContactTile(
                      icon: Icons.telegram_rounded,
                      iconColor: telegramBlue,
                      label: isAm ? 'ቴሌግራም (Telegram)' : 'Telegram Username',
                      value: _developerTelegramHandle,
                      textColor: textColor,
                      subColor: subColor,
                      showLaunchArrow: true,
                      onTap: () => ContactService.openTelegram(
                        context,
                        customUrl: _developerTelegramUrl,
                        isAmharic: isAm,
                      ),
                      onCopy: () => _copyValue(
                        _developerTelegramHandle,
                        'የቴሌግራም መለያ',
                        'Telegram username',
                      ),
                    ),
                    if (_contact.email.isNotEmpty) ...[
                      Divider(color: borderColor, height: 1, indent: 68),
                      _DeveloperContactTile(
                        icon: Icons.email_rounded,
                        iconColor: const Color(0xFF7C3AED),
                        label: isAm ? 'ኢሜይል' : 'Support Email',
                        value: _contact.email,
                        textColor: textColor,
                        subColor: subColor,
                        showLaunchArrow: true,
                        onTap: () => ContactService.emailSupport(
                          context,
                          email: _contact.email,
                          isAmharic: isAm,
                        ),
                        onCopy: () => _copyValue(
                          _contact.email,
                          'ኢሜይል',
                          'Email address',
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 26),

              // ---------------------------------------------------------------
              // 4. IN-APP FEEDBACK & COLLABORATION CARD
              // ---------------------------------------------------------------
              _SectionHeading(
                text: isAm ? 'አስተያየት እና ድጋፍ' : 'FEEDBACK & SUPPORT',
                accent: const Color(0xFFD97706),
                textColor: subColor,
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: primaryBlue.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.lightbulb_outline_rounded,
                            size: 21,
                            color: primaryBlue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            isAm
                                ? 'ሀሳብ፣ አስተያየት ወይም ድጋፍ ይፈልጋሉ?'
                                : 'Suggestions, Feedback or Support?',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isAm
                          ? 'አዳዲስ ሀሳቦች፣ የመተግበሪያ ማሻሻያ ጥቆማዎች ወይም የቴክኒክ ጥያቄዎች ካሉዎት ከላይ በስልክ ወይም በቴሌግራም (@HabIT_Dev) እንዲሁም ከታች በውስጥ የሪፖርት ገጽ መላክ ይችላሉ።'
                          : 'Have feature ideas, content suggestions, or technical questions? Reach out directly via phone or Telegram (@HabIT_Dev), or submit a report in-app below.',
                      style: GoogleFonts.notoSansEthiopic(
                        fontSize: 12.8,
                        height: 1.6,
                        color: subColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => FeedbackReportScreen(
                                isDarkMode: widget.isDarkMode,
                                languageCode: widget.languageCode,
                                initialTabIndex: 1,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.chat_bubble_outline_rounded,
                            size: 18),
                        label: Text(
                          isAm
                              ? 'አስተያየት እና ሪፖርት ክፈት'
                              : 'Open Feedback & Reports',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 26),

              // ---------------------------------------------------------------
              // 5. WHAT THE APP FOCUSES ON
              // ---------------------------------------------------------------
              _SectionHeading(
                text: isAm ? 'ምን ላይ ነው የሚሰራው' : 'WHAT THIS APP FOCUSES ON',
                accent: const Color(0xFF7C3AED),
                textColor: subColor,
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: borderColor),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FocusChip(
                        icon: Icons.school_rounded,
                        label: isAm ? 'ሥርዓተ-ትምህርት' : 'Curriculum',
                        color: primaryBlue),
                    _FocusChip(
                        icon: Icons.wifi_off_rounded,
                        label: isAm ? 'ያለ ኢንተርኔት' : 'Offline study',
                        color: phoneGreen),
                    _FocusChip(
                        icon: Icons.data_saver_on_rounded,
                        label: isAm ? 'ዝቅተኛ ዳታ' : 'Low bandwidth',
                        color: const Color(0xFFD97706)),
                    _FocusChip(
                        icon: Icons.lock_rounded,
                        label: isAm ? 'የተማሪ ደህንነት' : 'Student privacy',
                        color: const Color(0xFF7C3AED)),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Center(
                child: Text(
                  'Ethio Concept Center • $_kAppVersion',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: subColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small glass pill used inside the developer hero card.
class _HeroStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _HeroStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.white.withValues(alpha: 0.9)),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}

/// Section title with a small colored accent bar.
class _SectionHeading extends StatelessWidget {
  final String text;
  final Color accent;
  final Color textColor;

  const _SectionHeading({
    required this.text,
    required this.accent,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: textColor,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickConnectButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sublabel;
  final Color color;
  final VoidCallback onTap;

  const _QuickConnectButton({
    required this.icon,
    required this.label,
    required this.sublabel,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      sublabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.88),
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

class _DeveloperContactTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color textColor;
  final Color subColor;
  final bool showLaunchArrow;
  final VoidCallback onTap;
  final VoidCallback onCopy;

  const _DeveloperContactTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
    this.showLaunchArrow = false,
    required this.onTap,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: subColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onCopy,
              tooltip: 'Copy',
              icon: Icon(Icons.copy_rounded, size: 18, color: subColor),
              visualDensity: VisualDensity.compact,
            ),
            if (showLaunchArrow)
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: iconColor,
              ),
          ],
        ),
      ),
    );
  }
}

/// Dedicated full-screen About App page for Navigation Drawer.
class AboutAppPage extends StatelessWidget {
  final bool isDarkMode;
  final String languageCode;

  const AboutAppPage({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  Widget build(BuildContext context) {
    final bool isAm = languageCode == 'am';
    final bool isLight = !isDarkMode;
    final Color bgColor =
        isLight ? const Color(0xFFF4F7FB) : const Color(0xFF0B1120);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    Widget stat(IconData icon, String big, String small, Color c) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              Icon(icon, color: c, size: 22),
              const SizedBox(height: 6),
              Text(big,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: textColor)),
              Text(small,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: subColor)),
            ],
          ),
        ),
      );
    }

    Widget planRow(String name, String price, Color c) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(name,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textColor)),
            ),
            Text(price,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: c)),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: bgColor,
      appBar: buildModernAppBar(context, isLight: isLight, title: isAm ? 'ስለ መተግበሪያው' : 'About App', subtitle: 'Ethio Concept Center'),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ---- Hero ----
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF0D2353),
                      Color(0xFF1D4ED8),
                      Color(0xFF0284C7)
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1D4ED8).withValues(alpha: 0.28),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      width: 78,
                      height: 78,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Image.asset(
                        'assets/images/app_logo.png',
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                            Icons.school_rounded,
                            color: Color(0xFF1D4ED8),
                            size: 40),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Ethio Concept Center',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAm
                          ? 'የበለጠ ይማሩ። የበለጠ ይለማመዱ። የበለጠ ያሳኩ።'
                          : 'Learn more. Practice more. Achieve more.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.notoSansEthiopic(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _kAppVersion,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isAm
                          ? 'ለ9ኛ እስከ 12ኛ ክፍል የኢትዮጵያ ተማሪዎች ማስታወሻዎችን፣ ቪዲዮ ትምህርቶችን፣ የልምምድ ጥያቄዎችን እና የፈተና ዝግጅትን በአንድ ቦታ የሚያቀርብ መተግበሪያ።'
                          : 'One app for Ethiopian Grade 9–12 students: notes, video lessons, practice questions and exam preparation, organized by grade, subject and unit.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.notoSansEthiopic(
                        fontSize: 12.8,
                        color: Colors.white.withValues(alpha: 0.92),
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ---- Quick stats ----
              Row(
                children: [
                  stat(Icons.layers_rounded, isAm ? '9–12' : 'Grades 9–12',
                      isAm ? 'ክፍሎች' : 'All grades', const Color(0xFF2563EB)),
                  const SizedBox(width: 8),
                  stat(Icons.play_circle_rounded, isAm ? 'ቪዲዮ' : 'Videos',
                      isAm ? 'በምዕራፍ' : 'By unit', const Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  stat(Icons.download_done_rounded, 'Offline',
                      isAm ? 'ማውረድ' : 'Downloads', const Color(0xFF059669)),
                  const SizedBox(width: 8),
                  stat(Icons.emoji_events_rounded, isAm ? 'ፈተና' : 'Exam',
                      isAm ? 'የ12ኛ ክፍል' : 'Grade 12', const Color(0xFFD97706)),
                ],
              ),
              const SizedBox(height: 16),

              // ---- Features ----
              _InfoSectionCard(
                icon: Icons.menu_book_rounded,
                iconColor: const Color(0xFF2563EB),
                title: isAm
                    ? 'ክፍል → ትምህርት → ምዕራፍ'
                    : 'Grade → Subject → Unit',
                body: isAm
                    ? '• በምዕራፍ የተደራጁ አጫጭር ማስታወሻዎች (PDF)\n• ግልጽ የቪዲዮ ትምህርቶች\n• መልስና ማብራሪያ ያላቸው የልምምድ ጥያቄዎች\n• የትምህርት እድገት መከታተያ እና ሪፖርት ካርድ'
                    : '• Short notes (PDF) organized unit by unit\n• Clear video lessons\n• Practice questions with answers and explanations\n• Progress tracker and report card',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.wifi_off_rounded,
                iconColor: const Color(0xFF059669),
                title: isAm
                    ? 'ለዝቅተኛ ዳታ የተዘጋጀ'
                    : 'Built for low bandwidth',
                body: isAm
                    ? 'ኢንተርኔት ሲኖርዎ ማስታወሻዎችን፣ ጥያቄዎችን እና የተፈቀዱ ቪዲዮዎችን አውርደው ዳታ ሳይጠቀሙ በማንኛውም ቦታ ማጥናት ይችላሉ።'
                    : 'Download notes, question sets and allowed videos while online, then keep studying anywhere without spending data.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.workspace_premium_rounded,
                iconColor: const Color(0xFFD97706),
                title: isAm
                    ? 'የ12ኛ ክፍል የፈተና ዝግጅት'
                    : 'Grade 12 exam preparation',
                body: isAm
                    ? 'ለተፈጥሮ (Natural) እና ለማህበራዊ (Social) ሳይንስ ተማሪዎች በጊዜ የተገደበ የልምምድ ፈተና፣ የውጤት ትንተና እና የደረጃ ሰንጠረዥ (Leaderboard)።'
                    : 'Timed practice for Natural and Social streams, instant score breakdown and a student leaderboard.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),

              // ---- Plans at a glance ----
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.sell_rounded,
                              color: Color(0xFF2563EB), size: 19),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            isAm ? 'ፓኬጆች በአጭሩ' : 'Plans at a glance',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    planRow(isAm ? 'ነፃ ጀማሪ' : 'Free Starter',
                        isAm ? 'ነፃ' : 'Free', const Color(0xFF059669)),
                    planRow(isAm ? 'አንድ ትምህርት' : 'One Subject',
                        isAm ? '25 ብር / 30 ቀን' : '25 ETB / 30 days',
                        const Color(0xFF2563EB)),
                    planRow(
                        isAm ? 'ሙሉ አገልግሎት (ወርሃዊ)' : 'Full Access (monthly)',
                        isAm ? '99 ብር / 30 ቀን' : '99 ETB / 30 days',
                        const Color(0xFF2563EB)),
                    planRow(
                        isAm ? 'ሙሉ አገልግሎት (ዓመታዊ)' : 'Full Access (yearly)',
                        isAm ? '799 ብር / 365 ቀን' : '799 ETB / 365 days',
                        const Color(0xFF2563EB)),
                    const SizedBox(height: 6),
                    Text(
                      isAm
                          ? 'ፓኬጅ የሚከፍተው የመረጡትን ክፍል ብቻ ነው።'
                          : 'A plan unlocks only the grade you choose.',
                      style: GoogleFonts.notoSansEthiopic(
                          fontSize: 12, color: subColor, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => PricePlansScreen.open(
                          context,
                          isLight: isLight,
                          languageCode: languageCode,
                        ),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: Text(
                          isAm ? 'ሁሉንም ፓኬጆች እና ክፍያ ይመልከቱ' : 'View all plans & payment',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // ---- Support ----
              _InfoSectionCard(
                icon: Icons.support_agent_rounded,
                iconColor: const Color(0xFF7C3AED),
                title: isAm ? 'ድጋፍ እና አስተያየት' : 'Support & feedback',
                body: isAm
                    ? 'ለትምህርት ይዘት እርማት፣ ለመለያ ወይም ለክፍያ እገዛ በምናሌው ውስጥ ያለውን "Feedback & Reports" ገጽ ወይም የ Telegram ድጋፍ ቡድናችንን ይጠቀሙ።'
                    : 'For content corrections, account or payment help, use Feedback & Reports in the menu or message our Telegram support team.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => ContactService.openTelegram(
                    context,
                    customUrl: _kSupportTelegramUrl,
                    isAmharic: isAm,
                  ),
                  icon: const Icon(Icons.send_rounded, size: 17),
                  label: Text(
                    isAm ? 'የ Telegram ድጋፍ ቡድን' : 'Telegram support team',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0284C7),
                    side: BorderSide(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  '© Ethio Concept Center • $_kAppVersion',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: subColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dedicated full-screen Privacy Policy page for Navigation Drawer.
class PrivacyPolicyPage extends StatelessWidget {
  final bool isDarkMode;
  final String languageCode;

  const PrivacyPolicyPage({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
  });

  static const String _policyUrl =
      'https://smartxethiopiadev-afk.github.io/ethio-concept-center-privacy/';

  Future<void> _openOnlinePolicy(BuildContext context) async {
    final uri = Uri.parse(_policyUrl);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              languageCode == 'am'
                  ? 'የመስመር ላይ የግላዊነት መመሪያውን መክፈት አልተቻለም።'
                  : 'Unable to open online privacy policy link.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = languageCode == 'am';
    final bool isLight = !isDarkMode;
    final Color bgColor =
        isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: buildModernAppBar(context, isLight: isLight, title: isAm ? 'የግላዊነት መመሪያ (Privacy Policy)' : 'Privacy Policy'),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0284C7), Color(0xFF1E3A8A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.privacy_tip_rounded,
                            color: Colors.white, size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isAm
                                ? 'የግላዊነት እና የመረጃ ጥበቃ መመሪያ'
                                : 'Privacy & Student Data Policy',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isAm
                          ? 'ይህ የግላዊነት መመሪያ መተግበሪያችን የተማሪዎችን መረጃ እንዴት እንደሚሰበስብ፣ እንደሚጠብቅ እና ለትምህርታዊ አገልግሎት ብቻ እንደሚጠቀምበት በግልጽ ያብራራል።'
                          : 'This policy explains clearly what limited student information this learning app collects, how it is protected, and how you control your data.',
                      style: GoogleFonts.notoSansEthiopic(
                        fontSize: 12.2,
                        color: Colors.white.withValues(alpha: 0.92),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _InfoSectionCard(
                icon: Icons.verified_user_rounded,
                iconColor: const Color(0xFF0284C7),
                title: isAm
                    ? '1. የምንሰበስበው መረጃ (Information We Collect)'
                    : '1. Information We Collect',
                body: isAm
                    ? 'መተግበሪያው ለትምህርት አገልግሎት እና ለመለያዎ ደህንነት አስፈላጊ የሆኑ መሰረታዊ መረጃዎችን ብቻ ይጠይቃል፦\n• ሙሉ ስም (Full Name)\n• የስልክ ቁጥር (ለመለያ መግቢያ እና ለፓኬጅ ማረጋገጫ)\n• የክፍል ደረጃ እና ዘርፍ (Grade 9-12, Natural/Social)\n• የመሣሪያ መለያ (Single-device session ለመጠበቅ ብቻ)\n\nከዚህ ውጭ ቦታ (GPS Location)፣ የግል ፎቶዎች፣ የስልክ ማውጫ (Contacts) ወይም የባንክ ሚስጥር ቁጥር በፍጹም አንሰበስብም።'
                    : 'We collect only the minimum student information necessary to operate your learning account:\n• Full Name (to personalize your profile and progress report)\n• Phone Number (to sign in and link verified course packages)\n• Grade Level & Stream (to load the right curriculum content)\n• Active Device Session Token (strictly for single-device account protection)\n\nWe never collect GPS location, contact lists, background audio, or banking passwords.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.lock_rounded,
                iconColor: const Color(0xFF4F46E5),
                title: isAm
                    ? '2. የይለፍ ቃል እና የክፍለ-ጊዜ ጥበቃ'
                    : '2. Password & Session Security',
                body: isAm
                    ? 'የሚመርጡት የይለፍ ቃል በዳታቤዝ ውስጥ በCryptographic Salt እና SHA-256 ተመስጥሮ (Hashed) ይቀመጣል፤ በጽሑፍ መልክ (Plain Text) አይቀመጥም። እንዲሁም አንድ መለያ በአንድ ጊዜ በአንድ ስልክ ላይ ብቻ እንዲከፈት የSession Lock ጥበቃ ተዘጋጅቷል።'
                    : 'Your account password is protected using cryptographic salting and SHA-256 hashing on our server and is never stored in readable plain text. Single-device session locking ensures unauthorized devices cannot access your active premium subscription.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.receipt_long_rounded,
                iconColor: const Color(0xFF7C3AED),
                title: isAm
                    ? '3. የክፍያ ደረሰኝ እና ማረጋገጫ'
                    : '3. Payment Receipts & Verification',
                body: isAm
                    ? 'ፕሪሚየም ፓኬጅ ለመክፈት የምትልኩት የባንክ ወይም የቴሌብር ደረሰኝ ምስል እና የትራንዛክሽን መረጃ የሚያገለግለው የክፍያዎን ትክክለኛነት ለማረጋገጥ ብቻ ነው። ያልተመዘገቡ እንግዶች (Guest Users) የማንኛውንም ተማሪ የክፍያ ደረሰኝ መረጃ ማየትም ሆነ ማውጣት አይችሉም።'
                    : 'Payment receipt screenshots and transaction references are used strictly by administrators to verify and unlock your requested study package. Guest users cannot query, fetch, or view payment receipt records from the database.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.devices_rounded,
                iconColor: const Color(0xFF059669),
                title: isAm
                    ? '4. የስልክ ማከማቻ እና Offline ይዘት'
                    : '4. Local Device Storage & Offline Privacy',
                body: isAm
                    ? 'የወረዱ አጫጭር ማስታወሻዎች (PDFs)፣ የልምምድ ጥያቄዎች እና የመማሪያ እድገት መረጃዎች በስልክዎ የመተግበሪያ ማከማቻ ውስጥ በጥንቃቄ ይቀመጣሉ። የተማሪ መረጃ ለሦስተኛ ወገን ማስታወቂያ ሰጪዎች (Third-Party Advertisers) በፍጹም አይሸጥም ወይም አይተላለፍም።'
                    : 'Downloaded short notes, quiz practice sets, and video thumbnails are cached inside protected app storage for offline study. We do not sell, rent, or share student data with third-party ad networks or data brokers.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.play_circle_outline_rounded,
                iconColor: const Color(0xFFDC2626),
                title: isAm
                    ? '5. የቪዲዮ ትምህርቶች እና የውጭ አገናኞች'
                    : '5. Streaming Media & External Content',
                body: isAm
                    ? 'አንዳንድ የትምህርት ቪዲዮዎች በመተግበሪያው ውስጥ በተከተተ ማጫወቻ (Streaming) ይታያሉ፤ የቅጂ መብትን ለመጠበቅ የYouTube ቪዲዮዎች እንዳይወርዱ (Streaming Only) ሆነው ተገድበዋል።'
                    : 'Curriculum streaming videos play safely inside the built-in player. To respect educational content rights, embedded YouTube streams are streaming-only and disabled from offline downloading.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.manage_accounts_rounded,
                iconColor: const Color(0xFFD97706),
                title: isAm
                    ? '6. የተማሪ መብቶች እና መለያ መዝጋት'
                    : '6. Student Rights, Logout & Data Control',
                body: isAm
                    ? 'በማንኛውም ጊዜ ከመለያዎ መውጣት (Log Out) ወይም የስልክዎን የመተግበሪያ ማከማቻ (Clear Storage) ማጽዳት ይችላሉ። ከወጡ በኋላ የነበረው የፕሪሚየም ክፍለ-ጊዜ ወዲያውኑ ይቋረጣል። መረጃዎን ለማስተካከል ወይም ለማጥፋት የውስጥ የድጋፍ ገጽን መጠቀም ይችላሉ።'
                    : 'You may sign out at any time from the Account tab or Menu Drawer. Logging out or clearing app storage automatically revokes your active premium package session on that device. You can request account updates or deletion through Feedback & Reports.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.support_agent_rounded,
                iconColor: const Color(0xFF0284C7),
                title: isAm
                    ? '7. የመመሪያ ጥያቄዎች እና መገናኛ'
                    : '7. Privacy Contact & Policy Updates',
                body: isAm
                    ? 'ስለዚህ የግላዊነት መመሪያ ማንኛውም ጥያቄ ካለዎት በመተግበሪያው ውስጥ ያለውን "Feedback & Reports" ገጽ በመጠቀም በቀጥታ መጠየቅ ይችላሉ።'
                    : 'If you have any questions about this Privacy Policy or how your data is handled, reach out directly through the in-app Feedback & Reports page.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _openOnlinePolicy(context),
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: Text(
                    isAm ? 'ሙሉውን መመሪያ በድረገጽ ክፈት' : 'Open Full Online Policy',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0284C7),
                    side: BorderSide(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.45),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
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
}

/// Dedicated full-screen Terms & Policies page for Navigation Drawer.
class TermsPoliciesPage extends StatelessWidget {
  final bool isDarkMode;
  final String languageCode;

  const TermsPoliciesPage({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  Widget build(BuildContext context) {
    final bool isAm = languageCode == 'am';
    final bool isLight = !isDarkMode;
    final Color bgColor =
        isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: buildModernAppBar(context, isLight: isLight, title: isAm ? 'ህግጋት እና ደንቦች' : 'Terms & Policies'),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoSectionCard(
                icon: Icons.sell_rounded,
                iconColor: const Color(0xFF0891B2),
                title: isAm
                    ? '1. ፓኬጆች፣ ክፍል እና የአገልግሎት ጊዜ'
                    : '1. Plans, Grade & Access Period',
                body: isAm
                    ? '• ፓኬጅ የሚከፍተው በክፍያ ጊዜ የመረጡትን ክፍል ብቻ ነው፤ ሌሎች ክፍሎችን አይከፍትም።\n• ሳምንታዊ 7 ቀን፣ ወርሃዊ 30 ቀን፣ ዓመታዊ 365 ቀን ነው።\n• አገልግሎቱ በደረሰኝ ማረጋገጫ ከተከፈተ ጀምሮ እስከ ማብቂያ ቀን ድረስ ይቆያል።\n• እድሳት በእጅ ነው፤ በራስ-ሰር ገንዘብ አይቆረጥም።'
                    : '• A plan unlocks only the grade you chose when paying, never other grades.\n• Weekly is 7 days, monthly 30 days, yearly 365 days.\n• Access runs from the day your payment is confirmed until the expiry date.\n• Renewal is manual. You are never charged automatically.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.phonelink_lock_rounded,
                iconColor: const Color(0xFF2563EB),
                title: isAm
                    ? '2. የአንድ ስልክ መለያ ፈቃድ'
                    : '2. Single-Device Account License',
                body: isAm
                    ? 'የተመዘገበ የተማሪ መለያ በአንድ ስልክ ላይ ብቻ ለግል ጥናት ያገለግላል። በሌላ ስልክ ለመግባት መጀመሪያ ከቀድሞው ስልክ መውጣት (Log Out) ያስፈልጋል። ከወጡ ወይም የመተግበሪያ ማከማቻ ካጸዱ ክፍለ-ጊዜዎ ወዲያውኑ ይዘጋል።'
                    : 'Each registered student account is licensed for personal study on one active device at a time. To move to another phone, sign out from your previous device first. Logging out or clearing app storage automatically revokes the active premium session.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.copyright_rounded,
                iconColor: const Color(0xFF059669),
                title: isAm
                    ? '3. የትምህርት ይዘት አጠቃቀም እና የቅጂ መብት'
                    : '3. Educational Content & Copyright',
                body: isAm
                    ? 'በመተግበሪያው ውስጥ ያሉ አጫጭር ማስታወሻዎች፣ የልምምድ ጥያቄዎች፣ የመግቢያ ፈተናዎች እና የቪዲዮ ትምህርቶች ለግል ትምህርት ብቻ የተዘጋጁ ናቸው። ያለ ፈቃድ ማባዛት፣ መቅዳት ወይም ለንግድ ማሰራጨት የተከለከለ ነው።'
                    : 'All short notes, practice questions, entrance exam sets, and video lessons are provided strictly for personal study. Unauthorized redistribution, screen-recording for resale, or commercial sharing is prohibited.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.fact_check_rounded,
                iconColor: const Color(0xFFD97706),
                title: isAm
                    ? '4. የክፍያ ደረሰኝ መላኪያ እና ማረጋገጫ'
                    : '4. Payment Verification & Activation',
                body: isAm
                    ? 'የክፍያ ደረሰኝ ከመላክዎ በፊት የተማሪ መለያ መመዝገብ እና መግባት ግዴታ ነው። የተላኩ ደረሰኞች በትክክለኛነታቸው ተፈትሸው የመረጡት የትምህርት ፓኬጅ ይከፈታል። የተሳሳተ ወይም የውሸት ደረሰኝ መላክ መለያን ሊያዘጋ ይችላል።'
                    : 'Students must register and log in before submitting a payment receipt. Submitted receipts are reviewed to confirm transaction authenticity before activating your selected package. Submitting altered or duplicate receipts may lead to account suspension.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.rule_rounded,
                iconColor: const Color(0xFF7C3AED),
                title: isAm
                    ? '5. የተገቢ አጠቃቀም ደንቦች'
                    : '5. Fair Use & Community Standards',
                body: isAm
                    ? 'የጥያቄ ስህተት ሪፖርት እና አስተያየት (Feedback) ሲልኩ ግልጽ እና አክባሪ ቋንቋ መጠቀም ይጠበቅብዎታል። የመተግበሪያውን ስርዓት ለማዛባት መሞከር በጥብቅ የተከለከለ ነው።'
                    : 'When using Feedback & Issue Reports, please keep descriptions respectful and focused on improving educational accuracy. Attempts to bypass paywalls or tamper with stored sessions are strictly prohibited.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.contact_support_rounded,
                iconColor: const Color(0xFF0284C7),
                title: isAm
                    ? '6. ድጋፍ እና የደንበኞች አገልግሎት'
                    : '6. Technical Support & Inquiries',
                body: isAm
                    ? 'ለማንኛውም የቴክኒክ ድጋፍ፣ የክፍያ ጥያቄ ወይም የፓኬጅ እገዛ በመተግበሪያው ውስጥ ያለውን "Feedback & Reports" ገጽ ይጠቀሙ።'
                    : 'For technical support, account recovery, or package assistance, reach out through the in-app Feedback & Reports page.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _FocusChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _FocusChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoSectionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;
  final Color cardBg;
  final Color borderColor;
  final Color textColor;
  final Color subColor;

  const _InfoSectionCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
    required this.cardBg,
    required this.borderColor,
    required this.textColor,
    required this.subColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: GoogleFonts.notoSansEthiopic(
              fontSize: 13,
              color: subColor,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}
