import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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

/// Authentication Service built on standard Session Token / UUID architecture
/// and secure Password Hashing, interacting cleanly with the `students` table.
class CredentialAuthService {
  static const String _keyIsAuth = 'is_authenticated';
  static const String _keyFullName = 'user_fullName';
  static const String _keyPhone = 'user_phoneNumber';
  static const String _keyPasswordHash = 'smart_learn_password_hash';
  static const String _keyPasswordSalt = 'smart_learn_password_salt';
  static const String _keySessionToken = 'smart_learn_session_token';

  static const String _keyFailedAttempts = 'auth_failed_login_attempts';
  static const String _keyLockoutExpiry = 'auth_lockout_expiry_ms';

  /// Generates a random cryptographic salt for password hashing
  static String generateSalt() {
    final rand = Random.secure();
    final bytes = List<int>.generate(16, (_) => rand.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Hashes a password with SHA-256 + salt + system pepper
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
      return 'ተደጋጋሚ ያልተሳኩ ሙከራዎች ተደርገዋል! ለደህንነት ሲባል ለ$secondsLeft ሰከንዶች ታግዷል። እባክዎ ጥቂት ቆይተው ይሞክሩ። / Too many attempts. Try again in $secondsLeft seconds.';
    }
    return null;
  }

  static Future<void> recordFailedAttempt() async {
    final prefs = await SharedPreferences.getInstance();
    int count = (prefs.getInt(_keyFailedAttempts) ?? 0) + 1;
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

  /// Authenticates a student using Phone Number + Password against the `students` table,
  /// strictly enforcing Single Active Device per Phone Number.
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
        message: 'እባክዎ ስልክ ቁጥርዎን ያስገቡ። / Please enter your phone number.',
      );
    }

    if (cleanPassword.isEmpty) {
      return const CredentialAuthResult(
        status: CredentialAuthStatus.invalidCredentials,
        message: 'እባክዎ የይለፍ ቃልዎን ያስገቡ። / Please enter your password.',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final altPhone = cleanPhone.startsWith('0')
        ? '+251${cleanPhone.substring(1)}'
        : cleanPhone;

    // Generate a fresh unique Session Token (UUID v4) for this device login
    String sessionToken = await SessionService.rotateSessionToken();
    final String nowIso = DateTime.now().toUtc().toIso8601String();

    try {
      final supabase = Supabase.instance.client;
      Map<String, dynamic>? studentRecord;

      // Query `students` table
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

      // If not found in database, check cached local credentials
      if (studentRecord == null) {
        final cachedPhone = prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '';
        final cachedHash = prefs.getString(_keyPasswordHash);
        final cachedSalt = prefs.getString(_keyPasswordSalt);

        if (cachedPhone.isNotEmpty && (cachedPhone == cleanPhone || cachedPhone == altPhone)) {
          if (cachedHash != null && cachedSalt != null) {
            final testHash = hashPassword(cleanPassword, cachedSalt);
            if (testHash != cachedHash) {
              await recordFailedAttempt();
              return const CredentialAuthResult(
                status: CredentialAuthStatus.invalidCredentials,
                message: 'የተሳሳተ የይለፍ ቃል አስገብተዋል። / Incorrect password.',
              );
            }
          }

          await resetFailedAttempts();
          final savedName = prefs.getString(_keyFullName) ?? fullName ?? 'Student';
          await prefs.setString(_keySessionToken, sessionToken);
          await prefs.setBool(_keyIsAuth, true);

          return CredentialAuthResult(
            status: CredentialAuthStatus.success,
            message: 'እንኳን በደህና ተመለሱ (ከመስመር ውጭ)! / Welcome back offline!',
            studentName: savedName,
            phoneNumber: cleanPhone,
            sessionToken: sessionToken,
          );
        }

        return const CredentialAuthResult(
          status: CredentialAuthStatus.invalidCredentials,
          message: 'ይህ ስልክ ቁጥር በመረጃ ቋት ውስጥ አልተገኘም። እባክዎ መጀመሪያ ይመዝገቡ። / Account not found. Please register first.',
        );
      }

      // Check Active Status
      final bool isActive = studentRecord['is_active'] as bool? ?? true;
      if (!isActive) {
        return const CredentialAuthResult(
          status: CredentialAuthStatus.inactiveAccount,
          message: 'ይህ መለያ በአስተዳዳሪው ታግዷል። እባክዎ አድሚኑን ያነጋግሩ። / This account is currently suspended.',
        );
      }

      // Verify Password Hash
      final String? dbHash = studentRecord['password_hash'] as String?;
      final String? dbSalt = studentRecord['password_salt'] as String?;

      if (dbHash != null && dbHash.isNotEmpty && dbSalt != null && dbSalt.isNotEmpty) {
        final computedHash = hashPassword(cleanPassword, dbSalt);
        if (computedHash != dbHash) {
          await recordFailedAttempt();
          return const CredentialAuthResult(
            status: CredentialAuthStatus.invalidCredentials,
            message: 'የተሳሳተ የይለፍ ቃል አስገብተዋል። እባክዎ ደግመው ይሞክሩ። / Incorrect password. Please try again.',
          );
        }
      } else {
        // First login after migration / legacy registration: upgrade password
        final newSalt = generateSalt();
        final newHash = hashPassword(cleanPassword, newSalt);
        try {
          await supabase.from('students').update({
            'password_hash': newHash,
            'password_salt': newSalt,
          }).or('phone_number.eq.$cleanPhone,phone_number.eq.$altPhone');
        } catch (_) {}
      }

      // SINGLE ACTIVE DEVICE PER ACCOUNT & SESSION THEFT PROTECTION:
      // "account page ላይ password እስካወቀ ድረስ ሌላ ስልክ ላይ login ይበል
      //  አንድ phone number ለአንድ account session file እንዳይሰረቅ ይቀላከል በድንብ"
      // ተጠቃሚው ትክክለኛውን የይለፍ ቃል ካወቀ በሌላ ስልክ ላይ Login ማድረግ ይችላል።
      // ነገር ግን አዲሱ ስልክ ሲገባ አዲስ session_token ይመዘገባል፤ ይህም የቀድሞውን ስልክ ወዲያውኑ ውድቅ (Revoke) ያደርገዋል።
      // በዚህም አንድ መለያ በአንድ ጊዜ በአንድ ስልክ ብቻ እንዲሰራና የ session ስርቆት እንዲጠበቅ ይደረጋል።
      final String freshSessionToken = await SessionService.rotateSessionToken();
      sessionToken = freshSessionToken;

      await resetFailedAttempts();
      final dbName = (studentRecord['full_name'] as String?)?.trim();
      final effectiveName = (dbName != null && dbName.isNotEmpty) ? dbName : (fullName?.trim().isNotEmpty == true ? fullName!.trim() : 'Student');
      final int dbGrade = (studentRecord['grade'] as num?)?.toInt() ?? grade ?? 9;

      // Update Session Token (UUID) and login timestamp in Supabase
      try {
        await supabase.from('students').update({
          'session_token': sessionToken,
          'last_login_at': nowIso,
          'last_active_at': nowIso,
          'updated_at': nowIso,
        }).or('phone_number.eq.$cleanPhone,phone_number.eq.$altPhone');
      } catch (updErr) {
        debugPrint('[Auth] session_token update note: $updErr');
        await SessionService.syncSessionTokenToSupabase(
          phoneNumber: cleanPhone,
          sessionToken: sessionToken,
          fullName: effectiveName,
        );
      }

      // Apply unlocked packages & subscription expiration directly from Supabase
      List<String> pkgs = [];
      try {
        await SubscriptionService.applyStudentSubscriptionRecord(studentRecord);
        pkgs = (await SubscriptionService.getUnlockedPackages()).toList();
      } catch (pkgErr) {
        debugPrint('[Auth] applyStudentSubscriptionRecord notice: $pkgErr');
      }

      // Start periodic single-device session monitoring
      SessionGuard.startPeriodicMonitoring();

      // Cache password salt & hash locally
      final saltToCache = dbSalt ?? generateSalt();
      final hashToCache = dbHash ?? hashPassword(cleanPassword, saltToCache);
      await prefs.setString(_keyPasswordSalt, saltToCache);
      await prefs.setString(_keyPasswordHash, hashToCache);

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

      // Package update status notification check
      bool hasPackageUpdate = false;
      String packageMsg = 'ምንም አዲስ የፓኬጅ ማሻሻያ የለም - ሁሉም መረጃዎች ዘመናዊ ናቸው።';
      try {
        final String? lastPkgUpdate = studentRecord['last_package_update'] as String?;
        if (lastPkgUpdate != null && lastPkgUpdate.isNotEmpty) {
          hasPackageUpdate = true;
          packageMsg = 'አዲስ የትምህርት ፓኬጅ ማሻሻያ ተገኝቷል!';
        }
      } catch (_) {}

      return CredentialAuthResult(
        status: CredentialAuthStatus.success,
        message: 'በተሳካ ሁኔታ ገብተዋል! / Login successful!',
        studentName: effectiveName,
        phoneNumber: cleanPhone,
        sessionToken: sessionToken,
        unlockedPackages: pkgs,
        hasPackageUpdate: hasPackageUpdate,
        packageUpdateMessage: packageMsg,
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
          studentName: prefs.getString(_keyFullName) ?? (fullName ?? 'Student'),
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

  /// Backward-compatible phone + name login
  static Future<CredentialAuthResult> loginWithPhoneAndName({
    required String fullName,
    required String phoneNumber,
    int? grade,
    String? subject,
  }) async {
    // If no password provided in legacy flow, use default pin or delegates
    return loginWithPhoneAndPassword(
      phoneNumber: phoneNumber,
      password: '',
      fullName: fullName,
      grade: grade,
    );
  }

  /// Registers a student directly into the `students` table with Password Hashing & Session Token (UUID v4).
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

    if (cleanPhone.isEmpty || cleanName.isEmpty) {
      return const CredentialAuthResult(
        status: CredentialAuthStatus.invalidCredentials,
        message: 'እባክዎ ሙሉ ስም እና ስልክ ቁጥር ያስገቡ። / Please enter your full name and phone number.',
      );
    }

    if (cleanPassword.length < 4) {
      return const CredentialAuthResult(
        status: CredentialAuthStatus.invalidCredentials,
        message: 'የይለፍ ቃል ቢያንስ 4 ፊደላት ወይም ቁጥሮች መሆን አለበት። / Password must be at least 4 characters.',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final String sessionToken = await SessionService.rotateSessionToken();
    final String nowIso = DateTime.now().toUtc().toIso8601String();

    final salt = generateSalt();
    final passwordHash = hashPassword(cleanPassword, salt);

    final altPhone = cleanPhone.startsWith('0')
        ? '+251${cleanPhone.substring(1)}'
        : cleanPhone;

    List<String> unlockedPackages = [];

    try {
      final supabase = Supabase.instance.client;

      // 1. Strict Check: One phone number can only be used ONCE!
      // "የ አንድ ስልክ ቁጥር ለአንዴ ብቻ ያገልግል register ላይ ም"
      try {
        final existing = await supabase
            .from('students')
            .select('id, full_name, session_token')
            .or('phone_number.eq.$cleanPhone,phone_number.eq.$altPhone')
            .maybeSingle();

        if (existing != null) {
          return const CredentialAuthResult(
            status: CredentialAuthStatus.alreadyRegistered,
            message: 'ይህ ስልክ ቁጥር አስቀድሞ ተመዝግቧል! አንድ ስልክ ቁጥር ለአንድ ተማሪ ብቻ ያገለግላል። እባክዎ በቀጥታ "ግባ" (Login) የሚለውን ይጠቀሙ ወይም አድሚኑን ያነጋግሩ።',
          );
        }
      } catch (e) {
        debugPrint('[Auth] check existing student error: $e');
      }

      // Upsert into `students` table with session_token
      final Map<String, dynamic> payload = {
        'full_name': cleanName,
        'phone_number': cleanPhone,
        'grade': grade,
        'stream': stream ?? (grade >= 11 ? 'Natural' : null),
        'password_hash': passwordHash,
        'password_salt': salt,
        'session_token': sessionToken,
        'last_login_at': nowIso,
        'last_active_at': nowIso,
        'is_active': true,
        'unlocked_packages': unlockedPackages,
        'updated_at': nowIso,
      };

      try {
        await supabase.from('students').upsert(payload, onConflict: 'phone_number');
      } catch (err) {
        debugPrint('[Auth] upsert note: $err');
        // Fallback without password columns if table wasn't migrated
        try {
          await supabase.from('students').upsert({
            'full_name': cleanName,
            'phone_number': cleanPhone,
            'grade': grade,
            'session_token': sessionToken,
            'is_active': true,
            'unlocked_packages': unlockedPackages,
            'updated_at': nowIso,
          }, onConflict: 'phone_number');
        } catch (_) {}
      }

      // Cache password locally
      await prefs.setString(_keyPasswordSalt, salt);
      await prefs.setString(_keyPasswordHash, passwordHash);

      // Save local authenticated session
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
      await prefs.setString(_keyPasswordSalt, salt);
      await prefs.setString(_keyPasswordHash, passwordHash);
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

  /// Verifies active session token against database. If another device logged in,
  /// triggers SessionGuard lockout modal, clears local authentication and returns false.
  static Future<bool> verifyAndEnforceSingleDeviceSession() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '';
    if (phone.isEmpty) return true;

    final result = await SessionService.validateActiveSession(phone);
    if (result.status == SessionValidationStatus.supersededByNewLogin) {
      // Concurrent login detected! Enforce kill switch immediately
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

  /// Logs out the user, cancels session monitoring, and clears active session token & subscription session.
  static Future<void> logout() async {
    SessionGuard.stopMonitoring();
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '';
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
    await prefs.remove('payment_receipts_history_v2');
    await prefs.remove('smart_learn_verified_session_token');
    await SessionService.clearSessionToken();
    if (phone.isNotEmpty) {
      await SessionService.clearRemoteSession(phone);
    }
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

