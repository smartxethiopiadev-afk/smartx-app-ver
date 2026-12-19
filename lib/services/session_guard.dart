import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'device_session_service.dart';
import 'offline_manager.dart';
import 'subscription_service.dart';

/// Single-Device Session Enforcer & Guard.
/// Validates session only on critical gates (App Open/Resume, Download, Play)
/// with 0 background periodic polling.
class SessionGuard {
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static bool _isLockoutDialogShowing = false;

  /// A session that was just confirmed valid is trusted for a short time so
  /// opening a PDF / quiz / video does not wait for the network every tap.
  static DateTime? _lastVerifiedAt;
  static const Duration _verifyTtl = Duration(seconds: 90);
  static const Duration _verifyTimeout = Duration(seconds: 4);

  /// No-op in No-Polling architecture (kept for backward-compatibility)
  static void startPeriodicMonitoring() {}

  /// Stops any monitoring if running
  static void stopMonitoring() {}

  /// Called by main.dart and video_lesson_screen.dart
  static Future<bool> checkActiveSessionSilently([
    BuildContext? context,
  ]) async {
    return verifySessionBeforeAccess(context: context);
  }

  /// Called by downloads_screen.dart
  static Future<bool> validateBeforeAction([
    BuildContext? context,
  ]) async {
    return verifySessionBeforeAccess(context: context);
  }

  /// Critical Access Gate: Called before streaming video, opening PDFs,
  /// or starting downloads. Returns `true` if access is permitted.
  static Future<bool> verifySessionBeforeAccess({
    BuildContext? context,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bool isAuth = prefs.getBool('is_authenticated') ?? false;
      if (!isAuth) {
        return false;
      }

      if (prefs.getBool('is_demo_reviewer_account') == true) {
        return true;
      }

      final phone = prefs.getString('user_phoneNumber') ??
          prefs.getString('phone_number') ??
          '';
      if (phone.isEmpty) {
        return false;
      }

      final last = _lastVerifiedAt;
      if (last != null && DateTime.now().difference(last) < _verifyTtl) {
        return true;
      }

      final hasNet = await OfflineManager.isNetworkAvailable();
      if (!hasNet) {
        return true;
      }

      final validation = await SessionService.validateActiveSession(phone)
          .timeout(_verifyTimeout);
      if (validation.status == SessionValidationStatus.supersededByNewLogin ||
          validation.status == SessionValidationStatus.accountSuspended) {
        if (context != null && !context.mounted) {
          await triggerSessionRevokedLockout();
          return false;
        }
        await triggerSessionRevokedLockout(context: context);
        return false;
      }

      if (validation.isValid && validation.studentData != null) {
        await SubscriptionService.applyStudentSubscriptionRecord(
            validation.studentData!);
      }

      if (validation.isValid) {
        _lastVerifiedAt = DateTime.now();
      }
      return validation.isValid;
    } catch (e) {
      debugPrint('[SessionGuard] verifySessionBeforeAccess notice: $e');
      return true;
    }
  }

  /// Enforces immediate device lockout if session was superseded by a new login.
  static Future<void> triggerSessionRevokedLockout({
    BuildContext? context,
  }) async {
    if (_isLockoutDialogShowing) return;
    _isLockoutDialogShowing = true;

    _lastVerifiedAt = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_authenticated', false);
      await prefs.remove('smart_learn_session_token');
      await prefs.remove('session_token');
      await DeviceService.clearLocalBinding();
      await SessionService.clearSessionToken();
      await SubscriptionService.revokeSession();
    } catch (_) {}

    final nav = navigatorKey.currentState;
    if (nav != null && nav.mounted) {
      showDialog(
        context: nav.context,
        barrierDismissible: false,
        builder: (ctx) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.red, size: 28),
                SizedBox(width: 8),
                Text('መለያዎ ተዘግቷል'),
              ],
            ),
            content: const Text(
              'መለያዎ በሌላ ስልክ ላይ ተከፍቷል ወይም ክፍለ-ጊዜዎ (Session) አብቅቷል።\n\n'
              'እባክዎ እንደገና ይግቡ። ስልክዎ ከጠፋ ወይም ከተበላሸ የድጋፍ ቡድናችንን ያነጋግሩ።',
              style: TextStyle(fontSize: 14),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  _isLockoutDialogShowing = false;
                  Navigator.of(ctx).popUntil((route) => route.isFirst);
                },
                child: const Text('እሺ (OK)'),
              ),
            ],
          ),
        ),
      );
    } else {
      _isLockoutDialogShowing = false;
    }
  }
}