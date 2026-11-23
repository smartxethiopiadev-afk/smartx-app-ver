import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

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
        isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isAm ? 'ስለ መተግበሪያው' : 'About App',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: borderColor, height: 1),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1E3A8A), Color(0xFF0284C7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.school_rounded,
                            color: Colors.white,
                            size: 28,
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
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAm
                                    ? 'የሁለተኛ ደረጃ ተማሪዎች የዲጂታል መማሪያ'
                                    : 'Grade 9-12 Learning Companion • v1.0.16',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isAm
                          ? 'ለ9ኛ እስከ 12ኛ ክፍል ተማሪዎች አጫጭር ማስታወሻዎችን፣ የተመረጡ ቪዲዮ ትምህርቶችን፣ የልምምድ ጥያቄዎችን እና የመግቢያ ፈተና ዝግጅትን በአንድ ቦታ ያቀርባል።'
                          : 'A focused digital learning app providing curriculum-aligned short notes, video lessons, practice quizzes, and Grade 12 entrance preparation.',
                      style: GoogleFonts.notoSansEthiopic(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.92),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _InfoSectionCard(
                icon: Icons.menu_book_rounded,
                iconColor: const Color(0xFF2563EB),
                title: isAm ? 'የትምህርት ይዘቶች' : 'What Is Inside',
                body: isAm
                    ? '• ከ9ኛ እስከ 12ኛ ክፍል የተደራጁ ማስታወሻዎች\n• በምዕራፍ የተከፋፈሉ የቪዲዮ ትምህርቶች\n• መልስና ማብራሪያ ያላቸው የልምምድ ጥያቄዎች\n• የ12ኛ ክፍል ብሔራዊ ፈተና ዝግጅት'
                    : '• Organized short notes for Grades 9 to 12\n• Unit-by-unit curriculum video lessons\n• Timed practice questions with solutions\n• Dedicated Grade 12 entrance exam preparation',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.bolt_rounded,
                iconColor: const Color(0xFF059669),
                title: isAm ? 'ያለ ኢንተርኔት (Offline Hub)' : 'Offline Ready',
                body: isAm
                    ? 'ማስታወሻዎችን እና የልምምድ ጥያቄዎችን በማውረድ ያለ ኢንተርኔት በማንኛውም ሰዓት ማጥናት ይችላሉ።'
                    : 'Save short notes and practice sets locally so you can continue studying even when offline.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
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
      'https://sites.google.com/view/smartxethiopia-privacy-policy/home';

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
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isAm ? 'የግላዊነት መመሪያ' : 'Privacy Policy',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: borderColor, height: 1),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoSectionCard(
                icon: Icons.verified_user_rounded,
                iconColor: const Color(0xFF0284C7),
                title: isAm ? 'የተማሪ መረጃ ጥበቃ' : 'Your Data Protection',
                body: isAm
                    ? 'መተግበሪያው ለመማር እና ለመለያዎ አገልግሎት የሚያስፈልጉ መሰረታዊ መረጃዎችን ብቻ (ስም፣ ስልክ ቁጥር እና የክፍል ደረጃ) በጥንቃቄ ያስቀምጣል።'
                    : 'Ethio Concept Center stores only the minimal details required for your student account, active learning package, and synced progress.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.devices_rounded,
                iconColor: const Color(0xFF059669),
                title: isAm ? 'የመሳሪያ ደህንነት' : 'Device & Offline Privacy',
                body: isAm
                    ? 'የትምህርት ሂደትዎ እና ያወረዷቸው ማስታወሻዎች በስልክዎ ላይ በተጠበቀ ሁኔታ ይቀመጣሉ።'
                    : 'Downloaded notes, quiz progress, and session state are kept protected and never sold or shared with third-party advertisers.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.receipt_long_rounded,
                iconColor: const Color(0xFF7C3AED),
                title: isAm ? 'የክፍያ ደረሰኝ መረጃ' : 'Payment Verification Records',
                body: isAm
                    ? 'የሚላኩ የክፍያ ደረሰኞች የፓኬጅ አገልግሎትዎን ለማረጋገጥ ብቻ ጥቅም ላይ ይውላሉ።'
                    : 'Submitted payment receipts are reviewed solely to verify your study package access and display approval status.',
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
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isAm ? 'ህግጋት እና ደንቦች' : 'Terms & Policies',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: borderColor, height: 1),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoSectionCard(
                icon: Icons.phonelink_lock_rounded,
                iconColor: const Color(0xFF2563EB),
                title: isAm ? '1. የአንድ ስልክ አገልግሎት' : '1. Single-Device Account',
                body: isAm
                    ? 'የተመዘገበ የተማሪ መለያ በአንድ ስልክ ላይ ብቻ ለግል ጥናት ያገለግላል። ከወጡ (Log Out) ወይም የመተግበሪያ ማከማቻ ካጸዱ ክፍለ ጊዜዎ ይዘጋል።'
                    : 'Each registered student account is intended for personal study on one active device. Logging out or clearing app storage ends the active session.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.copyright_rounded,
                iconColor: const Color(0xFF059669),
                title: isAm ? '2. የትምህርት ይዘት አጠቃቀም' : '2. Educational Content Use',
                body: isAm
                    ? 'በመተግበሪያው ውስጥ ያሉ ማስታወሻዎች፣ ጥያቄዎች እና ቪዲዮዎች ለግል ትምህርት ብቻ የተዘጋጁ ናቸው።'
                    : 'All short notes, practice questions, and video lessons are provided exclusively for personal academic preparation.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.fact_check_rounded,
                iconColor: const Color(0xFFD97706),
                title: isAm ? '3. የክፍያ ማረጋገጫ' : '3. Payment & Approval',
                body: isAm
                    ? 'ትክክለኛ የክፍያ ደረሰኝ ሲልኩ አድሚኑ ፈትሾ ያረጋግጣል። የግንኙነት ምሳሌ: 09xxxxxxxx።'
                    : 'Submitted receipts are reviewed by the team before activating premium access. Example phone format: 09xxxxxxxx.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
            ],
          ),
        ),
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
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
