import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'session_service.dart';
import 'subscription_service.dart';

enum CredentialAuthStatus {
  success,
  invalidCredentials,
  inactiveAccount,
  networkError,
}

class CredentialAuthResult {
  final CredentialAuthStatus status;
  final String? message;
  final String? packageId;
  final String? studentName;
  final String? phoneNumber;
  final String? sessionToken;
  final List<String> unlockedPackages;

  const CredentialAuthResult({
    required this.status,
    this.message,
    this.packageId,
    this.studentName,
    this.phoneNumber,
    this.sessionToken,
    this.unlockedPackages = const [],
  });

  bool get isSuccess => status == CredentialAuthStatus.success;
}

/// Authentication Service built on standard Session Token / UUID architecture
/// interacting cleanly with the `students` table.
class CredentialAuthService {
  static const String _keyIsAuth = 'is_authenticated';
  static const String _keyFullName = 'user_fullName';
  static const String _keyPhone = 'user_phoneNumber';
  static const String _keySessionToken = 'smart_learn_session_token';

  /// Authenticates a student using Phone Number against the `students` table,
  /// issuing a fresh active Session Token / UUID.
  static Future<CredentialAuthResult> loginWithPhoneAndName({
    required String fullName,
    required String phoneNumber,
    int? grade,
    String? subject,
  }) async {
    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phoneNumber);
    final cleanName = fullName.trim();

