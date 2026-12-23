import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../screens/feedback_report_screen.dart';
import '../screens/menu_pages.dart';
import '../screens/student_progress_screen.dart';

/// Progress, downloads, settings, help and account actions for the Account tab.
class AccountToolsSection extends StatelessWidget {
  final bool isDarkMode;
  final String languageCode;
  final bool isLoggedIn;
  final int grade;
  final VoidCallback onDownloads;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleLanguage;
  final VoidCallback onLogout;

  const AccountToolsSection({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    required this.isLoggedIn,
    required this.grade,
    required this.onDownloads,
    required this.onToggleTheme,
    required this.onToggleLanguage,
    required this.onLogout,
  });

  String _t(String en, String am) => languageCode == 'am' ? am : en;

  void _push(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  Future<void> _support() => launchUrl(
      Uri.parse('https://t.me/Ethioconcept_centerteam'),
      mode: LaunchMode.externalApplication);

  void _deleteRequest(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('Delete account', 'መለያ ማጥፋት')),
        content: Text(_t(
            'Send a deletion request with your registered phone number to our support team on Telegram.',
            'የተመዘገቡበትን ስልክ ቁጥር ጠቅሰው የመሰረዝ ጥያቄዎን በ Telegram ለድጋፍ ቡድናችን ይላኩ።')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_t('Cancel', 'ተው'))),
          TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _support();
              },
              child: Text(_t('Contact support', 'ድጋፍ ያግኙ'),
                  style: const TextStyle(color: Colors.red))),
        ],
      ),
    );
  }

  Widget _group(String title, List<Widget> tiles) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF64748B))),
            const SizedBox(height: 6),
            Material(
              color: isDarkMode ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: Column(children: tiles),
            ),
          ],
        ),
      );

  Widget _tile(IconData icon, String label, VoidCallback onTap,
      {Color color = const Color(0xFF0284C7)}) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color),
      ),
      title: Text(label,
          style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isDarkMode ? Colors.white : const Color(0xFF0F172A))),
      trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _group(_t('Learning', 'ትምህርት'), [
          _tile(
              Icons.insights_rounded,
              _t('My Progress', 'የእኔ እድገት'),
              () => _push(
                  context,
                  StudentProgressScreen(
                      initialGrade: grade,
                      isDarkMode: isDarkMode,
                      languageCode: languageCode))),
          _tile(Icons.download_done_rounded, _t('Downloads', 'የወረዱ ፋይሎች'),
              onDownloads),
        ]),
        _group(_t('Settings', 'ማስተካከያ'), [
          _tile(Icons.language_rounded, _t('አማርኛ', 'English'), onToggleLanguage),
          _tile(
              isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              isDarkMode
                  ? _t('Light mode', 'ብርሃን ገጽታ')
                  : _t('Dark mode', 'ጨለማ ገጽታ'),
              onToggleTheme),
        ]),
        _group(_t('Help', 'እገዛ'), [
          _tile(Icons.send_rounded, _t('Telegram support', 'የ Telegram ድጋፍ'),
              _support),
          _tile(
              Icons.feedback_rounded,
              _t('Feedback & Reports', 'አስተያየትና ሪፖርት'),
              () => _push(
                  context,
                  FeedbackReportScreen(
                      isDarkMode: isDarkMode, languageCode: languageCode))),
          _tile(
              Icons.privacy_tip_rounded,
              _t('Privacy Policy', 'የግላዊነት ፖሊሲ'),
              () => _push(
                  context,
                  PrivacyPolicyPage(
                      isDarkMode: isDarkMode, languageCode: languageCode))),
        ]),
        if (isLoggedIn)
          _group(_t('Account', 'መለያ'), [
            _tile(Icons.logout_rounded, _t('Logout', 'ውጣ'), onLogout),
            _tile(Icons.delete_forever_rounded, _t('Delete account', 'መለያ አጥፋ'),
                () => _deleteRequest(context),
                color: Colors.red),
          ]),
      ],
    );
  }
}
