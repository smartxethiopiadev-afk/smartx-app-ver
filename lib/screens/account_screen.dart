import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../services/subscription_service.dart';
import '../widgets/account_tools_section.dart';
import '../widgets/account_upgrade_dialog.dart';
import '../widgets/register_student_dialog.dart';
import 'payment_receipt_control_screen.dart';

/// The Account tab.
class AccountScreen extends StatelessWidget {
  final bool isDarkMode;
  final String languageCode;
  final bool isLoggedIn;
  final String name;
  final String phone;
  final int grade;
  final Future<void> Function() onReload;
  final VoidCallback onDownloads;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleLanguage;
  final VoidCallback onLogout;

  const AccountScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    required this.isLoggedIn,
    required this.name,
    required this.phone,
    required this.grade,
    required this.onReload,
    required this.onDownloads,
    required this.onToggleTheme,
    required this.onToggleLanguage,
    required this.onLogout,
  });

  String _t(String en, String am) => languageCode == 'am' ? am : en;

  Widget _header() {
    final premium =
        SubscriptionService.getUnlockedPackagesSync().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFF0369A1), Color(0xFF0EA5E9)]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 30,
            backgroundColor: Colors.white,
            child: Icon(Icons.person_rounded,
                size: 34, color: Color(0xFF0369A1)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isLoggedIn && name.isNotEmpty ? name : _t('Guest', 'እንግዳ'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white),
                ),
                if (isLoggedIn && phone.isNotEmpty)
                  Text(phone, style: const TextStyle(color: Colors.white)),
                const SizedBox(height: 6),
                Text(
                  '${_t('Grade', 'ክፍል')} $grade  •  ${premium ? '⭐ Premium' : 'Free'}',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _button(String label, IconData icon, Future<void> Function() action,
      {bool filled = true}) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(50)),
      shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    );
    Future<void> run() async {
      await action();
      await onReload();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: filled
          ? FilledButton.icon(
              style: style,
              onPressed: run,
              icon: Icon(icon),
              label: Text(label))
          : OutlinedButton.icon(
              style: style,
              onPressed: run,
              icon: Icon(icon),
              label: Text(label)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _header(),
        if (isLoggedIn)
          _button(
              _t('Packages & receipt upload', 'ፓኬጅ እና ደረሰኝ መላኪያ'),
              Icons.workspace_premium_rounded,
              () => PaymentReceiptControlScreen.open(context,
                  isDarkMode: isDarkMode,
                  languageCode: languageCode,
                  defaultGrade: grade))
        else ...[
          _button(
              _t('Register', 'ይመዝገቡ'),
              Icons.person_add_rounded,
              () => RegisterStudentDialog.show(context,
                  isDarkMode: isDarkMode,
                  languageCode: languageCode,
                  initialGrade: grade,
                  onSuccess: onReload)),
          _button(
              _t('Login', 'ይግቡ'),
              Icons.login_rounded,
              () => AccountUpgradeDialog.show(context,
                  isDarkMode: isDarkMode,
                  languageCode: languageCode,
                  onSuccess: onReload),
              filled: false),
        ],
        AccountToolsSection(
          isDarkMode: isDarkMode,
          languageCode: languageCode,
          isLoggedIn: isLoggedIn,
          grade: grade,
          onDownloads: onDownloads,
          onToggleTheme: onToggleTheme,
          onToggleLanguage: onToggleLanguage,
          onLogout: onLogout,
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text('v1.0.17 (17)',
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
        ),
      ],
    );
  }
}
