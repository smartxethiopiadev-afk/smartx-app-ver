import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

enum ErrorCategory {
  network,
  serverError,
  invalidCredentials,
  alreadyRegistered,
  rateLimited,
  inactiveAccount,
  validation,
  invalidCode,
  deviceMismatch,
  accountNotFound,
  expired,
  general,
}

/// A user-friendly, actionable error card designed to replace harsh red alert boxes.
class FriendlyErrorCard extends StatelessWidget {
  final String errorMessage;
  final bool isDarkMode;
  final String languageCode;
  final ErrorCategory? category;
  final VoidCallback? onRetry;
  final VoidCallback? onAction;
  final String? actionLabel;
  final VoidCallback? onDismiss;

  const FriendlyErrorCard({
    super.key,
    required this.errorMessage,
    required this.isDarkMode,
    required this.languageCode,
    this.category,
    this.onRetry,
    this.onAction,
    this.actionLabel,
    this.onDismiss,
  });

  static ErrorCategory categorizeError(String error) {
    final lower = error.toLowerCase();

    if (lower.contains('too many failed') ||
        lower.contains('rate limit') ||
        lower.contains('try again in ') ||
        lower.contains('በተደጋጋሚ')) {
      return ErrorCategory.rateLimited;
    }
    if (lower.contains('already registered') ||
        lower.contains('second account') ||
        lower.contains('ተመዝግቧል')) {
      return ErrorCategory.alreadyRegistered;
    }
    if (lower.contains('suspended') ||
        lower.contains('inactive account') ||
        lower.contains('ታግዷል')) {
      return ErrorCategory.inactiveAccount;
    }
    if (lower.contains('another device') ||
        lower.contains('previous device') ||
        lower.contains('device mismatch') ||
        lower.contains('በሌላ ስልክ')) {
      return ErrorCategory.deviceMismatch;
    }
    if (lower.contains('account not found') ||
        lower.contains('no account found') ||
        lower.contains('unregistered') ||
        lower.contains('አልተገኘም')) {
      return ErrorCategory.accountNotFound;
    }
    if (lower.contains('incorrect phone') ||
        lower.contains('incorrect password') ||
        lower.contains('wrong password') ||
        lower.contains('የይለፍ ቃል ስህተት')) {
      return ErrorCategory.invalidCredentials;
    }
    if (lower.contains('must be at least') ||
        lower.contains('valid ethiopian phone') ||
        lower.contains('do not match') ||
        lower.contains('please enter your') ||
        lower.contains('ትክክለኛ') ||
        lower.contains('አይመሳሰሉም') ||
        lower.contains('ቢያንስ')) {
      return ErrorCategory.validation;
    }
    if (lower.contains('server error') ||
        lower.contains('service error') ||
        lower.contains('temporarily unavailable') ||
        lower.contains('authorization error') ||
        lower.contains('unexpected server response') ||
        lower.contains('unexpected response') ||
        lower.contains('በሰርቨር') ||
        lower.contains('የሰርቨር') ||
        lower.contains('የአገልግሎት ችግር')) {
      return ErrorCategory.serverError;
    }
    if (lower.contains('no internet') ||
        lower.contains('internet connection') ||
        lower.contains('wi-fi') ||
        lower.contains('timed out') ||
        lower.contains('could not reach') ||
        lower.contains('network error') ||
        lower.contains('socket') ||
        lower.contains('በይነመረብ')) {
      return ErrorCategory.network;
    }
    if (lower.contains('activation code') ||
        lower.contains('invalid code') ||
        lower.contains('የማግበሪያ ኮድ')) {
      return ErrorCategory.invalidCode;
    }
    if (lower.contains('expired') ||
        lower.contains('አብቅቷል') ||
        lower.contains('ጊዜው')) {
      return ErrorCategory.expired;
    }
    return ErrorCategory.general;
  }

