import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'credential_auth_service.dart';
import 'device_session_service.dart';

/// Single Active Device / Session Guard (Kill-Switch) Service
/// Enforces the strict rule: A student phone number can only be actively logged in
/// on ONE device at a time.
/// 
/// Automatically verifies remote UUID v4 session token periodically and before
/// playing videos, downloading materials, or opening offline downloaded content.
class SessionGuard {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static Timer? _guardTimer;
  static bool _isChecking = false;
  static bool _isLockoutDialogShown = false;

  static const String supportPhone = '09xxxxxxxx';
  static const String supersededMessageAm =
      'ይህ መለያ በሌላ ስልክ ላይ አሁን ገብቷል። አንድ መለያ በአንድ ጊዜ በአንድ ስልክ ብቻ ነው የሚፈቀደው።';
  static const String supersededMessageEn =
      'This account has been logged in on another device. Only one device is permitted at a time.';

  /// Starts the periodic session monitor timer (runs every 25 seconds).
  static void startPeriodicMonitoring() {
    _guardTimer?.cancel();
    _guardTimer = Timer.periodic(const Duration(seconds: 25), (_) async {
      await checkActiveSessionSilently();
    });
  }

  /// Stops the background monitor timer.
  static void stopMonitoring() {
    _guardTimer?.cancel();
    _guardTimer = null;
  }

  /// Checks the active session against Supabase silently.
  /// If session token has changed, triggers instant logout and lockout modal.
  static Future<bool> checkActiveSessionSilently() async {
    if (_isChecking || _isLockoutDialogShown) return true;
    _isChecking = true;

    try {
      final isAuth = await CredentialAuthService.isAuthenticated();
      if (!isAuth) {
        _isChecking = false;
        return true;
      }

      final prefs = await SharedPreferences.getInstance();
      final phone = prefs.getString('user_phoneNumber') ?? prefs.getString('phone_number') ?? '';
      if (phone.isEmpty) {
        _isChecking = false;
        return true;
      }

      final result = await SessionService.validateActiveSession(phone);
      if (result.status == SessionValidationStatus.supersededByNewLogin) {
        await triggerSessionRevokedLockout();
        _isChecking = false;
        return false;
      }
    } catch (e) {
      debugPrint('[SessionGuard] Silent check notice: $e');
    } finally {
      _isChecking = false;
    }
    return true;
  }

  /// Validates session before playing video, downloading materials, or opening offline lessons.
  /// Returns false if the session is invalid or superseded.
  static Future<bool> validateBeforeAction([BuildContext? context]) async {
    try {
      final isAuth = await CredentialAuthService.isAuthenticated();
      if (!isAuth) {
        // If guest or not logged in, allow action or let paywall handle it
        return true;
      }

      final prefs = await SharedPreferences.getInstance();
      final phone = prefs.getString('user_phoneNumber') ?? prefs.getString('phone_number') ?? '';
      if (phone.isEmpty) return true;

      final result = await SessionService.validateActiveSession(phone);
      if (result.status == SessionValidationStatus.supersededByNewLogin) {
        if (context != null && context.mounted) {
          await triggerSessionRevokedLockout(context);
        } else {
          await triggerSessionRevokedLockout();
        }
        return false;
      }
      return true;
    } catch (e) {
      debugPrint('[SessionGuard] validateBeforeAction notice: $e');
      return true; // Graceful fallback on network glitch
    }
  }

  /// Executes immediate kill-switch: logs out locally and presents the friendly Amharic modal dialog.
  static Future<void> triggerSessionRevokedLockout([BuildContext? context]) async {
    if (_isLockoutDialogShown) return;
    _isLockoutDialogShown = true;

    // 1. Immediately wipe local auth credentials
    await CredentialAuthService.logout();

    // 2. Resolve BuildContext safely
    final BuildContext? targetContext = (context != null && context.mounted)
        ? context
        : navigatorKey.currentContext;

    if (targetContext == null || !targetContext.mounted) {
      debugPrint('[SessionGuard] Cannot show dialog: null or unmounted context');
      _isLockoutDialogShown = false;
      return;
    }

    // 3. Show un-dismissible Lockout Alert Dialog
    await showDialog(
      context: targetContext,
      barrierDismissible: false,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
        final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
        final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

        return PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: cardBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Warning icon badge
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.phonelink_lock_rounded,
                    color: Color(0xFFEF4444),
                    size: 44,
                  ),
                ),
                const SizedBox(height: 18),

                // Main Title
                Text(
                  'የመለያ ማስጠንቀቂያ',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Single Device Active Session Lock',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFEF4444),
                  ),
                ),
                const SizedBox(height: 16),

                // REQUIRED AMHARIC MESSAGE CONTAINER
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.25) : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.info_outline_rounded, color: Color(0xFFDC2626), size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          supersededMessageAm,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            height: 1.5,
                            color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                Text(
                  supersededMessageEn,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 16),

                // Direct Support Badge ($supportPhone)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.3)),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.support_agent_rounded, size: 18, color: Color(0xFF0284C7)),
                      SizedBox(width: 8),
                      Text(
                        'እርዳታ ከፈለጉ በ $supportPhone ይደውሉልን',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Call Support Button
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final Uri telUri = Uri.parse('tel:$supportPhone');
                      if (await canLaunchUrl(telUri)) {
                        await launchUrl(telUri);
                      }
                    },
                    icon: const Icon(Icons.phone_in_talk_rounded, size: 18),
                    label: const Text(
                      'ለእርዳታ ደውል ($supportPhone)',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Dismiss / Continue to Login
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton(
                    onPressed: () {
                      _isLockoutDialogShown = false;
                      Navigator.of(ctx).pop();
                      // Redirect to main or pop to top
                      if (navigatorKey.currentState != null) {
                        navigatorKey.currentState!.popUntil((route) => route.isFirst);
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text(
                      'እሺ (ዝጋ)',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    _isLockoutDialogShown = false;
  }
}
