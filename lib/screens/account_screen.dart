import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/subscription_service.dart';
import '../widgets/account_tools_section.dart';
import '../widgets/account_upgrade_dialog.dart';
import '../widgets/register_student_dialog.dart';
import '../widgets/start_package_card.dart';
import 'payment_receipt_control_screen.dart';

/// The Account tab.
class AccountScreen extends StatefulWidget {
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

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen>
    with WidgetsBindingObserver {
  /// The grade the student registered with (not the Library tab filter).
  int? _registeredGrade;

  bool get isDarkMode => widget.isDarkMode;
  String get languageCode => widget.languageCode;
  bool get isLoggedIn => widget.isLoggedIn;
  String get name => widget.name;
  String get phone => widget.phone;
  int get grade => _registeredGrade ?? widget.grade;
  Future<void> Function() get onReload => widget.onReload;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SubscriptionService.addListener(_refresh);
    _loadGrade();
  }

  @override
  void didUpdateWidget(covariant AccountScreen old) {
    super.didUpdateWidget(old);
    _loadGrade();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A package may have expired while the app was in the background.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SubscriptionService.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _loadGrade() async {
    final prefs = await SharedPreferences.getInstance();
    final value = widget.isLoggedIn ? prefs.getInt('user_grade') : null;
    if (mounted && value != _registeredGrade) {
      setState(() => _registeredGrade = value);
    }
  }

  String _t(String en, String am) => languageCode == 'am' ? am : en;

  Widget _header() {
    final premium = SubscriptionService.getUnlockedPackagesSync().isNotEmpty;
    Widget chip(IconData icon, String text, Color color) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(text,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ]),
        );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF0F172A) : const Color(0xFF0D2353),
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(34)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                  color: premium ? const Color(0xFFFBBF24) : Colors.white38,
                  width: 2),
            ),
            child: CircleAvatar(
              radius: 27,
              backgroundColor: Colors.white,
              child: Text(
                isLoggedIn && name.trim().isNotEmpty
                    ? name.trim().characters.first.toUpperCase()
                    : '?',
                style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0D2353)),
              ),
            ),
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
                if (isLoggedIn) ...[
                  if (phone.isNotEmpty)
                    Text(phone,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12.5)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    chip(Icons.school_rounded,
                        '${_t('Grade', 'ክፍል')} $grade', Colors.white),
                    chip(
                        premium ? Icons.star_rounded : Icons.person_rounded,
                        premium ? _t('Premium', 'ፕሪሚየም') : _t('Free', 'ነፃ'),
                        premium ? const Color(0xFFFBBF24) : Colors.white),
                  ]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Register and Login side by side inside one box.
  Widget _authBox() {
    Widget option(IconData icon, String label, Color color,
            Future<void> Function() open) =>
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () async {
              await open();
              if (mounted) await onReload();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(children: [
                CircleAvatar(
                    radius: 28,
                    backgroundColor: color,
                    child: Icon(icon, color: Colors.white, size: 28)),
                const SizedBox(height: 8),
                Text(label,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: isDarkMode
                            ? Colors.white
                            : const Color(0xFF0D2353))),
              ]),
            ),
          ),
        );

    return Material(
      color: isDarkMode ? const Color(0xFF1E293B) : Colors.white,
      elevation: 3,
      shadowColor: const Color(0x330D2353),
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(children: [
          option(
              Icons.person_add_rounded,
              _t('Register', 'ይመዝገቡ'),
              const Color(0xFF2563EB),
              () async => RegisterStudentDialog.show(context,
                  isDarkMode: isDarkMode,
                  languageCode: languageCode,
                  initialGrade: grade,
                  onSuccess: onReload)),
          Container(width: 1, height: 64, color: const Color(0x3394A3B8)),
          option(
              Icons.login_rounded,
              _t('Login', 'ይግቡ'),
              const Color(0xFF059669),
              () async => AccountUpgradeDialog.show(context,
                  isDarkMode: isDarkMode,
                  languageCode: languageCode,
                  onSuccess: onReload)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        _header(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
        if (isLoggedIn) ...[
          const SizedBox(height: 14),
          StartPackageCard(
            languageCode: languageCode,
            isDarkMode: isDarkMode,
            onStarted: onReload,
            onUpload: () async {
              await PaymentReceiptControlScreen.open(context,
                  isDarkMode: isDarkMode,
                  languageCode: languageCode,
                  defaultGrade: grade);
              if (mounted) await onReload();
            },
          ),
        ] else ...[
          const SizedBox(height: 14),
          _authBox(),
        ],
        AccountToolsSection(
          isDarkMode: isDarkMode,
          languageCode: languageCode,
          isLoggedIn: isLoggedIn,
          grade: grade,
          onDownloads: widget.onDownloads,
          onToggleTheme: widget.onToggleTheme,
          onToggleLanguage: widget.onToggleLanguage,
          onLogout: widget.onLogout,
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text('v1.0.17 (17)',
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
        ),
            ],
          ),
        ),
      ],
    );
  }
}