  /// Displays a friendly snackbar with actionable feedback
  static void showErrorSnackBar(
    BuildContext context, {
    required String message,
    required String languageCode,
    ErrorCategory? category,
    VoidCallback? onRetry,
  }) {
    final isAm = languageCode == 'am';
    final resolvedCategory = category ?? categorizeError(message);

    IconData icon;
    Color iconColor;
    String friendlyTitle;

    switch (resolvedCategory) {
      case ErrorCategory.network:
        icon = Icons.wifi_off_rounded;
        iconColor = const Color(0xFFF59E0B);
        friendlyTitle = isAm ? 'የኔትወርክ ግንኙነት' : 'Connection Issue';
        break;
      case ErrorCategory.serverError:
        icon = Icons.cloud_off_rounded;
        iconColor = const Color(0xFFF97316);
        friendlyTitle = isAm ? 'የሰርቨር አገልግሎት ችግር' : 'Server Service Issue';
        break;
      case ErrorCategory.invalidCredentials:
        icon = Icons.password_rounded;
        iconColor = const Color(0xFFF43F5E);
        friendlyTitle = isAm ? 'የመግቢያ መረጃ ስህተት' : 'Invalid Credentials';
        break;
      case ErrorCategory.alreadyRegistered:
        icon = Icons.how_to_reg_rounded;
        iconColor = const Color(0xFF0284C7);
        friendlyTitle = isAm ? 'ቁጥሩ አስቀድሞ ተመዝግቧል' : 'Already Registered';
        break;
      case ErrorCategory.rateLimited:
        icon = Icons.timer_off_rounded;
        iconColor = const Color(0xFFF59E0B);
        friendlyTitle = isAm ? 'በተደጋጋሚ ሙከራ ታግዷል' : 'Too Many Attempts';
        break;
      case ErrorCategory.inactiveAccount:
        icon = Icons.block_rounded;
        iconColor = const Color(0xFFEF4444);
        friendlyTitle = isAm ? 'የተዘጋ መለያ' : 'Account Suspended';
        break;
      case ErrorCategory.validation:
        icon = Icons.edit_note_rounded;
        iconColor = const Color(0xFFF59E0B);
        friendlyTitle = isAm ? 'የተሳሳተ ግቤት' : 'Check Your Details';
        break;
      case ErrorCategory.invalidCode:
        icon = Icons.vpn_key_off_rounded;
        iconColor = const Color(0xFFF43F5E);
        friendlyTitle = isAm ? 'የማግበሪያ ኮድ ስህተት' : 'Verification Issue';
        break;
      case ErrorCategory.deviceMismatch:
        icon = Icons.phonelink_lock_rounded;
        iconColor = const Color(0xFF8B5CF6);
        friendlyTitle = isAm ? 'የመሳሪያ ማረጋገጫ' : 'Device Security';
        break;
      case ErrorCategory.accountNotFound:
        icon = Icons.person_search_rounded;
        iconColor = const Color(0xFF0284C7);
        friendlyTitle = isAm ? 'መለያ አልተገኘም' : 'Account Not Found';
        break;
      case ErrorCategory.expired:
        icon = Icons.history_toggle_off_rounded;
        iconColor = const Color(0xFFF59E0B);
        friendlyTitle = isAm ? 'የአገልግሎት ጊዜ' : 'Subscription Notice';
        break;
      case ErrorCategory.general:
        icon = Icons.info_outline_rounded;
        iconColor = const Color(0xFF0284C7);
        friendlyTitle = isAm ? 'ማስታወሻ' : 'Notice';
        break;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E293B),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    friendlyTitle,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: GoogleFonts.notoSansEthiopic(
                      fontSize: 12,
                      color: const Color(0xFFCBD5E1),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        action: onRetry != null
            ? SnackBarAction(
                label: isAm ? 'እንደገና' : 'Retry',
                textColor: const Color(0xFF38BDF8),
                onPressed: onRetry,
              )
            : null,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = languageCode == 'am';
    final resolvedCategory = category ?? categorizeError(errorMessage);

    IconData icon;
    Color accentColor;
    String friendlyTitle;
    String actionableTip;

    switch (resolvedCategory) {
      case ErrorCategory.network:
        icon = Icons.wifi_off_rounded;
        accentColor = const Color(0xFFF59E0B);
        friendlyTitle = isAm ? 'የበይነመረብ ግንኙነት ችግር' : 'Network Connection Issue';
        actionableTip = isAm
            ? 'እባክዎ የሞባይል ዳታ ወይም ዋይፋይ መብራቱን ያረጋግጡና እንደገና ይሞክሩ።'
            : 'Please check your Wi-Fi or mobile data connection and try again.';
        break;
      case ErrorCategory.serverError:
        icon = Icons.cloud_off_rounded;
        accentColor = const Color(0xFFF97316);
        friendlyTitle = isAm ? 'የሰርቨር አገልግሎት ችግር' : 'Server Service Issue';
        actionableTip = isAm
            ? 'ይህ የእርስዎ ኢንተርኔት ችግር አይደለም፤ እባክዎ ትንሽ ቆይተው ይሞክሩ ወይም ድጋፍ ሰጪን ያነጋግሩ።'
            : 'This is a temporary service issue on the server. Please try again shortly or contact support.';
        break;
      case ErrorCategory.invalidCredentials:
        icon = Icons.password_rounded;
        accentColor = const Color(0xFFF43F5E);
        friendlyTitle = isAm ? 'ስልክ ወይም የይለፍ ቃል ስህተት' : 'Incorrect Login Details';
        actionableTip = isAm
            ? 'ስልክ ቁጥርዎን እና የይለፍ ቃልዎን በትክክል ማስገባትዎን አረጋግጠው እንደገና ይሞክሩ።'
            : 'Double-check your phone number and password (no extra spaces) and try again.';
        break;
      case ErrorCategory.alreadyRegistered:
        icon = Icons.how_to_reg_rounded;
        accentColor = const Color(0xFF0284C7);
        friendlyTitle = isAm ? 'ቁጥሩ አስቀድሞ ተመዝግቧል' : 'Phone Already Registered';
        actionableTip = isAm
            ? 'በዚህ ስልክ ቁጥር አስቀድመው መለያ ከፍተዋል። ከታች "ወደ መግቢያ ሂድ" የሚለውን ይጫኑ።'
            : 'An account with this number already exists. Use Sign In instead.';
        break;
      case ErrorCategory.rateLimited:
        icon = Icons.timer_off_rounded;
        accentColor = const Color(0xFFF59E0B);
        friendlyTitle = isAm ? 'በጊዜያዊነት ታግዷል' : 'Too Many Failed Attempts';
        actionableTip = isAm
            ? 'ለመለያዎ ደህንነት ሲባል ለጥቂት ሰከንዶች ቆይቶ እንደገና መሞከር ያስፈልጋል።'
            : 'For account security, please wait until the cooldown finishes before trying again.';
        break;
      case ErrorCategory.inactiveAccount:
        icon = Icons.block_rounded;
        accentColor = const Color(0xFFEF4444);
        friendlyTitle = isAm ? 'መለያው በጊዜያዊነት ታግዷል' : 'Account Suspended';
        actionableTip = isAm
            ? 'መለያዎን ለማስከፈት እባክዎ የድጋፍ ስልክ ቁጥራችንን ያነጋግሩ።'
            : 'Please contact support using the phone number below to reactivate your account.';
        break;
      case ErrorCategory.validation:
        icon = Icons.edit_note_rounded;
        accentColor = const Color(0xFFF59E0B);
        friendlyTitle = isAm ? 'የተሳሳተ መረጃ' : 'Please Check Your Input';
        actionableTip = isAm
            ? 'የተጠየቁትን ሳጥኖች በትክክል መሙላትዎን አረጋግጠው እንደገና ይሞክሩ።'
            : 'Verify the highlighted requirement above and submit again.';
        break;
      case ErrorCategory.invalidCode:
        icon = Icons.vpn_key_off_rounded;
        accentColor = const Color(0xFFF43F5E);
        friendlyTitle = isAm ? 'የማግበሪያ ኮድ አልተገኘም' : 'Invalid Activation Code';
        actionableTip = isAm
            ? 'የፊደላት ወይም የቁጥሮች ስህተት አለመኖሩን አረጋግጠው በድጋሚ ያስገቡ።'
            : 'Please check for typos or spaces and re-enter your code.';
        break;
      case ErrorCategory.deviceMismatch:
        icon = Icons.phonelink_lock_rounded;
        accentColor = const Color(0xFF8B5CF6);
        friendlyTitle = isAm ? 'የመሳሪያ ጥበቃ ማረጋገጫ' : 'Active on Another Device';
        actionableTip = isAm
            ? 'በሌላ ስልክ ላይ ከመለያዎ ሳይወጡ (Log out) በዚህ ስልክ መግባት አይችሉም።'
            : 'Please log out from your previous device first before signing in here.';
        break;
      case ErrorCategory.accountNotFound:
        icon = Icons.person_search_rounded;
        accentColor = const Color(0xFF0284C7);
        friendlyTitle = isAm ? 'መለያ አልተገኘም' : 'Account Not Found';
        actionableTip = isAm
            ? 'ስልክ ቁጥሩ ትክክል መሆኑን ያረጋግጡ ወይም አዲስ ተማሪ ከሆኑ ይመዝገቡ።'
            : 'Check the phone number or register as a new student first.';
        break;
      case ErrorCategory.expired:
        icon = Icons.history_toggle_off_rounded;
        accentColor = const Color(0xFFF59E0B);
        friendlyTitle = isAm ? 'የአገልግሎት ጊዜ ተጠናቋል' : 'Subscription Notice';
        actionableTip = isAm
            ? 'የትምህርት ፓኬጁን በድጋሚ ለማስቀጠል ፈቃድዎን ያድሱ።'
            : 'Please renew your subscription to access all updated lessons.';
        break;
      case ErrorCategory.general:
        icon = Icons.info_outline_rounded;
        accentColor = const Color(0xFF0284C7);
        friendlyTitle = isAm ? 'ማሳሰቢያ' : 'Notice';
        actionableTip = isAm
            ? 'እባክዎ መረጃውን አረጋግጠው እንደገና ይሞክሩ።'
            : 'Please verify the details and try again.';
        break;
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: isDarkMode ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accentColor.withValues(alpha: isDarkMode ? 0.35 : 0.25),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accentColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      friendlyTitle,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: isDarkMode ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      errorMessage,
                      style: GoogleFonts.notoSansEthiopic(
                        fontSize: 12,
                        color: isDarkMode ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.lightbulb_outline_rounded,
                          size: 14,
                          color: accentColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            actionableTip,
                            style: GoogleFonts.notoSansEthiopic(
                              fontSize: 11,
                              color: isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onDismiss != null)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  color: isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  onPressed: onDismiss,
                ),
            ],
          ),
          if (onRetry != null || onAction != null) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onRetry != null)
                  TextButton.icon(
                    onPressed: onRetry,
                    icon: Icon(Icons.refresh_rounded, size: 15, color: accentColor),
                    label: Text(
                      isAm ? 'እንደገና ሞክር' : 'Retry',
                      style: GoogleFonts.notoSansEthiopic(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: accentColor,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                if (onAction != null && actionLabel != null) ...[
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: onAction,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(
                      actionLabel!,
                      style: GoogleFonts.notoSansEthiopic(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
