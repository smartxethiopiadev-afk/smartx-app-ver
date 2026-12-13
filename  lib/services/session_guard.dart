import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'credential_auth_service.dart';
import 'device_session_service.dart';
import 'subscription_service.dart';

/// Zero-Polling Session Guard Service.
/// Validates the active single-device session ONLY on:
/// 1) App startup / resume
/// 2) Right before downloading or opening protected content (`validateBeforeAction`)
class SessionGuard {
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static bool _isChecking = false;
  static bool _isLockoutDialogShown = false;
  static DateTime? _lastSilentCheckAt;

  static const String supersededMessageAm =
      'ይህ መለያ በሌላ ስልክ ላይ አሁን ገብቷል። አንድ መለያ በአንድ ጊዜ በአንድ ስልክ ብቻ ነው የሚፈቀደው።';
  static const String supersededMessageEn =
      'This account is active on another device or was logged out by support. Only one device is permitted at a time.';

  /// Deprecated no-op kept solely so legacy callers compile without starting any Timer.
  static void startPeriodicMonitoring() {}

  /// Deprecated no-op kept for interface compatibility.
  static void stopMonitoring() {}

  /// Checks active session once (e.g. on app startup or resume) with a short
  /// 12-second cooldown so rapid screen switches never waste bandwidth.
  static Future<bool> checkActiveSessionSilently({bool force = false}) async {
    if (_isChecking || _isLockoutDialogShown) return true;

    final now = DateTime.now();
    if (!force &&
        _lastSilentCheckAt != null &&
        now.difference(_lastSilentCheckAt!) < const Duration(seconds: 12)) {
      return true;
    }

    _isChecking = true;
    _lastSilentCheckAt = now;

    try {
      final isAuth = await CredentialAuthService.isAuthenticated();
      if (!isAuth) {
        return true;
      }

      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('is_demo_reviewer_account') == true) {
        return true;
      }
      final phone = prefs.getString('user_phoneNumber') ??
          prefs.getString('phone_number') ??
          '';
      if (phone.isEmpty) {
        return true;
      }

      final result = await SessionService.validateActiveSession(phone);
      if (result.status == SessionValidationStatus.supersededByNewLogin ||
          result.status == SessionValidationStatus.accountSuspended) {
        await triggerSessionRevokedLockout();
        return false;
      }
      if (result.isValid && result.studentData != null) {
        await SubscriptionService.applyStudentSubscriptionRecord(
          result.studentData!,
        );
      }
    } catch (e) {
      debugPrint('[SessionGuard] Silent check notice: $e');
    } finally {
      _isChecking = false;
    }
    return true;
  }

  /// Validates session right before playing video, downloading files, or opening saved lessons.
  static Future<bool> validateBeforeAction([BuildContext? context]) async {
    try {
      final isAuth = await CredentialAuthService.isAuthenticated();
      if (!isAuth) {
        return true;
      }

      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('is_demo_reviewer_account') == true) {
        return true;
      }
      final phone = prefs.getString('user_phoneNumber') ??
          prefs.getString('phone_number') ??
          '';
      if (phone.isEmpty) return true;

      final result = await SessionService.validateActiveSession(phone);
      if (result.status == SessionValidationStatus.supersededByNewLogin ||
          result.status == SessionValidationStatus.accountSuspended) {
        if (context != null && context.mounted) {
          await triggerSessionRevokedLockout(context);
        } else {
          await triggerSessionRevokedLockout();
        }
        return false;
      }
      if (result.isValid && result.studentData != null) {
        await SubscriptionService.applyStudentSubscriptionRecord(
          result.studentData!,
        );
      }
      return true;
    } catch (e) {
      debugPrint('[SessionGuard] validateBeforeAction notice: $e');
      return true;
    }
  }

  /// Executes immediate lockout: clears local session + deletes ALL offline files (Rule 3).
  static Future<void> triggerSessionRevokedLockout(
      [BuildContext? context]) async {
    if (_isLockoutDialogShown) return;
    _isLockoutDialogShown = true;

    await CredentialAuthService.logout();

    final BuildContext? targetContext =
        (context != null && context.mounted) ? context : navigatorKey.currentContext;

    if (targetContext == null || !targetContext.mounted) {
      debugPrint('[SessionGuard] Cannot show dialog: null or unmounted context');
      _isLockoutDialogShown = false;
      return;
    }

    await showDialog(
      context: targetContext,
      barrierDismissible: false,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
        final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
        final textSecondary =
            isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

        return PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: cardBg,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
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
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF7F1D1D).withValues(alpha: 0.25)
                        : const Color(0xFFFEF2F2),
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
                        child: Icon(Icons.info_outline_rounded,
                            color: Color(0xFFDC2626), size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          supersededMessageAm,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            height: 1.5,
                            color: isDark
                                ? const Color(0xFFFCA5A5)
                                : const Color(0xFF991B1B),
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
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0F172A)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.3)),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.support_agent_rounded,
                          size: 18, color: Color(0xFF0284C7)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'እርዳታ ከፈለጉ በመተግበሪያው ውስጥ ያለውን Feedback & Reports ወይም @Ethioconcept_centerteam ይጠቀሙ',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0284C7),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton(
                    onPressed: () {
                      _isLockoutDialogShown = false;
                      Navigator.of(ctx).pop();
                      if (navigatorKey.currentState != null) {
                        navigatorKey.currentState!
                            .popUntil((route) => route.isFirst);
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(
                          color: isDark
                              ? const Color(0xFF475569)
                              : const Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text(
                      'እሺ (ዝጋ)',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13.5),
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