import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'device_service.dart';
import 'session_guard.dart';
import 'session_service.dart';
import 'subscription_service.dart';

enum CredentialAuthStatus {
  success,
  invalidCredentials,
  inactiveAccount,
  networkError,
  sessionSuperseded,
  alreadyActiveOnOtherDevice,
  alreadyRegistered,
  rateLimited,
}

class CredentialAuthResult {
  final CredentialAuthStatus status;
  final String? message;
  final String? packageId;
  final String? studentName;
  final String? phoneNumber;
  final String? sessionToken;
  final List<String> unlockedPackages;
  final bool isDeviceExpired;
  final bool hasPackageUpdate;
  final String? packageUpdateMessage;

  const CredentialAuthResult({
    required this.status,
    this.message,
    this.packageId,
    this.studentName,
    this.phoneNumber,
    this.sessionToken,
    this.unlockedPackages = const [],
    this.isDeviceExpired = false,
    this.hasPackageUpdate = false,
    this.packageUpdateMessage,
  });

  bool get isSuccess => status == CredentialAuthStatus.success;
}

/// Authentication Service with server-side Supabase RPC validation,
/// unique phone number enforcement, and strict single-device session locking.
class CredentialAuthService {
  static const String _keyIsAuth = 'is_authenticated';
  static const String _keyFullName = 'user_fullName';
  static const String _keyPhone = 'user_phoneNumber';
  static const String _keyPasswordHash = 'smart_learn_password_hash';
  static const String _keyPasswordSalt = 'smart_learn_password_salt';
  static const String _keySessionToken = 'smart_learn_session_token';

  static const String _keyFailedAttempts = 'auth_failed_login_attempts';
  static const String _keyLockoutExpiry = 'auth_lockout_expiry_ms';

  static const String deviceBlockedMessage =
      'Account active on another device. Please log out from your previous device first';

