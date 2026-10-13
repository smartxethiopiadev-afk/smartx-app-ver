import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'session_service.dart';
import 'subscription_service.dart';

enum ActivationStatus {
  success,
  invalidCode,
  alreadyUsedDifferentDevice,
  alreadyUsedSameDevice,
  missingInfo,
  expired,
  networkError,
}

class ActivationResult {
  final ActivationStatus status;
  final bool isSuccess;
  final String? packageId;
  final int? grade;
  final String? subject;
  final String? packageName;
  final String message;

  const ActivationResult({
    required this.status,
    required this.isSuccess,
    this.packageId,
    this.grade,
    this.subject,
    this.packageName,
    required this.message,
  });
}

class ActivationService {
  /// Verify and upgrade student account directly using the `students` table and Session Token
  static Future<ActivationResult> activateCode({
    required String code,
    required String name,
    required String phone,
    String languageCode = 'am',
  }) async {
    final bool isAmharic = languageCode == 'am';
    final cleanName = name.trim();
    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phone);

    if (cleanName.isEmpty) {
      return ActivationResult(
        status: ActivationStatus.missingInfo,
        isSuccess: false,
        message: isAmharic
            ? 'እባክዎ የተማሪውን ሙሉ ስም ያስገቡ።'
            : 'Please enter your full name.',
      );
    }

    if (cleanPhone.isEmpty || cleanPhone.length < 9) {
      return ActivationResult(
        status: ActivationStatus.missingInfo,
        isSuccess: false,
        message: isAmharic
            ? 'እባክዎ ትክክለኛ ስልክ ቁጥር ያስገቡ።'
            : 'Please enter a valid phone number.',
      );
    }

    final sessionToken = await SessionService.rotateSessionToken();

