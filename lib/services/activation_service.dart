import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'subscription_service.dart';

/// Admin Direct Phone Upgrade Synchronization Service
/// Activation code system has been deprecated in favor of direct
/// Admin upgrades using the student's phone number on the `students` table.
class ActivationService {
  /// Checks and syncs upgrades applied by Admin for a given student phone number.
  static Future<bool> syncAdminUpgradeForPhone(String phone) async {
    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phone);
    if (cleanPhone.isEmpty) return false;

    try {
      final supabase = Supabase.instance.client;
      final res = await supabase
          .from('students')
          .select('unlocked_packages, subscription_status, subscription_activated_at, subscription_expires_at, is_active')
          .eq('phone_number', cleanPhone)
          .maybeSingle();

      if (res != null) {
        await SubscriptionService.applyStudentSubscriptionRecord(res);
        return true;
      }
    } catch (e) {
      debugPrint('[ActivationService] syncAdminUpgrade notice: $e');
    }
    return false;
  }
}
