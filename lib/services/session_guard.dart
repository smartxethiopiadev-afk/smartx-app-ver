import 'dart:async';
import 'package:flutter/material.dart';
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

  /// No-op in No-Polling architecture (kept for backward-compatibility)
  static void startPeriodicMonitoring() {
    // Intentionally no-op to eliminate background server polling.
  }

  /// Stops any monitoring if running
  static void stopMonitoring() {
    // Intentionally no-op
  }

  /// Called by main.dart and video_lesson_screen.dart to check session status
  static Future<bool> checkActiveSessionSilently({
    BuildContext? context,
  }) async {
    return verifySessionBeforeAccess(context: context);
  }

  /// Called by downloads_screen.dart before downloading/viewing content
  static Future<bool> validateBeforeAction({
    BuildContext? context,
  }) async {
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

      // Check if network is available; if offline, allow cached offline continuous access
      final hasNet = await OfflineManager.isNetworkAvailable();
      if (!hasNet) {
        return true;
      }

      final validation = await SessionService.validateActiveSession(phone);
      if (validation.status == SessionValidationStatus.supersededByNewLogin ||
          validation.status == SessionValidationStatus.accountSuspended) {
        await triggerSessionRevokedLockout(context: context);
        return false;
      }

      if (validation.isValid && validation.studentData != null) {
        await SubscriptionService.applyStudentSubscriptionRecord(
            validation.studentData!);
      }

      return validation.isValid;
    } catch (e) {
      debugPrint('[SessionGuard] verifySessionBeforeAccess notice: $e');
      return true;
    }
  }

  /// Enforces immediate device lockout if session was superseded by a new login
  /// on another device, or if the account was suspended.
  static Future<void> triggerSessionRevokedLockout({
    BuildContext? context,
  }) async {
    if (_isLockoutDialogShowing) return;
    _isLockoutDialogShowing = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_authenticated', false);
      await prefs.remove('smart_learn_session_token');
      await prefs.remove('session_token');
      await DeviceService.clearLocalBinding();
      await SessionService.clearSessionToken();
      await SubscriptionService.revokeSession();
    } catch (_) {}

    final targetContext = context ?? navigatorKey.currentContext;
    if (targetContext != null && targetContext.mounted) {
      showDialog(
        context: targetContext,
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