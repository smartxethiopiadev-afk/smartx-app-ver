import 'package:flutter/foundation.dart';
import 'session_service.dart';
import 'subscription_service.dart';

/// Admin Direct Phone Upgrade Synchronization Service
/// Syncs upgrades applied by Admin for the currently authenticated single-device session.
class ActivationService {
  /// Checks and syncs upgrades applied by Admin for a given student phone number
  /// via the server-side `validate_student_session` RPC.
  static Future<bool> syncAdminUpgradeForPhone(String phone) async {
    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phone);
    if (cleanPhone.isEmpty) return false;

    try {
      final validation = await SessionService.validateActiveSession(cleanPhone);
      if (validation.isValid && validation.studentData != null) {
        await SubscriptionService.applyStudentSubscriptionRecord(validation.studentData!);
        return true;
      }
    } catch (e) {
      debugPrint('[ActivationService] syncAdminUpgrade notice: $e');
    }
    return false;
  }
}
