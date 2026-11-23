import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../screens/login_activation_screen.dart';
import 'payment_receipt_dialog.dart';

/// Direct Admin Upgrade Info Dialog
/// Activation code system has been completely removed.
/// Upgrades are applied directly by Admin via student phone number.
class PackageUnlockDialog extends StatelessWidget {
  final bool isDarkMode;
  final String languageCode;
  final int? preferredGrade;
  final String? preferredSubject;
  final VoidCallback? onActivated;

  const PackageUnlockDialog({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.preferredGrade,
    this.preferredSubject,
    this.onActivated,
  });

  static Future<bool?> show(
    BuildContext context, {
    required bool isDarkMode,
    required String languageCode,
    int? preferredGrade,
    String? preferredSubject,
    VoidCallback? onActivated,
  }) async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => PackageUnlockDialog(
        isDarkMode: isDarkMode,
        languageCode: languageCode,
        preferredGrade: preferredGrade,
        preferredSubject: preferredSubject,
        onActivated: onActivated,
      ),
    );
  }

  static const String supportPhone = '09xxxxxxxx';

  @override
  Widget build(BuildContext context) {
    final bool isDark = isDarkMode;
    final bool isAm = languageCode == 'am';

    final Color cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return AlertDialog(
      backgroundColor: cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      contentPadding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              color: Color(0xFF10B981),
              size: 40,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isAm ? 'የአካውንት ማሻሻያ (Admin Upgrade)' : 'Account Upgrade',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            isAm
                ? 'የማግበር ሂደቱ በአስተዳዳሪው በቀጥታ በስልክ ቁጥርዎ ይከናወናል። አድሚኑ ፓኬጁን ካሻሻለልዎ በኋላ በቀጥታ በስልክ ቁጥርዎ እና የይለፍ ቃልዎ በመግባት ሁሉንም ይዘቶች ያገኛሉ።'
                : 'Upgrading is handled directly by Admin using your phone number. Once upgraded, simply log in with your phone number and password to unlock all courses instantly.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 18),

          // Support Phone Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.phone_in_talk_rounded, size: 18, color: Color(0xFF10B981)),
                SizedBox(width: 8),
                Text(
                  'እርዳታ ከፈለጉ በ $supportPhone ይደውሉልን',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF10B981),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Primary Action: Submit Payment Screenshot & Ref
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: () {
                PaymentReceiptDialog.show(
                  context,
                  isDarkMode: isDarkMode,
                  languageCode: languageCode,
                  defaultGrade: preferredGrade ?? 12,
                  defaultPackage: preferredSubject != null
                      ? '$preferredSubject Premium Course'
                      : 'All Subjects Package',
                );
              },
              icon: const Icon(Icons.add_photo_alternate_rounded, size: 20),
              label: Text(
                isAm ? 'የክፍያ ስክሪንሾት ላክ (Upload Receipt)' : 'Send Payment Receipt',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w900,
                  fontSize: 13.5,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E60D5),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Action 1: Login to sync upgraded packages
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                LoginActivationScreen.push(
                  context,
                  isDarkMode: isDarkMode,
                  languageCode: languageCode,
                  preferredGrade: preferredGrade ?? 12,
                ).then((loggedIn) {
                  if (loggedIn == true) {
                    onActivated?.call();
                  }
                });
              },
              icon: const Icon(Icons.login_rounded, size: 17),
              label: Text(
                isAm ? 'በስልክ ቁጥርዎ ይግቡ (Login)' : 'Sign In with Phone',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF0284C7),
                side: const BorderSide(color: Color(0xFF0284C7)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Action 2: Direct call support
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              onPressed: () async {
                final Uri telUri = Uri.parse('tel:$supportPhone');
                if (await canLaunchUrl(telUri)) {
                  await launchUrl(telUri);
                }
              },
              icon: const Icon(Icons.phone_forwarded_rounded, size: 18),
              label: const Text(
                'ለእርዳታ ደውል ($supportPhone)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF10B981),
                side: const BorderSide(color: Color(0xFF10B981)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 6),

          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              isAm ? 'ዝጋ' : 'Close',
              style: TextStyle(color: textSecondary, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Backward compatibility alias
typedef ActivationCodeDialog = PackageUnlockDialog;