    try {
      final supabase = Supabase.instance.client;

      // 1. If an activation code was entered, attempt atomic database RPC redemption
      if (code.trim().isNotEmpty) {
        try {
          final rpcResp = await supabase.rpc('redeem_activation_code', params: {
            'p_phone': cleanPhone,
            'p_code': code.trim(),
          });
          if (rpcResp != null && rpcResp is Map && rpcResp['success'] == true) {
            debugPrint('[ActivationService] Activation code redeemed successfully: ${rpcResp['package_id']}');
          }
        } catch (rpcErr) {
          debugPrint('[ActivationService] RPC redeem attempt note: $rpcErr');
        }
      }

      final altPhone = cleanPhone.startsWith('0')
          ? '+251${cleanPhone.substring(1)}'
          : cleanPhone;

      final res = await supabase
          .from('students')
          .select('full_name, phone_number, grade, unlocked_packages, subscription_status, subscription_expires_at, is_active')
          .or('phone_number.eq.$cleanPhone,phone_number.eq.$altPhone')
          .maybeSingle();

      if (res == null) {
        return ActivationResult(
          status: ActivationStatus.invalidCode,
          isSuccess: false,
          message: isAmharic
              ? 'በዚህ ስልክ ቁጥር የተመዘገበ ተማሪ አልተገኘም። እባክዎ በአስተዳዳሪው በኩል መመዝገብዎን ያረጋግጡ።'
              : 'No registered student found for this phone number. Please contact admin.',
        );
      }

      final bool isActive = res['is_active'] as bool? ?? true;
      if (!isActive) {
        return ActivationResult(
          status: ActivationStatus.invalidCode,
          isSuccess: false,
          message: isAmharic
              ? 'ይህ መለያ በአስተዳዳሪው ታግዷል።'
              : 'This account is currently suspended.',
        );
      }

      // Check Expiration
      if (res['subscription_expires_at'] != null) {
        final expiresAt = DateTime.tryParse(res['subscription_expires_at'].toString());
        if (expiresAt != null && DateTime.now().toUtc().isAfter(expiresAt.toUtc())) {
          return ActivationResult(
            status: ActivationStatus.expired,
            isSuccess: false,
            message: isAmharic
                ? 'የደንበኝነት ምዝገባዎ ጊዜ አልቋል። እባክዎ ፈቃድዎን ያድሱ።'
                : 'Subscription has expired. Please renew with admin.',
          );
        }
      }

      // Sync Session Token to Supabase
      await SessionService.syncSessionTokenToSupabase(
        phoneNumber: cleanPhone,
        sessionToken: sessionToken,
        fullName: cleanName,
      );

      final int grade = (res['grade'] as num?)?.toInt() ?? 12;
      final List<dynamic>? rawPkgs = res['unlocked_packages'] as List<dynamic>?;
      final List<String> pkgs = rawPkgs != null
          ? rawPkgs.map((e) => e.toString()).toList()
          : <String>['pkg_grade_$grade'];

      await _applyActivationLocally(
        name: cleanName,
        phone: cleanPhone,
        packageId: pkgs.isNotEmpty ? pkgs.first : 'pkg_grade_$grade',
        grade: grade,
        packages: pkgs,
        sessionToken: sessionToken,
        code: code.trim(),
      );

      final readablePkg = _getHumanReadablePackageName(grade, null, pkgs.isNotEmpty ? pkgs.first : '', isAmharic);

      return ActivationResult(
        status: ActivationStatus.success,
        isSuccess: true,
        packageId: pkgs.isNotEmpty ? pkgs.first : 'pkg_grade_$grade',
        grade: grade,
        packageName: readablePkg,
        message: isAmharic
            ? 'እንኳን ደስ አለዎት! $readablePkg በዚህ ስልክ ላይ በተሳካ ሁኔታ ተከፍቷል!'
            : 'Congratulations! $readablePkg has been unlocked on this device.',
      );
    } catch (e) {
      debugPrint('[ActivationService] Activation error: $e');
      return ActivationResult(
        status: ActivationStatus.networkError,
        isSuccess: false,
        message: isAmharic
            ? 'የኢንተርኔት ግንኙነት ችግር አጋጥሟል። እባክዎ ግንኙነትዎን ፈትሸው እንደገና ይሞክሩ።'
            : 'Network error. Please check your internet connection and try again.',
      );
    }
  }

  /// Internal helper to store unlock state locally
  static Future<void> _applyActivationLocally({
    required String name,
    required String phone,
    required String packageId,
    required int grade,
    required List<String> packages,
    required String sessionToken,
    String? code,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    // Store user identity
    await prefs.setString('user_fullName', name);
    await prefs.setString('user_name', name);
    await prefs.setString('user_phoneNumber', phone);
    await prefs.setString('phone_number', phone);
    await prefs.setInt('user_grade', grade);
    await prefs.setBool('is_registered', true);
    await prefs.setBool('is_authenticated', true);
    await prefs.setString('smart_learn_session_token', sessionToken);

    // Dynamic Package Array Append & Non-regressive Expiration
    await SubscriptionService.applyActiveSubscription(
      packages: packages,
      duration: const Duration(days: 365),
      activationCode: code,
      mergeExisting: true,
    );
  }

  /// Helper to get user-friendly package title
  static String _getHumanReadablePackageName(
    int grade,
    String? subject,
    String packageId,
    bool isAmharic,
  ) {
    if (packageId.contains('all_inclusive') || packageId.contains('all_grades')) {
      return isAmharic
          ? 'የሁሉም ክፍሎች (Grades 9-12) የተሟላ የቪአይፒ ፓኬጅ'
          : 'All Grades (9-12) Complete VIP Access Pass';
    } else if (packageId.contains('stream')) {
      return isAmharic
          ? 'ክፍል $grade የስትሪም የተሟላ ፓኬጅ'
          : 'Grade $grade Complete Stream Package';
    } else if (packageId.startsWith('pkg_g')) {
      final parts = packageId.split('_');
      if (parts.length >= 3 && parts[1].startsWith('g')) {
        final g = parts[1].substring(1);
        final rawSub = parts.sublist(2).join(' ');
        final capitalizedSub = rawSub.substring(0, 1).toUpperCase() + rawSub.substring(1);
        return isAmharic
            ? 'ክፍል $g $capitalizedSub የተሟላ የትምህርት ጥቅል'
            : 'Grade $g $capitalizedSub Full Course Package';
      }
      return isAmharic
          ? 'ክፍል $grade የተሟላ የትምህርት ፓኬጅ'
          : 'Grade $grade Complete Curriculum Package';
    } else if (subject != null && subject.trim().isNotEmpty) {
      return isAmharic
          ? 'ክፍል $grade $subject የተሟላ ትምህርት'
          : 'Grade $grade $subject Full Course';
    } else {
      return isAmharic
          ? 'ክፍል $grade የተሟላ የትምህርት ፓኬጅ'
          : 'Grade $grade Complete Curriculum Package';
    }
  }
}