    if (cleanPhone.isEmpty) {
      return const CredentialAuthResult(
        status: CredentialAuthStatus.invalidCredentials,
        message: 'እባክዎ ስልክ ቁጥርዎን ያስገቡ። / Please enter your phone number.',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final altPhone = cleanPhone.startsWith('0')
        ? '+251${cleanPhone.substring(1)}'
        : cleanPhone;

    // Generate/Rotate active UUID session token
    final String sessionToken = await SessionService.rotateSessionToken();

    try {
      final supabase = Supabase.instance.client;
      Map<String, dynamic>? studentRecord;

      // Query `students` table with both Ethiopian phone formats
      try {
        final res = await supabase
            .from('students')
            .select()
            .or('phone_number.eq.$cleanPhone,phone_number.eq.$altPhone')
            .maybeSingle();
        if (res != null) {
          studentRecord = res;
        }
      } catch (e) {
        debugPrint('[Auth] students query notice: $e');
      }

      // If not found in database, check cached SharedPreferences
      if (studentRecord == null) {
        final cachedPhone = prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '';
        final cachedAuth = prefs.getBool(_keyIsAuth) ?? false;

        if (cachedAuth && cachedPhone.isNotEmpty && (cachedPhone == cleanPhone || cachedPhone == altPhone)) {
          final savedName = prefs.getString(_keyFullName) ?? cleanName;
          await prefs.setString(_keySessionToken, sessionToken);
          return CredentialAuthResult(
            status: CredentialAuthStatus.success,
            message: 'እንኳን በደህና ተመለሱ! / Welcome back!',
            studentName: savedName,
            phoneNumber: cleanPhone,
            sessionToken: sessionToken,
          );
        }

        return const CredentialAuthResult(
          status: CredentialAuthStatus.invalidCredentials,
          message: 'ይህ ስልክ ቁጥር በመረጃ ቋት ውስጥ አልተገኘም። እባክዎ መጀመሪያ ይመዝገቡ። / No account found for this phone. Please register first.',
        );
      }

      // Check Active Status
      final bool isActive = studentRecord['is_active'] as bool? ?? true;
      if (!isActive) {
        return const CredentialAuthResult(
          status: CredentialAuthStatus.inactiveAccount,
          message: 'ይህ መለያ በአሁኑ ጊዜ አገልግሎቱ ተቋርጧል። / This account is currently suspended.',
        );
      }

      final dbName = (studentRecord['full_name'] as String?)?.trim();
      final effectiveName = (dbName != null && dbName.isNotEmpty) ? dbName : (cleanName.isNotEmpty ? cleanName : 'Student');
      final int dbGrade = (studentRecord['grade'] as num?)?.toInt() ?? grade ?? 9;

      // Sync the new Session Token / UUID to the student's record in Supabase
      await SessionService.syncSessionTokenToSupabase(
        phoneNumber: cleanPhone,
        sessionToken: sessionToken,
        fullName: effectiveName,
      );

      // Extract and unlock genuine packages
      List<String> pkgs = [];
      try {
        final List<dynamic>? unlockedList = studentRecord['unlocked_packages'] as List<dynamic>?;
        if (unlockedList != null) {
          pkgs = unlockedList.map((e) => e.toString()).toList();
          await SubscriptionService.setUnlockedPackages(pkgs);
        }
      } catch (_) {}

      // Save local authenticated session
      await prefs.setBool(_keyIsAuth, true);
      await prefs.setBool('has_registered', true);
      await prefs.setString(_keyFullName, effectiveName);
      await prefs.setString('user_name', effectiveName);
      await prefs.setString(_keyPhone, cleanPhone);
      await prefs.setString('phone_number', cleanPhone);
      await prefs.setInt('selected_grade', dbGrade);
      await prefs.setInt('user_grade', dbGrade);
      await prefs.setString(_keySessionToken, sessionToken);

      return CredentialAuthResult(
        status: CredentialAuthStatus.success,
        message: 'በተሳካ ሁኔታ ገብተዋል! / Login successful!',
        studentName: effectiveName,
        phoneNumber: cleanPhone,
        sessionToken: sessionToken,
        unlockedPackages: pkgs,
      );
    } catch (e) {
      debugPrint('[Auth] login error: $e');
      final cachedPhone = prefs.getString(_keyPhone) ?? '';
      if (cachedPhone.isNotEmpty && (cachedPhone == cleanPhone || cachedPhone == altPhone)) {
        await prefs.setBool(_keyIsAuth, true);
        await prefs.setString(_keySessionToken, sessionToken);
        return CredentialAuthResult(
          status: CredentialAuthStatus.success,
          message: 'ከመስመር ውጭ ገብተዋል / Logged in offline',
          studentName: prefs.getString(_keyFullName) ?? cleanName,
          phoneNumber: cleanPhone,
          sessionToken: sessionToken,
        );
      }

      return const CredentialAuthResult(
        status: CredentialAuthStatus.networkError,
        message: 'የኔትወርክ ችግር አጋጥሟል። እባክዎ ኢንተርኔትዎን ፈትሸው እንደገና ይሞክሩ።',
      );
    }
  }

  /// Registers a student directly into the `students` table with a Session Token (UUID v4).
  static Future<CredentialAuthResult> registerStudent({
    required String fullName,
    required String phoneNumber,
    required int grade,
    String? stream,
  }) async {
    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phoneNumber);
    final cleanName = fullName.trim();

    if (cleanPhone.isEmpty || cleanName.isEmpty) {
      return const CredentialAuthResult(
        status: CredentialAuthStatus.invalidCredentials,
        message: 'እባክዎ ሙሉ ስም እና ስልክ ቁጥር ያስገቡ። / Please enter your full name and phone number.',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final String sessionToken = await SessionService.rotateSessionToken();
    final String nowIso = DateTime.now().toUtc().toIso8601String();

    final altPhone = cleanPhone.startsWith('0')
        ? '+251${cleanPhone.substring(1)}'
        : cleanPhone;

    List<String> unlockedPackages = [];

    try {
      final supabase = Supabase.instance.client;

      // Check if student already exists in `students`
      try {
        final existing = await supabase
            .from('students')
            .select('unlocked_packages, full_name, grade')
            .or('phone_number.eq.$cleanPhone,phone_number.eq.$altPhone')
            .maybeSingle();

        if (existing != null) {
          final List<dynamic>? rawExistingPkgs = existing['unlocked_packages'] as List<dynamic>?;
          if (rawExistingPkgs != null) {
            unlockedPackages = rawExistingPkgs.map((e) => e.toString()).toList();
          }
        }
      } catch (e) {
        debugPrint('[Auth] check existing student error: $e');
      }

      // 1. Try upserting with session_token
      bool upsertSuccess = false;
      try {
        final Map<String, dynamic> payload = {
          'full_name': cleanName,
          'phone_number': cleanPhone,
          'grade': grade,
          'session_token': sessionToken,
          'last_login_at': nowIso,
          'last_active_at': nowIso,
          'is_active': true,
          'unlocked_packages': unlockedPackages,
          'updated_at': nowIso,
        };
        if (stream != null && stream.isNotEmpty) {
          payload['stream'] = stream;
        }

        await supabase.from('students').upsert(payload, onConflict: 'phone_number');
        upsertSuccess = true;
      } catch (err) {
        final errStr = err.toString();
        debugPrint('[Auth] session_token upsert note: $errStr');

        // Fallback: If session_token column does not exist yet in schema, save into device_id column
        if (errStr.contains('session_token') || errStr.contains('42703')) {
          try {
            await supabase.from('students').upsert({
              'full_name': cleanName,
              'phone_number': cleanPhone,
              'grade': grade,
              'device_id': sessionToken,
              'is_active': true,
              'unlocked_packages': unlockedPackages,
              'updated_at': nowIso,
            }, onConflict: 'phone_number');
            upsertSuccess = true;
          } catch (fallbackErr) {
            debugPrint('[Auth] fallback upsert error: $fallbackErr');
          }
        }
      }

      if (!upsertSuccess) {
        // Simple insert attempt
        try {
          await supabase.from('students').insert({
            'full_name': cleanName,
            'phone_number': cleanPhone,
            'grade': grade,
            'session_token': sessionToken,
            'is_active': true,
            'unlocked_packages': unlockedPackages,
            'updated_at': nowIso,
          });
        } catch (_) {}
      }

      // Save local authenticated session
      await prefs.setBool(_keyIsAuth, true);
      await prefs.setBool('has_registered', true);
      await prefs.setString(_keyFullName, cleanName);
      await prefs.setString('user_name', cleanName);
      await prefs.setString(_keyPhone, cleanPhone);
      await prefs.setString('phone_number', cleanPhone);
      await prefs.setInt('selected_grade', grade);
      await prefs.setInt('user_grade', grade);
      await prefs.setString(_keySessionToken, sessionToken);

      await SubscriptionService.setUnlockedPackages(unlockedPackages);

      return CredentialAuthResult(
        status: CredentialAuthStatus.success,
        message: 'ምዝገባው በተሳካ ሁኔታ ተጠናቋል! / Registration successful!',
        studentName: cleanName,
        phoneNumber: cleanPhone,
        sessionToken: sessionToken,
        unlockedPackages: unlockedPackages,
      );
    } catch (e) {
      debugPrint('[Auth] registerStudent general exception: $e');
      // Offline fallback registration
      await prefs.setBool(_keyIsAuth, true);
      await prefs.setBool('has_registered', true);
      await prefs.setString(_keyFullName, cleanName);
      await prefs.setString('user_name', cleanName);
      await prefs.setString(_keyPhone, cleanPhone);
      await prefs.setString('phone_number', cleanPhone);
      await prefs.setInt('selected_grade', grade);
      await prefs.setInt('user_grade', grade);
      await prefs.setString(_keySessionToken, sessionToken);

      return CredentialAuthResult(
        status: CredentialAuthStatus.success,
        message: 'በተሳካ ሁኔታ ተመዝግበዋል (ከመስመር ውጭ)!',
        studentName: cleanName,
        phoneNumber: cleanPhone,
        sessionToken: sessionToken,
      );
    }
  }

  /// Checks if the user is currently authenticated with a valid session token.
  static Future<bool> isAuthenticated() async {
    final prefs = await SharedPreferences.getInstance();
    final isAuth = prefs.getBool(_keyIsAuth) ?? false;
    final token = prefs.getString(_keySessionToken);
    return isAuth && token != null && token.isNotEmpty;
  }

  /// Logs out the user and clears the active session token.
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsAuth, false);
    await SessionService.clearSessionToken();
  }

  /// Returns cached credentials for rapid UI access.
  static Future<Map<String, String>> getCachedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final token = await SessionService.getSessionToken();
    return {
      'fullName': prefs.getString(_keyFullName) ?? prefs.getString('user_name') ?? '',
      'phoneNumber': prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '',
      'sessionToken': token,
    };
  }
}
