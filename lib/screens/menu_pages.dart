import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/contact_service.dart';
import 'feedback_report_screen.dart';

/// Dedicated full-screen Developer & Support page for Navigation Drawer.
class DeveloperProfilePage extends StatelessWidget {
  final bool isDarkMode;
  final String languageCode;

  const DeveloperProfilePage({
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
    const Color primaryBlue = Color(0xFF0284C7);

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
          isAm ? 'ስለ ገንቢው (Developer)' : 'Developer & Team',
          style: GoogleFonts.plusJakartaSans(
            color: textColor,
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: borderColor, height: 1),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Developer Hero Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF0F172A),
                      Color(0xFF1E3A8A),
                      Color(0xFF0284C7),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.16),
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.code_rounded,
                          size: 40,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      ContactService.developerName,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        isAm
                            ? 'ዋና የመተግበሪያ ገንቢ • Software Developer'
                            : 'Lead App Developer • Software Engineer',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isAm
                          ? 'ይህ Ethio Concept Center የ9ኛ-12ኛ ክፍል መማሪያ መተግበሪያ በHabtamu Yifiru ተዘጋጅቶ የቀረበ ነው። ጥራት ያለው፣ ፈጣን እና ከመስመር ውጭ (Offline) የሚሠራ የዲጂታል ትምህርት ልምድ ለኢትዮጵያ ተማሪዎች ለማቅረብ የተገነባ።'
                          : 'Designed and engineered by Habtamu Yifiru to deliver a fast, offline-first digital learning experience tailored for Ethiopian Grade 9–12 students.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.notoSansEthiopic(
                        fontSize: 12.8,
                        height: 1.55,
                        color: Colors.white.withValues(alpha: 0.92),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // 2. Direct Developer Contact Card
              Text(
                isAm ? 'ቀጥታ መገናኛ (CONTACT DEVELOPER)' : 'DIRECT DEVELOPER CONTACT',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: primaryBlue,
                  letterSpacing: 0.9,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    _ContactActionTile(
                      icon: Icons.person_rounded,
                      color: const Color(0xFF4F46E5),
                      label: isAm ? 'የገንቢ ስም' : 'Developer Name',
                      value: ContactService.developerName,
                      textColor: textColor,
                      subColor: subColor,
                      onTap: null,
                    ),
                    const SizedBox(height: 10),
                    _ContactActionTile(
                      icon: Icons.phone_rounded,
                      color: const Color(0xFF10B981),
                      label: isAm ? 'ስልክ ቁጥር (ይደውሉ)' : 'Phone Number (Tap to Call)',
                      value: ContactService.developerPhone,
                      textColor: textColor,
                      subColor: subColor,
                      onTap: () => ContactService.callDeveloper(
                        context,
                        isAmharic: isAm,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _ContactActionTile(
                      icon: Icons.send_rounded,
                      color: const Color(0xFF0284C7),
                      label: isAm ? 'ቴሌግራም (Telegram Username)' : 'Telegram Username',
                      value: ContactService.developerTelegram,
                      textColor: textColor,
                      subColor: subColor,
                      onTap: () => ContactService.openTelegram(
                        context,
                        isAmharic: isAm,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _ContactActionTile(
                      icon: Icons.email_rounded,
                      color: const Color(0xFFD97706),
                      label: isAm ? 'የድጋፍ ኢሜይል' : 'Support Email',
                      value: ContactService.developerEmail,
                      textColor: textColor,
                      subColor: subColor,
                      onTap: () => ContactService.emailDeveloper(
                        context,
                        isAmharic: isAm,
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
                                isDarkMode: isDarkMode,
                                languageCode: languageCode,
                                initialTabIndex: 1,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.rate_review_rounded, size: 18),
                        label: Text(
                          isAm
                              ? 'በመተግበሪያው ውስጥ ሪፖርት / አስተያየት ላክ'
                              : 'Send In-App Feedback & Issue Report',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          elevation: 0,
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
              const SizedBox(height: 20),

              // 3. Engineering & Platform Highlights
              _InfoSectionCard(
                icon: Icons.offline_pin_rounded,
                iconColor: const Color(0xFF10B981),
                title: isAm ? 'ከመስመር ውጭ ጥናት (Offline Architecture)' : 'Offline-First Architecture',
                body: isAm
                    ? 'ማስታወሻዎችን፣ የልምምድ ጥያቄዎችን እና የተፈቀዱ ቪዲዮዎችን በማውረድ ያለ ኢንተርኔት በፈለጉት ሰዓት ማጥናት ይችላሉ።'
                    : 'Short notes, practice sets, and downloadable study materials are stored cleanly on your device for uninterrupted offline revision.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.security_rounded,
                iconColor: const Color(0xFF4F46E5),
                title: isAm ? 'የደህንነት እና የመለያ ስርዓት' : 'Account Security & Cloud Sync',
                body: isAm
                    ? 'እያንዳንዱ የተማሪ መለያ በተመሰጠረ (Hashed) የይለፍ ቃል እና በአንድ መሣሪያ ክፍለ-ጊዜ ጥበቃ የተደገፈ ነው።'
                    : 'Each student account uses salted password hashing, real-time package validation, and single-device session protection.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactActionTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final Color textColor;
  final Color subColor;
  final VoidCallback? onTap;

  const _ContactActionTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: subColor,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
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
          physics: const BouncingScrollPhysics(),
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
                                    ? 'የሁለተኛ ደረጃ ተማሪዎች ዲጂታል መማሪያ • v1.0.16'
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
                          ? 'ለ9ኛ እስከ 12ኛ ክፍል ተማሪዎች የተዘጋጁ አጫጭር ማስታወሻዎችን፣ የተመረጡ ቪዲዮ ትምህርቶችን፣ የልምምድ ጥያቄዎችን እና የ12ኛ ክፍል ብሔራዊ መግቢያ ፈተና ዝግጅትን በአንድ ቦታ የሚያቀርብ ዘመናዊ መድረክ ነው።'
                          : 'A comprehensive digital learning platform providing curriculum-aligned short notes, unit-by-unit video lessons, interactive practice quizzes, and Grade 12 national entrance exam preparation.',
                      style: GoogleFonts.notoSansEthiopic(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.92),
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _InfoSectionCard(
                icon: Icons.menu_book_rounded,
                iconColor: const Color(0xFF2563EB),
                title: isAm ? '1. የተሟሉ የትምህርት ይዘቶች' : '1. Structured Curriculum Content',
                body: isAm
                    ? '• ከ9ኛ እስከ 12ኛ ክፍል በአዲሱ ሥርዓተ-ትምህርት የተዘጋጁ አጫጭር ማስታወሻዎች (PDF)\n• በምዕራፍና በክፍል የተደራጁ ግልጽ የቪዲዮ ትምህርቶች\n• መልስና ዝርዝር ማብራሪያ ያላቸው የልምምድ ጥያቄዎች\n• የተማሪ የትምህርት እድገት መከታተያ እና ሪፖርት ካርድ'
                    : '• High-yield PDF short notes structured for Grades 9 through 12\n• Unit-by-unit and part-by-part video lectures with clear explanations\n• Practice quizzes with instant answers and step-by-step solutions\n• Personal student learning progress dashboard and downloadable report card',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.bolt_rounded,
                iconColor: const Color(0xFF059669),
                title: isAm ? '2. ያለ ኢንተርኔት ጥናት (Offline Study Hub)' : '2. Offline Study & Downloads Hub',
                body: isAm
                    ? 'ተማሪዎች ኢንተርኔት ሲያገኙ ማስታወሻዎችን፣ የጥያቄ ስብስቦችን እና የተፈቀዱ ቪዲዮዎችን በማውረድ ያለ ዳታ ወጪ በማንኛውም ቦታ ማጥናት ይችላሉ።'
                    : 'Download short notes, practice question sets, and direct lecture videos while online, then study anywhere without needing an active internet connection.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.workspace_premium_rounded,
                iconColor: const Color(0xFFD97706),
                title: isAm ? '3. የ12ኛ ክፍል ብሔራዊ ፈተና ዝግጅት' : '3. Grade 12 Entrance Exam Mode',
                body: isAm
                    ? 'ለተፈጥሮ (Natural) እና ለማህበራዊ (Social) ሳይንስ ተማሪዎች በጊዜ የተገደበ የልምምድ ፈተና፣ የውጤት ትንተና እና የLeaderboard ውድድር ያካትታል።'
                    : 'Includes dedicated Natural and Social stream timed entrance exam practice, instant score breakdown, question error reporting, and a live student leaderboard.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.engineering_rounded,
                iconColor: const Color(0xFF7C3AED),
                title: isAm ? '4. የተገነባው በ' : '4. Built & Maintained By',
                body: isAm
                    ? 'ገንቢ: ${ContactService.developerName}\nስልክ: ${ContactService.developerPhone}\nቴሌግራም: ${ContactService.developerTelegram}\nኢሜይል: ${ContactService.developerEmail}'
                    : 'Lead Developer: ${ContactService.developerName}\nPhone: ${ContactService.developerPhone}\nTelegram: ${ContactService.developerTelegram}\nEmail: ${ContactService.developerEmail}',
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
          isAm ? 'የግላዊነት መመሪያ (Privacy Policy)' : 'Privacy Policy',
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
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Policy Header Banner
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
                        const Icon(Icons.privacy_tip_rounded, color: Colors.white, size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isAm
                                ? 'Ethio Concept Center የግላዊነት እና የመረጃ ጥበቃ መመሪያ'
                                : 'Ethio Concept Center Privacy & Data Policy',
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
                          : 'Last updated: 2026 • This policy explains clearly what limited student information Ethio Concept Center collects, how it is protected, and how you control your data.',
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
                title: isAm ? '1. የምንሰበስበው መረጃ (Information We Collect)' : '1. Information We Collect',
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
                title: isAm ? '2. የይለፍ ቃል እና የክፍለ-ጊዜ ጥበቃ' : '2. Password & Session Security',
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
                title: isAm ? '3. የክፍያ ደረሰኝ እና ማረጋገጫ' : '3. Payment Receipts & Verification',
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
                title: isAm ? '4. የስልክ ማከማቻ እና Offline ይዘት' : '4. Local Device Storage & Offline Privacy',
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
                title: isAm ? '5. የቪዲዮ ትምህርቶች እና የውጭ አገናኞች' : '5. Streaming Media & External Content',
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
                title: isAm ? '6. የተማሪ መብቶች እና መለያ መዝጋት' : '6. Student Rights, Logout & Data Control',
                body: isAm
                    ? 'በማንኛውም ጊዜ ከመለያዎ መውጣት (Log Out) ወይም የስልክዎን የመተግበሪያ ማከማቻ (Clear Storage) ማጽዳት ይችላሉ። ከወጡ በኋላ የነበረው የፕሪሚየም ክፍለ-ጊዜ ወዲያውኑ ይቋረጣል። መረጃዎን ለማስተካከል ወይም ለማጥፋት ገንቢውን ማግኘት ይችላሉ።'
                    : 'You may sign out at any time from the Account tab or Menu Drawer. Logging out or clearing app storage automatically revokes your active premium package session on that device. You can request account updates or deletion by contacting support.',
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subColor: subColor,
              ),
              const SizedBox(height: 12),
              _InfoSectionCard(
                icon: Icons.support_agent_rounded,
                iconColor: const Color(0xFF0284C7),
                title: isAm ? '7. የመመሪያ ጥያቄዎች እና መገናኛ' : '7. Privacy Contact & Policy Updates',
                body: isAm
                    ? 'ስለዚህ የግላዊነት መመሪያ ማንኛውም ጥያቄ ካለዎት በቀጥታ ማግኘት ይችላሉ፦\n• ገንቢ: ${ContactService.developerName}\n• ስልክ: ${ContactService.developerPhone}\n• ቴሌግራም: ${ContactService.developerTelegram}\n• ኢሜይል: ${ContactService.developerEmail}'
                    : 'If you have any questions about this Privacy Policy or how your data is handled, reach out directly:\n• Developer: ${ContactService.developerName}\n• Phone: ${ContactService.developerPhone}\n• Telegram: ${ContactService.developerTelegram}\n• Email: ${ContactService.developerEmail}',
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
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoSectionCard(
                icon: Icons.phonelink_lock_rounded,
                iconColor: const Color(0xFF2563EB),
                title: isAm ? '1. የአንድ ስልክ መለያ ፈቃድ' : '1. Single-Device Account License',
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
                title: isAm ? '2. የትምህርት ይዘት አጠቃቀም እና የቅጂ መብት' : '2. Educational Content & Copyright',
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
                title: isAm ? '3. የክፍያ ደረሰኝ መላኪያ እና ማረጋገጫ' : '3. Payment Verification & Activation',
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
                title: isAm ? '4. የተገቢ አጠቃቀም ደንቦች' : '4. Fair Use & Community Standards',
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
                title: isAm ? '5. ድጋፍ እና የደንበኞች አገልግሎት' : '5. Technical Support & Inquiries',
                body: isAm
                    ? 'ለማንኛውም የቴክኒክ ድጋፍ፣ የክፍያ ጥያቄ ወይም የፓኬጅ እገዛ ከታች ባሉት አድራሻዎች ያግኙን፦\n• ስም: ${ContactService.developerName}\n• ስልክ: ${ContactService.developerPhone}\n• ቴሌግራም: ${ContactService.developerTelegram}\n• ኢሜይል: ${ContactService.developerEmail}'
                    : 'For technical support, account recovery, or package assistance, reach out through:\n• Developer: ${ContactService.developerName}\n• Phone: ${ContactService.developerPhone}\n• Telegram: ${ContactService.developerTelegram}\n• Email: ${ContactService.developerEmail}',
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
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}
