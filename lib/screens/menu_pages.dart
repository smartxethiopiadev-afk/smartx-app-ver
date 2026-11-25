import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/content_support_service.dart';
import 'feedback_report_screen.dart';

/// Dedicated full-screen Support & Contact page for Navigation Drawer (DB-driven, zero hardcoded PII).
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
  bool _isLoading = true;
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
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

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
          isAm ? 'ድጋፍ እና መገናኛ' : 'Support & Contact',
          style: GoogleFonts.plusJakartaSans(
            color: textColor,
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: primaryBlue),
            onPressed: _loadContact,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: borderColor, height: 1),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: primaryBlue.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.support_agent_rounded,
                            size: 24,
                            color: primaryBlue,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _contact.name.isNotEmpty
                                    ? _contact.name
                                    : (isAm ? 'የተማሪዎች ድጋፍ ቡድን' : 'Student Support Team'),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAm
                                    ? 'የ9ኛ–12ኛ ክፍል መማሪያ መድረክ'
                                    : 'Grade 9–12 Digital Learning Platform',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: primaryBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isAm
                          ? 'ይህ መተግበሪያ ለ9ኛ እስከ 12ኛ ክፍል ተማሪዎች ቀላል፣ ፈጣን እና ያለ ኢንተርኔትም (Offline) በሚመች መልኩ ጥናትን ለማገዝ የተዘጋጀ ነው። ሀሳብ፣ ጥያቄ ወይም ማሻሻያ ካለዎት በውስጥ የሪፖርት ገጽ መላክ ይችላሉ።'
                          : 'Built to give Ethiopian Grade 9–12 students a fast, clean, and offline-friendly place to study notes, practice quizzes, and prepare for exams. Reach out anytime with feedback or suggestions.',
                      style: GoogleFonts.notoSansEthiopic(
                        fontSize: 13.5,
                        height: 1.65,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              Text(
                isAm ? 'መገናኛ መረጃ' : 'CONTACT INFORMATION',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: subColor,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),

              if (_isLoading)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor),
                  ),
                  child: const Center(
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: primaryBlue),
                  ),
                )
              else if (_contact.hasAnyContact)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_contact.email.isNotEmpty) ...[
                        _DeveloperTextRow(
                          label: isAm ? 'ኢሜይል' : 'Email',
                          value: _contact.email,
                          textColor: textColor,
                          subColor: subColor,
                          accentColor: primaryBlue,
                          onTap: () => ContactService.emailSupport(
                            context,
                            email: _contact.email,
                            isAmharic: isAm,
                          ),
                        ),
                        if (_contact.telegramUrl.isNotEmpty ||
                            _contact.telegramHandle.isNotEmpty ||
                            _contact.phone.isNotEmpty)
                          Divider(color: borderColor, height: 22),
                      ],
                      if (_contact.telegramUrl.isNotEmpty || _contact.telegramHandle.isNotEmpty) ...[
                        _DeveloperTextRow(
                          label: isAm ? 'ቴሌግራም' : 'Telegram',
                          value: _contact.telegramHandle.isNotEmpty
                              ? _contact.telegramHandle
                              : _contact.telegramUrl,
                          textColor: textColor,
                          subColor: subColor,
                          accentColor: primaryBlue,
                          onTap: () => ContactService.openTelegram(
                            context,
                            customUrl: _contact.telegramUrl,
                            isAmharic: isAm,
                          ),
                        ),
                        if (_contact.phone.isNotEmpty)
                          Divider(color: borderColor, height: 22),
                      ],
                      if (_contact.phone.isNotEmpty)
                        _DeveloperTextRow(
                          label: isAm ? 'ስልክ' : 'Phone',
                          value: _contact.phone,
                          textColor: textColor,
                          subColor: subColor,
                          accentColor: primaryBlue,
                          onTap: () => ContactService.callSupport(
                            context,
                            phone: _contact.phone,
                            isAmharic: isAm,
                          ),
                        ),
                    ],
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAm
                            ? 'ለማንኛውም ጥያቄ፣ አስተያየት ወይም የቴክኒክ እገዛ ከታች ያለውን የውስጥ የድጋፍ ገጽ ይጠቀሙ።'
                            : 'For questions, feedback, or account support, please use the in-app Feedback & Reports page below.',
                        style: GoogleFonts.notoSansEthiopic(
                          fontSize: 13,
                          height: 1.5,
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
                          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                          label: Text(
                            isAm ? 'አስተያየት እና ሪፖርት ክፈት' : 'Open Feedback & Reports',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryBlue,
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
            ],
          ),
        ),
      ),
    );
  }
}

class _DeveloperTextRow extends StatelessWidget {
  final String label;
  final String value;
  final Color textColor;
  final Color subColor;
  final Color accentColor;
  final VoidCallback onTap;

  const _DeveloperTextRow({
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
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
          const SizedBox(height: 3),
          SelectableText(
            value,
            onTap: onTap,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: accentColor,
            ),
          ),
        ],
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
                                isAm ? 'የሁለተኛ ደረጃ መማሪያ መተግበሪያ' : 'Grade 9–12 Learning App',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 17.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAm
                                    ? 'የኢትዮጵያ ሥርዓተ-ትምህርት መማሪያ • v1.0.16'
                                    : 'Ethiopian Curriculum Companion • v1.0.16',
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
                icon: Icons.support_agent_rounded,
                iconColor: const Color(0xFF7C3AED),
                title: isAm ? '4. ድጋፍ እና አስተያየት' : '4. Student Support & Inquiries',
                body: isAm
                    ? 'ለማንኛውም የትምህርት፣ የመለያ ወይም የቴክኒክ እገዛ በመተግበሪያው ውስጥ ያለውን "Feedback & Reports" ገጽ ይጠቀሙ።'
                    : 'For content corrections, account support, or general questions, use the in-app Feedback & Reports page from the menu.',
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
                title: isAm ? '7. የመመሪያ ጥያቄዎች እና መገናኛ' : '7. Privacy Contact & Policy Updates',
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