  /// Generates a random cryptographic salt for local offline cache hashing
  static String generateSalt() {
    final rand = Random.secure();
    final bytes = List<int>.generate(16, (_) => rand.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Hashes a password with SHA-256 + salt + system pepper (matches PostgreSQL hash_student_password)
  static String hashPassword(String password, String salt) {
    const pepper = 'smart_learn_ethiopia_sec_2026';
    final bytes = utf8.encode('$password::$salt::$pepper');
    return sha256.convert(bytes).toString();
  }

  /// Rate Limiting & Brute Force Prevention
  static Future<String?> checkRateLimit() async {
    final prefs = await SharedPreferences.getInstance();
    final expiry = prefs.getInt(_keyLockoutExpiry) ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now < expiry) {
      final secondsLeft = ((expiry - now) / 1000).ceil();
      return 'Too many failed attempts. Try again in $secondsLeft seconds.';
    }
    return null;
  }

  static Future<void> recordFailedAttempt() async {
    final prefs = await SharedPreferences.getInstance();
    final int count = (prefs.getInt(_keyFailedAttempts) ?? 0) + 1;
    if (count >= 5) {
      final lockoutExpiry = DateTime.now().millisecondsSinceEpoch + (120 * 1000);
      await prefs.setInt(_keyLockoutExpiry, lockoutExpiry);
      await prefs.setInt(_keyFailedAttempts, 0);
    } else {
      await prefs.setInt(_keyFailedAttempts, count);
    }
  }

  static Future<void> resetFailedAttempts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyFailedAttempts);
    await prefs.remove(_keyLockoutExpiry);
  }

  /// Checks server-side whether a phone number is already registered (for registration UI guard).
  static Future<bool> isPhoneAlreadyRegistered(String phoneNumber) async {
    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phoneNumber);
    if (cleanPhone.isEmpty) return false;
    try {
      final res = await Supabase.instance.client.rpc(
        'check_phone_registered',
        params: {'p_phone_number': cleanPhone},
      ).timeout(const Duration(seconds: 7));

      if (res is Map && res['registered'] == true) {
        return true;
      }
    } catch (e) {
      debugPrint('[Auth] isPhoneAlreadyRegistered check notice: $e');
    }
    return false;
  }

  /// Authenticates a student via server-side `login_student_strict` RPC.
  /// Enforces strict single-device session locking: if Device A is active,
  /// Device B is blocked until Device A explicitly logs out.
  static Future<CredentialAuthResult> loginWithPhoneAndPassword({
    required String phoneNumber,
    required String password,
    String? fullName,
    int? grade,
  }) async {
    final rateLimitMsg = await checkRateLimit();
    if (rateLimitMsg != null) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.rateLimited,
        message: rateLimitMsg,
      );
    }

    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phoneNumber);
    final cleanPassword = password.trim();

    if (cleanPhone.isEmpty) {
      return const CredentialAuthResult(
        status: CredentialAuthStatus.invalidCredentials,
        message: 'Please enter your phone number.',
      );
    }

    if (cleanPassword.isEmpty) {
      return const CredentialAuthResult(
        status: CredentialAuthStatus.invalidCredentials,
        message: 'Please enter your password.',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final String deviceId = await DeviceService.getPersistentDeviceId();
    final String candidateSessionToken = SessionService.generateUuidV4();

    try {
      final supabase = Supabase.instance.client;
      final rpcRes = await supabase.rpc(
        'login_student_strict',
        params: {
          'p_phone_number': cleanPhone,
          'p_password': cleanPassword,
          'p_new_session_token': candidateSessionToken,
          'p_device_id': deviceId,
        },
      ).timeout(const Duration(seconds: 10));

      if (rpcRes is! Map) {
        return const CredentialAuthResult(
          status: CredentialAuthStatus.networkError,
          message: 'Unexpected server response. Please try again.',
        );
      }

      final map = Map<String, dynamic>.from(rpcRes);
      final bool success = map['success'] == true;

      if (!success) {
        final String errorCode = map['error_code']?.toString() ?? '';
        final String serverMsg = map['message']?.toString() ?? '';

        switch (errorCode) {
          case 'ACCOUNT_ACTIVE_ON_OTHER_DEVICE':
            return const CredentialAuthResult(
              status: CredentialAuthStatus.alreadyActiveOnOtherDevice,
              isDeviceExpired: true,
              message: deviceBlockedMessage,
            );
          case 'ACCOUNT_NOT_FOUND':
            return const CredentialAuthResult(
              status: CredentialAuthStatus.invalidCredentials,
              message: 'Account not found. Please register first.',
            );
          case 'INACTIVE_ACCOUNT':
            return const CredentialAuthResult(
              status: CredentialAuthStatus.inactiveAccount,
              message: 'This account is currently suspended. Please contact support.',
            );
          case 'INVALID_PASSWORD':
          case 'INVALID_CREDENTIALS':
            await recordFailedAttempt();
            return const CredentialAuthResult(
              status: CredentialAuthStatus.invalidCredentials,
              message: 'Incorrect phone number or password. Please try again.',
            );
          default:
            return CredentialAuthResult(
              status: CredentialAuthStatus.invalidCredentials,
              message: serverMsg.isNotEmpty ? serverMsg : 'Login failed. Please try again.',
            );
        }
      }

      // Server verified credentials & issued exclusive session lock for this device
      await resetFailedAttempts();
      await SessionService.setSessionToken(candidateSessionToken);

      final dbName = (map['full_name'] as String?)?.trim();
      final effectiveName = (dbName != null && dbName.isNotEmpty)
          ? dbName
          : (fullName?.trim().isNotEmpty == true ? fullName!.trim() : 'Student');
      final int dbGrade = (map['grade'] as num?)?.toInt() ?? grade ?? 12;
      final String? dbStream = map['stream']?.toString();
      final String resolvedPhone = map['phone_number']?.toString() ?? cleanPhone;

      List<String> pkgs = [];
      try {
        await SubscriptionService.applyStudentSubscriptionRecord(map);
        pkgs = (await SubscriptionService.getUnlockedPackages()).toList();
      } catch (pkgErr) {
        debugPrint('[Auth] applyStudentSubscriptionRecord notice: $pkgErr');
      }

      // Cache salted hash locally for verified offline continuity on THIS device only
      final localSalt = generateSalt();
      final localHash = hashPassword(cleanPassword, localSalt);
      await prefs.setString(_keyPasswordSalt, localSalt);
      await prefs.setString(_keyPasswordHash, localHash);

      await prefs.setBool(_keyIsAuth, true);
      await prefs.setBool('has_registered', true);
      await prefs.setString(_keyFullName, effectiveName);
      await prefs.setString('user_name', effectiveName);
      await prefs.setString(_keyPhone, resolvedPhone);
      await prefs.setString('phone_number', resolvedPhone);
      await prefs.setInt('selected_grade', dbGrade);
      await prefs.setInt('user_grade', dbGrade);
      if (dbStream != null && dbStream.isNotEmpty) {
        await prefs.setString('user_stream', dbStream);
      }
      await prefs.setString(_keySessionToken, candidateSessionToken);

      SessionGuard.startPeriodicMonitoring();

      bool hasPackageUpdate = false;
      String packageMsg = 'All learning packages are up to date.';
      final String? lastPkgUpdate = map['last_package_update']?.toString();
      if (lastPkgUpdate != null && lastPkgUpdate.isNotEmpty) {
        hasPackageUpdate = true;
        packageMsg = 'Your unlocked learning packages have been synced.';
      }

      return CredentialAuthResult(
        status: CredentialAuthStatus.success,
        message: 'Login successful!',
        studentName: effectiveName,
        phoneNumber: resolvedPhone,
        sessionToken: candidateSessionToken,
        unlockedPackages: pkgs,
        hasPackageUpdate: hasPackageUpdate,
        packageUpdateMessage: packageMsg,
      );
    } catch (e) {
      debugPrint('[Auth] login error: $e');

      // Only allow offline re-entry if THIS exact device already holds verified cached auth for this phone
      final cachedPhone = prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '';
      final cachedHash = prefs.getString(_keyPasswordHash);
      final cachedSalt = prefs.getString(_keyPasswordSalt);
      final normalizedCached = SubscriptionService.sanitizeEthiopianPhone(cachedPhone);

      if (normalizedCached.isNotEmpty &&
          normalizedCached == cleanPhone &&
          cachedHash != null &&
          cachedSalt != null &&
          hashPassword(cleanPassword, cachedSalt) == cachedHash) {
        await resetFailedAttempts();
        await SessionService.setSessionToken(candidateSessionToken);
        await prefs.setBool(_keyIsAuth, true);
        return CredentialAuthResult(
          status: CredentialAuthStatus.success,
          message: 'Logged in offline with verified device cache.',
          studentName: prefs.getString(_keyFullName) ?? (fullName ?? 'Student'),
          phoneNumber: cleanPhone,
          sessionToken: candidateSessionToken,
        );
      }

      return const CredentialAuthResult(
        status: CredentialAuthStatus.networkError,
        message: 'Network error. Please check your internet connection and try again.',
      );
    }
  }

  /// Backward-compatible alias
  static Future<CredentialAuthResult> loginWithPhoneAndName({
    required String fullName,
    required String phoneNumber,
    int? grade,
    String? subject,
  }) async {
    return loginWithPhoneAndPassword(
      phoneNumber: phoneNumber,
      password: '',
      fullName: fullName,
      grade: grade,
    );
  }

  /// Registers a student strictly once per unique phone number via server-side `register_student_strict` RPC.
  /// Registered phone numbers can NEVER create a second account.
  static Future<CredentialAuthResult> registerStudent({
    required String fullName,
    required String phoneNumber,
    required String password,
    required int grade,
    String? stream,
  }) async {
    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phoneNumber);
    final cleanName = fullName.trim();
    final cleanPassword = password.trim();

    if (cleanPhone.isEmpty || cleanPhone.length < 9 || cleanName.isEmpty) {
      return const CredentialAuthResult(
        status: CredentialAuthStatus.invalidCredentials,
        message: 'Please enter your full name and a valid Ethiopian phone number.',
      );
    }

    if (cleanPassword.length < 4) {
      return const CredentialAuthResult(
        status: CredentialAuthStatus.invalidCredentials,
        message: 'Password must be at least 4 characters.',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final String deviceId = await DeviceService.getPersistentDeviceId();
    final String sessionToken = SessionService.generateUuidV4();

    try {
      final supabase = Supabase.instance.client;
      final rpcRes = await supabase.rpc(
        'register_student_strict',
        params: {
          'p_phone_number': cleanPhone,
          'p_full_name': cleanName,
          'p_grade': grade,
          'p_stream': stream ?? (grade >= 11 ? 'Natural' : 'General'),
          'p_password': cleanPassword,
          'p_session_token': sessionToken,
          'p_device_id': deviceId,
        },
      ).timeout(const Duration(seconds: 10));

      if (rpcRes is! Map) {
        return const CredentialAuthResult(
          status: CredentialAuthStatus.networkError,
          message: 'Unable to verify registration with server. Please try again.',
        );
      }

      final map = Map<String, dynamic>.from(rpcRes);
      if (map['success'] != true) {
        final String errorCode = map['error_code']?.toString() ?? '';
        if (errorCode == 'ALREADY_REGISTERED') {
          return const CredentialAuthResult(
            status: CredentialAuthStatus.alreadyRegistered,
            message:
                'This phone number is already registered. Please log in instead — a registered number cannot create a second account.',
          );
        }
        return CredentialAuthResult(
          status: CredentialAuthStatus.invalidCredentials,
          message: map['message']?.toString() ?? 'Registration failed. Please check your details.',
        );
      }

      await SessionService.setSessionToken(sessionToken);

      final localSalt = generateSalt();
      final localHash = hashPassword(cleanPassword, localSalt);
      await prefs.setString(_keyPasswordSalt, localSalt);
      await prefs.setString(_keyPasswordHash, localHash);

      await prefs.setBool(_keyIsAuth, true);
      await prefs.setBool('has_registered', true);
      await prefs.setString(_keyFullName, cleanName);
      await prefs.setString('user_name', cleanName);
      await prefs.setString(_keyPhone, cleanPhone);
      await prefs.setString('phone_number', cleanPhone);
      await prefs.setInt('selected_grade', grade);
      await prefs.setInt('user_grade', grade);
      if (stream != null) {
        await prefs.setString('user_stream', stream);
      }
      await prefs.setString(_keySessionToken, sessionToken);

      await SubscriptionService.setUnlockedPackages(const []);
      SessionGuard.startPeriodicMonitoring();

      return CredentialAuthResult(
        status: CredentialAuthStatus.success,
        message: 'Registration successful!',
        studentName: cleanName,
        phoneNumber: cleanPhone,
        sessionToken: sessionToken,
        unlockedPackages: const [],
      );
    } catch (e) {
      debugPrint('[Auth] registerStudent error: $e');
      return const CredentialAuthResult(
        status: CredentialAuthStatus.networkError,
        message:
            'Internet connection is required to verify phone uniqueness and create your account.',
      );
    }
  }

  /// Verifies active session token against database.
  static Future<bool> verifyAndEnforceSingleDeviceSession() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '';
    if (phone.isEmpty) return true;

    final result = await SessionService.validateActiveSession(phone);
    if (result.status == SessionValidationStatus.supersededByNewLogin ||
        result.status == SessionValidationStatus.accountSuspended) {
      await SessionGuard.triggerSessionRevokedLockout();
      return false;
    }
    return true;
  }

  /// Checks if the user is currently authenticated with a valid session token.
  static Future<bool> isAuthenticated() async {
    final prefs = await SharedPreferences.getInstance();
    final isAuth = prefs.getBool(_keyIsAuth) ?? false;
    final token = prefs.getString(_keySessionToken);
    return isAuth && token != null && token.isNotEmpty;
  }

  /// Explicitly logs out Device A, releasing the remote `active_session_token` & `device_id` lock
  /// on Supabase so the user can log in on another device.
  static Future<void> logout() async {
    SessionGuard.stopMonitoring();
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '';
    final token = prefs.getString(_keySessionToken) ?? '';
    final deviceId = await DeviceService.getPersistentDeviceId();

    if (phone.isNotEmpty) {
      await SessionService.clearRemoteSession(
        phone,
        sessionToken: token,
        deviceId: deviceId,
      );
    }

    await prefs.setBool(_keyIsAuth, false);
    await prefs.remove(_keyFullName);
    await prefs.remove('user_name');
    await prefs.remove('student_full_name');
    await prefs.remove('student_name');
    await prefs.remove(_keyPhone);
    await prefs.remove('phone_number');
    await prefs.remove('student_phone');
    await prefs.remove('registered_phone');
    await prefs.remove('user_id');
    await prefs.remove('has_registered');
    await prefs.remove(_keyPasswordHash);
    await prefs.remove(_keyPasswordSalt);
    await prefs.remove('payment_receipts_history_v2');
    await prefs.remove('smart_learn_verified_session_token');
    await SessionService.clearSessionToken();
    await SubscriptionService.revokeSession();
  }

  /// Returns cached credentials for rapid UI access (only when authenticated).
  static Future<Map<String, String>> getCachedCredentials() async {
    final bool authed = await isAuthenticated();
    if (!authed) {
      return {
        'fullName': '',
        'phoneNumber': '',
        'sessionToken': '',
      };
    }
    final prefs = await SharedPreferences.getInstance();
    final token = await SessionService.getSessionToken();
    return {
      'fullName': prefs.getString(_keyFullName) ?? prefs.getString('user_name') ?? '',
      'phoneNumber': prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '',
      'sessionToken': token,
    };
  }
}
