import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'device_session_service.dart';
import 'offline_manager.dart';
import 'session_guard.dart';
import 'subscription_service.dart';
import 'supabase_failover_service.dart';

enum CredentialAuthStatus {
  success,
  invalidCredentials,
  accountNotFound,
  inactiveAccount,
  validationError,
  networkError,
  serverError,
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
  static const String _keyLocation = 'user_location';
  static const String _keyPasswordHash = 'smart_learn_password_hash';
  static const String _keyPasswordSalt = 'smart_learn_password_salt';
  static const String _keySessionToken = 'smart_learn_session_token';
  static const String _keyDemoReviewer = 'is_demo_reviewer_account';

  static const String _keyFailedAttempts = 'auth_failed_login_attempts';
  static const String _keyLockoutExpiry = 'auth_lockout_expiry_ms';

static const String deviceBlockedMessage =
      'መለያው በሌላ ስልክ ላይ ክፍት ነው። መጀመሪያ ከቀድሞው ስልክዎ ይውጡ (Log Out)። የቀድሞ ስልክዎ ከጠፋ ወይም ከተበላሸ Support Team-ን ያነጋግሩ';

  static String getDeviceBlockedMessage(String languageCode) {
    if (languageCode == 'am') {
      return deviceBlockedMessage;
    }
    return 'Account is active on another device. Please log out from your previous device first. If your previous phone is lost or broken, please contact Support Team.';
  }
  

  static const List<String> demoAllPackages = [
    'pkg_all_grades',
    'pkg_grade_9',
    'pkg_grade_10',
    'pkg_grade_11',
    'pkg_grade_12',
    'pkg_exam_12',
    'pkg_exam_12_natural',
    'pkg_exam_12_social',
  ];

  static const Map<String, Map<String, dynamic>> demoReviewerAccounts = {
    '0900000001': {
      'password': 'Review@2026',
      'name': 'Play Reviewer 1',
      'grade': 9,
      'stream': 'General',
    },
    '0900000002': {
      'password': 'Review@2026',
      'name': 'Play Reviewer 2',
      'grade': 12,
      'stream': 'Natural',
    },
    '0900000003': {
      'password': 'Review@2026',
      'name': 'Play Reviewer 3',
      'grade': 12,
      'stream': 'Social',
    },
  };

  static String _loc(String languageCode, String am, String en) =>
      languageCode == 'am' ? am : en;

  static Future<bool> isDemoReviewerSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyDemoReviewer) == true;
    } catch (_) {
      return false;
    }
  }

  /// Detects genuine transport / DNS / socket / browser connectivity errors
  /// cleanly across mobile & web without conflating them with DB/server errors.
  static bool _isNetworkException(Object error) {
    if (error is TimeoutException) {
      return true;
    }
    if (error is PostgrestException) {
      return false;
    }
    final typeName = error.runtimeType.toString().toLowerCase();
    final msg = error.toString().toLowerCase();
    return typeName.contains('socketexception') ||
        typeName.contains('handshakeexception') ||
        typeName.contains('tlsexception') ||
        typeName.contains('clientexception') ||
        msg.contains('socketexception') ||
        msg.contains('handshakeexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('network is unreachable') ||
        msg.contains('connection refused') ||
        msg.contains('connection reset') ||
        msg.contains('connection closed') ||
        msg.contains('software caused connection abort') ||
        msg.contains('broken pipe') ||
        msg.contains('xmlhttprequest') ||
        msg.contains('failed to fetch') ||
        msg.contains('err_internet_disconnected') ||
        msg.contains('no address associated with hostname');
  }

  /// Strips technical/SQL/internal strings before returning a server message to UI.
  static String _safeServerMessage(
    String rawMsg, {
    required String fallbackAm,
    required String fallbackEn,
    required String languageCode,
  }) {
    final trimmed = rawMsg.trim();
    if (trimmed.isEmpty) {
      return _loc(languageCode, fallbackAm, fallbackEn);
    }
    final lower = trimmed.toLowerCase();
    const unsafePatterns = [
      'postgres',
      'sql',
      'column ',
      'relation ',
      'table ',
      'constraint',
      'syntax error',
      'pgrst',
      'pg_',
      'schema',
      'stack',
      'exception',
      'rpc',
      'select ',
      'insert ',
      'update ',
      'delete ',
      'permission denied',
      'jwt',
      'token',
      'hash',
    ];
    for (final p in unsafePatterns) {
      if (lower.contains(p)) {
        return _loc(languageCode, fallbackAm, fallbackEn);
      }
    }
    return trimmed;
  }

  /// Maps caught exceptions into accurate, non-leaking user-facing results.
  static CredentialAuthResult _mapCaughtAuthError(
    Object error, {
    required bool isRegister,
    required String languageCode,
  }) {
    debugPrint('[Auth] ${isRegister ? 'register' : 'login'} exception: $error');

    if (error is TimeoutException) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.networkError,
        message: _loc(
          languageCode,
          'የሰርቨር መልስ ጊዜ አልቋል። እባክዎ ግንኙነትዎን አረጋግጠው እንደገና ይሞክሩ።',
          'Request timed out waiting for the server. Please check your connection and try again.',
        ),
      );
    }

    if (error is PostgrestException) {
      final code = (error.code ?? '').trim();
      final lower = error.message.toLowerCase();

      if (code == '23505' ||
          lower.contains('duplicate') ||
          lower.contains('already exists')) {
        return CredentialAuthResult(
          status: CredentialAuthStatus.alreadyRegistered,
          message: _loc(
            languageCode,
            'ይህ ስልክ ቁጥር አስቀድሞ ተመዝግቧል። እባክዎ በመግቢያ (Login) ይግቡ።',
            'This phone number is already registered. Please log in instead.',
          ),
        );
      }

      if (code == 'PGRST202' ||
          code == '42883' ||
          lower.contains('could not find the function')) {
        return CredentialAuthResult(
          status: CredentialAuthStatus.serverError,
          message: _loc(
            languageCode,
            'የመለያ አገልግሎት በሰርቨር ላይ አልተገኘም። እባክዎ መተግበሪያውን ያድሱ ወይም ድጋፍ ሰጪን ያነጋግሩ።',
            'Account service is temporarily unavailable on the server. Please update the app or contact support.',
          ),
        );
      }

      if (code == '23514' || code == '22P02' || code == '23502') {
        return CredentialAuthResult(
          status: CredentialAuthStatus.validationError,
          message: _loc(
            languageCode,
            'ያስገቡት መረጃ ትክክል አይደለም። እባክዎ ስም፣ ስልክ ቁጥር እና የይለፍ ቃል አረጋግጠው ይሞክሩ።',
            'Invalid account details submitted. Please check your entries and try again.',
          ),
        );
      }

      if (code == '42501' ||
          code == 'PGRST301' ||
          lower.contains('permission denied') ||
          lower.contains('jwt')) {
        return CredentialAuthResult(
          status: CredentialAuthStatus.serverError,
          message: _loc(
            languageCode,
            'የአገልግሎት ፈቃድ ስህተት አጋጥሟል። እባክዎ መተግበሪያውን ያድሱ ወይም ድጋፍ ሰጪን ያነጋግሩ።',
            'Service authorization error occurred. Please update the app or contact support.',
          ),
        );
      }

      return CredentialAuthResult(
        status: CredentialAuthStatus.serverError,
        message: _loc(
          languageCode,
          isRegister
              ? 'መዝገባውን በሰርቨር ላይ ማጠናቀቅ አልተቻለም። እባክዎ ትንሽ ቆይተው እንደገና ይሞክሩ።'
              : 'መግቢያውን በሰርቨር ላይ ማረጋገጥ አልተቻለም። እባክዎ ትንሽ ቆይተው እንደገና ይሞክሩ።',
          isRegister
              ? 'Server error occurred while creating your account. Please try again shortly.'
              : 'Server error occurred while verifying your account. Please try again shortly.',
        ),
      );
    }

    if (_isNetworkException(error)) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.networkError,
        message: _loc(
          languageCode,
          'ከሰርቨር ጋር መገናኘት አልተቻለም። እባክዎ Wi-Fi ወይም ሞባይል ዳታ መብራቱን ያረጋግጡ።',
          'Could not reach the server. Please check your Wi-Fi or mobile data connection and try again.',
        ),
      );
    }

    if (error is FormatException || error is TypeError) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.serverError,
        message: _loc(
          languageCode,
          'ከሰርቨሩ ያልተጠበቀ መልስ መጥቷል። እባክዎ ትንሽ ቆይተው እንደገና ይሞክሩ።',
          'Received an unexpected response from the server. Please try again shortly.',
        ),
      );
    }

    return CredentialAuthResult(
      status: CredentialAuthStatus.serverError,
      message: _loc(
        languageCode,
        'የአገልግሎት ችግር አጋጥሟል። እባክዎ ትንሽ ቆይተው እንደገና ይሞክሩ።',
        'A service error prevented completing your request. Please try again shortly.',
      ),
    );
  }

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
  static Future<String?> checkRateLimit({String languageCode = 'en'}) async {
    final prefs = await SharedPreferences.getInstance();
    final expiry = prefs.getInt(_keyLockoutExpiry) ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now < expiry) {
      final secondsLeft = ((expiry - now) / 1000).ceil();
      return _loc(
        languageCode,
        'በተደጋጋሚ የተሳሳተ ሙከራ ተደርጓል። እባክዎ ከ$secondsLeft ሰከንድ በኋላ እንደገና ይሞክሩ።',
        'Too many failed attempts. Try again in $secondsLeft seconds.',
      );
    }
    return null;
  }

  static Future<void> recordFailedAttempt() async {
    final prefs = await SharedPreferences.getInstance();
    final int count = (prefs.getInt(_keyFailedAttempts) ?? 0) + 1;
    if (count >= 5) {
      final lockoutExpiry =
          DateTime.now().millisecondsSinceEpoch + (120 * 1000);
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
    if (cleanPhone.isEmpty) {
      return false;
    }
    try {
   final res = await SupabaseFailoverService.rpc(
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

  /// Helper to verify offline cached credentials on THIS exact device when genuinely offline.
  static Future<CredentialAuthResult?> _tryOfflineCachedLogin({
    required SharedPreferences prefs,
    required String cleanPhone,
    required String cleanPassword,
    required String candidateSessionToken,
    required String languageCode,
    String? fullName,
  }) async {
    final cachedPhone =
        prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '';
    final cachedHash = prefs.getString(_keyPasswordHash);
    final cachedSalt = prefs.getString(_keyPasswordSalt);
    final normalizedCached =
        SubscriptionService.sanitizeEthiopianPhone(cachedPhone);

    if (normalizedCached.isNotEmpty &&
        normalizedCached == cleanPhone &&
        cachedHash != null &&
        cachedSalt != null) {
      if (hashPassword(cleanPassword, cachedSalt) == cachedHash) {
        await resetFailedAttempts();
        await SessionService.setSessionToken(candidateSessionToken);
        await prefs.setBool(_keyIsAuth, true);
        return CredentialAuthResult(
          status: CredentialAuthStatus.success,
          message: _loc(
            languageCode,
            'ከመስመር ውጭ (Offline) በተረጋገጠ መለያዎ ገብተዋል።',
            'Logged in offline with verified device cache.',
          ),
          studentName: prefs.getString(_keyFullName) ?? (fullName ?? 'Student'),
          phoneNumber: cleanPhone,
          sessionToken: candidateSessionToken,
        );
      } else {
        await recordFailedAttempt();
        return CredentialAuthResult(
          status: CredentialAuthStatus.invalidCredentials,
          message: _loc(
            languageCode,
            'ያስገቡት የይለፍ ቃል ስህተት ነው። እባክዎ አረጋግጠው እንደገና ይሞክሩ።',
            'Incorrect password. Please check your password and try again.',
          ),
        );
      }
    }
    return null;
  }

  /// Authenticates a student via server-side `login_student_strict` RPC.
  /// Also supports the 3 dedicated Play Store Reviewer demo accounts.
  static Future<CredentialAuthResult> loginWithPhoneAndPassword({
    required String phoneNumber,
    required String password,
    String? fullName,
    int? grade,
    String languageCode = 'en',
  }) async {
    final rateLimitMsg = await checkRateLimit(languageCode: languageCode);
    if (rateLimitMsg != null) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.rateLimited,
        message: rateLimitMsg,
      );
    }

    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phoneNumber);
    final cleanPassword = password.trim();

    if (cleanPhone.isEmpty || cleanPhone.length < 9) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.validationError,
        message: _loc(
          languageCode,
          'እባክዎ ትክክለኛ የኢትዮጵያ ስልክ ቁጥር ያስገቡ።',
          'Please enter a valid Ethiopian phone number.',
        ),
      );
    }

    if (cleanPassword.isEmpty) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.validationError,
        message: _loc(
          languageCode,
          'እባክዎ የይለፍ ቃልዎን (Password) ያስገቡ።',
          'Please enter your password.',
        ),
      );
    }

    // Play Store Review Demo Accounts (3 accounts — unlocks all content, bypasses device lock)
    final demoEntry = demoReviewerAccounts[cleanPhone];
    if (demoEntry != null) {
      if (cleanPassword != demoEntry['password']) {
        return CredentialAuthResult(
          status: CredentialAuthStatus.invalidCredentials,
          message: _loc(
            languageCode,
            'ስልክ ቁጥር ወይም የይለፍ ቃል ስህተት ነው።',
            'Incorrect demo account password.',
          ),
        );
      }

      final prefs = await SharedPreferences.getInstance();
      final demoName = demoEntry['name'] as String;
      final demoGrade = demoEntry['grade'] as int;
      final demoStream = demoEntry['stream'] as String;
      final demoToken =
          'demo_reviewer_${cleanPhone}_${DateTime.now().millisecondsSinceEpoch}';

      await resetFailedAttempts();
      await SessionService.setSessionToken(demoToken);
      await prefs.setBool(_keyIsAuth, true);
      await prefs.setBool(_keyDemoReviewer, true);
      await prefs.setBool('has_registered', true);
      await prefs.setString(_keyFullName, demoName);
      await prefs.setString('user_name', demoName);
      await prefs.setString(_keyPhone, cleanPhone);
      await prefs.setString('phone_number', cleanPhone);
      await prefs.setString('registered_phone', cleanPhone);
      await prefs.setString('student_phone', cleanPhone);
      await prefs.setInt('selected_grade', demoGrade);
      await prefs.setInt('user_grade', demoGrade);
      await prefs.setString('user_stream', demoStream);
      await prefs.setString(_keySessionToken, demoToken);

      await SubscriptionService.applyActiveSubscription(
        packages: demoAllPackages,
        duration: const Duration(days: 365),
        mergeExisting: false,
      );

      return CredentialAuthResult(
        status: CredentialAuthStatus.success,
        message: 'Demo login successful!',
        studentName: demoName,
        phoneNumber: cleanPhone,
        sessionToken: demoToken,
        unlockedPackages: demoAllPackages,
        hasPackageUpdate: true,
        packageUpdateMessage: _loc(
          languageCode,
          'እንኳን ደህና መጡ $demoName! ሁሉም ትምህርቶች ተከፍተዋል።',
          'Signed in ($demoName)! All grades, lessons & exams are unlocked.',
        ),
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final String deviceId = await DeviceService.getPersistentDeviceId();
    final String currentSessionToken =
        await SessionService.getExistingSessionToken();
    final String candidateSessionToken = SessionService.generateUuidV4();

    final bool hasNet = await OfflineManager.isNetworkAvailable();
    if (!hasNet) {
      final offlineRes = await _tryOfflineCachedLogin(
        prefs: prefs,
        cleanPhone: cleanPhone,
        cleanPassword: cleanPassword,
        candidateSessionToken: candidateSessionToken,
        languageCode: languageCode,
        fullName: fullName,
      );
      if (offlineRes != null) {
        return offlineRes;
      }

      return CredentialAuthResult(
        status: CredentialAuthStatus.networkError,
        message: _loc(
          languageCode,
          'የበይነመረብ ግንኙነት የለም። ለመግባት እባክዎ Wi-Fi ወይም ሞባይል ዳታ ያብሩ።',
          'No internet connection. Please turn on Wi-Fi or mobile data to sign in.',
        ),
      );
    }

try {
      final rpcRes = await SupabaseFailoverService.rpc(
        'login_student_strict',
        params: {
          'p_phone_number': cleanPhone,
          'p_password': cleanPassword,
          'p_new_session_token': candidateSessionToken,
          'p_device_id': deviceId,
          if (currentSessionToken.isNotEmpty)
            'p_current_session_token': currentSessionToken,
        },
      ).timeout(const Duration(seconds: 10));

      if (rpcRes is! Map) {
        return CredentialAuthResult(
          status: CredentialAuthStatus.serverError,
          message: _loc(
            languageCode,
            'ከሰርቨሩ ያልተጠበቀ መልስ መጥቷል። እባክዎ እንደገና ይሞክሩ።',
            'Unexpected server response. Please try again shortly.',
          ),
        );
      }

      final map = Map<String, dynamic>.from(rpcRes);
      final bool success = map['success'] == true;

      if (!success) {
        final String errorCode = map['error_code']?.toString() ?? '';
        final String serverMsg = map['message']?.toString() ?? '';

        switch (errorCode) {
          case 'ACCOUNT_ACTIVE_ON_OTHER_DEVICE':
            return CredentialAuthResult(
              status: CredentialAuthStatus.alreadyActiveOnOtherDevice,
              isDeviceExpired: true,
              message: getDeviceBlockedMessage(languageCode),
            );  
        switch (errorCode) {
          case 'ACCOUNT_ACTIVE_ON_OTHER_DEVICE':
            return const CredentialAuthResult(
              status: CredentialAuthStatus.alreadyActiveOnOtherDevice,
              isDeviceExpired: true,
              message: deviceBlockedMessage,
            );
            
            
            
          case 'ACCOUNT_NOT_FOUND':
            await recordFailedAttempt();
            return CredentialAuthResult(
              status: CredentialAuthStatus.accountNotFound,
              message: _loc(
                languageCode,
                'በዚህ ስልክ ቁጥር የተመዘገበ መለያ አልተገኘም። እባክዎ መጀመሪያ ይመዝገቡ።',
                'No account found with this phone number. Please register first.',
              ),
            );
          case 'INACTIVE_ACCOUNT':
            return CredentialAuthResult(
              status: CredentialAuthStatus.inactiveAccount,
              message: _loc(
                languageCode,
                'ይህ መለያ በጊዜያዊነት ታግዷል። እባክዎ የድጋፍ ማዕከሉን ያነጋግሩ።',
                'This account is currently suspended. Please contact support.',
              ),
            );
          case 'INVALID_PASSWORD':
          case 'INVALID_CREDENTIALS':
            await recordFailedAttempt();
            return CredentialAuthResult(
              status: CredentialAuthStatus.invalidCredentials,
              message: _loc(
                languageCode,
                'ስልክ ቁጥር ወይም የይለፍ ቃል ስህተት ነው። እባክዎ አረጋግጠው እንደገና ይሞክሩ።',
                'Incorrect phone number or password. Please try again.',
              ),
            );
          case 'RATE_LIMITED':
          case 'TOO_MANY_ATTEMPTS':
            return CredentialAuthResult(
              status: CredentialAuthStatus.rateLimited,
              message: _safeServerMessage(
                serverMsg,
                fallbackAm: 'በተደጋጋሚ የተሳሳተ ሙከራ ተደርጓል። እባክዎ ትንሽ ቆይተው ይሞክሩ።',
                fallbackEn:
                    'Too many failed attempts. Please wait a moment and try again.',
                languageCode: languageCode,
              ),
            );
          default:
            return CredentialAuthResult(
              status: CredentialAuthStatus.serverError,
              message: _safeServerMessage(
                serverMsg,
                fallbackAm: 'መግቢያውን ማረጋገጥ አልተቻለም። እባክዎ መረጃዎን አረጋግጠው ይሞክሩ።',
                fallbackEn:
                    'Login failed due to a service error. Please verify your details and try again.',
                languageCode: languageCode,
              ),
            );
        }
      }

      // Server verified credentials & issued exclusive session lock for this device
      await resetFailedAttempts();
      await prefs.remove(_keyDemoReviewer);
      await SessionService.setSessionToken(candidateSessionToken);

      final dbName = (map['full_name'] as String?)?.trim();
      final effectiveName = (dbName != null && dbName.isNotEmpty)
          ? dbName
          : (fullName?.trim().isNotEmpty == true
              ? fullName!.trim()
              : 'Student');
      final int dbGrade = (map['grade'] as num?)?.toInt() ?? grade ?? 12;
      final String? dbStream = map['stream']?.toString();
      final String resolvedPhone =
          map['phone_number']?.toString() ?? cleanPhone;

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
      await prefs.setString('registered_phone', resolvedPhone);
      await prefs.setInt('selected_grade', dbGrade);
      await prefs.setInt('user_grade', dbGrade);
      if (dbStream != null && dbStream.isNotEmpty) {
        await prefs.setString('user_stream', dbStream);
      }
      await prefs.setString(_keySessionToken, candidateSessionToken);

      final String? lastPkgUpdate = map['last_package_update']?.toString();
      
      final bool hasPackageUpdate = pkgs.isNotEmpty ||
          (lastPkgUpdate != null && lastPkgUpdate.isNotEmpty);
      final String packageMsg = pkgs.isNotEmpty
          ? _loc(
              languageCode,
              'በተሳካ ሁኔታ ገብተዋል! ${pkgs.length} የተከፈቱ ፓኬጆች ተመሳስለዋል።',
              'Signed in! ${pkgs.length} unlocked package(s) synced to this device.',
            )
          : _loc(
              languageCode,
              'በተሳካ ሁኔታ ገብተዋል! ሁሉም የጥቅል መረጃዎች ታድሰዋል።',
              'Signed in! All learning packages are up to date.',
            );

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
      if (_isNetworkException(e)) {
        final offlineRes = await _tryOfflineCachedLogin(
          prefs: prefs,
          cleanPhone: cleanPhone,
          cleanPassword: cleanPassword,
          candidateSessionToken: candidateSessionToken,
          languageCode: languageCode,
          fullName: fullName,
        );
        if (offlineRes != null) {
          return offlineRes;
        }
      }

      return _mapCaughtAuthError(
        e,
        isRegister: false,
        languageCode: languageCode,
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
  static Future<CredentialAuthResult> registerStudent({
    required String fullName,
    required String phoneNumber,
    required String password,
    required int grade,
    String? stream,
    String? location,
    String languageCode = 'en',
  }) async {
    final rateLimitMsg = await checkRateLimit(languageCode: languageCode);
    if (rateLimitMsg != null) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.rateLimited,
        message: rateLimitMsg,
      );
    }

    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phoneNumber);
    final cleanName = fullName.trim();
    final cleanPassword = password.trim();
    final cleanLocation = (location ?? '').trim();

    if (cleanName.length < 2) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.validationError,
        message: _loc(
          languageCode,
          'እባክዎ ሙሉ ስምዎን በትክክል ያስገቡ (ቢያንስ 2 ፊደላት)።',
          'Please enter your full name (at least 2 characters).',
        ),
      );
    }

    if (cleanPhone.isEmpty || cleanPhone.length < 9) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.validationError,
        message: _loc(
          languageCode,
          'እባክዎ ትክክለኛ የኢትዮጵያ ስልክ ቁጥር ያስገቡ (09... ወይም 07...)።',
          'Please enter a valid Ethiopian phone number (09... or 07...).',
        ),
      );
    }

    if (cleanPassword.length < 4) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.validationError,
        message: _loc(
          languageCode,
          'የይለፍ ቃል ቢያንስ 4 ፊደላት ወይም ቁጥሮች መሆን አለበት።',
          'Password must be at least 4 characters.',
        ),
      );
    }

    final bool hasNet = await OfflineManager.isNetworkAvailable();
    if (!hasNet) {
      return CredentialAuthResult(
        status: CredentialAuthStatus.networkError,
        message: _loc(
          languageCode,
          'የበይነመረብ ግንኙነት የለም። አዲስ መለያ ለመመዝገብ እባክዎ Wi-Fi ወይም ሞባይል ዳታ ያብሩ።',
          'No internet connection. Please turn on Wi-Fi or mobile data to create an account.',
        ),
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final String deviceId = await DeviceService.getPersistentDeviceId();
    final String sessionToken = SessionService.generateUuidV4();

  try {
      final baseParams = <String, dynamic>{
        'p_phone_number': cleanPhone,
        'p_full_name': cleanName,
        'p_grade': grade,
        'p_stream': stream ?? (grade >= 11 ? 'Natural' : 'General'),
        'p_password': cleanPassword,
        'p_session_token': sessionToken,
        'p_device_id': deviceId,
      };

      dynamic rpcRes;
      try {
        rpcRes = await SupabaseFailoverService.rpc(
          'register_student_strict',
          params: {
            ...baseParams,
            if (cleanLocation.isNotEmpty) 'p_location': cleanLocation,
          },
        ).timeout(const Duration(seconds: 10));
      } on PostgrestException catch (e) {
        if (cleanLocation.isNotEmpty &&
            (e.code == 'PGRST202' || e.code == '42883')) {
          rpcRes = await SupabaseFailoverService.rpc(
            'register_student_strict',
            params: baseParams,
          ).timeout(const Duration(seconds: 10));
        } else {
          rethrow;
        }
      }      
      
      

      if (rpcRes is! Map) {
        return CredentialAuthResult(
          status: CredentialAuthStatus.serverError,
          message: _loc(
            languageCode,
            'ከሰርቨሩ ያልተጠበቀ መልስ መጥቷል። እባክዎ ትንሽ ቆይተው እንደገና ይሞክሩ።',
            'Unable to verify registration due to an unexpected server response. Please try again.',
          ),
        );
      }

      final map = Map<String, dynamic>.from(rpcRes);
      if (map['success'] != true) {
        final String errorCode = map['error_code']?.toString() ?? '';
        final String serverMsg = map['message']?.toString() ?? '';
        if (errorCode == 'ALREADY_REGISTERED') {
          return CredentialAuthResult(
            status: CredentialAuthStatus.alreadyRegistered,
            message: _loc(
              languageCode,
              'ይህ ስልክ ቁጥር አስቀድሞ ተመዝግቧል። በተመሳሳይ ቁጥር ሁለተኛ መለያ መፍጠር አይቻልም፤ እባክዎ በመግቢያ (Login) ይግቡ።',
              'This phone number is already registered. Please log in instead — a registered number cannot create a second account.',
            ),
          );
        }
        if (errorCode == 'INVALID_INPUT') {
          return CredentialAuthResult(
            status: CredentialAuthStatus.validationError,
            message: _safeServerMessage(
              serverMsg,
              fallbackAm: 'ያስገቡት መረጃ ትክክል አይደለም። እባክዎ አረጋግጠው እንደገና ይሞክሩ።',
              fallbackEn:
                  'Please verify your registration details and try again.',
              languageCode: languageCode,
            ),
          );
        }
        return CredentialAuthResult(
          status: CredentialAuthStatus.serverError,
          message: _safeServerMessage(
            serverMsg,
            fallbackAm: 'ምዝገባውን በሰርቨር ላይ ማጠናቀቅ አልተቻለም። እባክዎ ትንሽ ቆይተው ይሞክሩ።',
            fallbackEn:
                'Registration could not be completed on the server. Please try again shortly.',
            languageCode: languageCode,
          ),
        );
      }

      await resetFailedAttempts();
      await prefs.remove(_keyDemoReviewer);
      final String serverToken =
          (map['active_session_token'] ?? map['session_token'] ?? '')
              .toString()
              .trim();
      final String effectiveToken =
          serverToken.isNotEmpty ? serverToken : sessionToken;

      await SessionService.setSessionToken(effectiveToken);

      final dbName = (map['full_name'] as String?)?.trim();
      final effectiveName =
          (dbName != null && dbName.isNotEmpty) ? dbName : cleanName;
      final int resolvedGrade = (map['grade'] as num?)?.toInt() ?? grade;
      final String resolvedStream = map['stream']?.toString() ??
          (stream ?? (resolvedGrade >= 11 ? 'Natural' : 'General'));
      final String resolvedPhone =
          map['phone_number']?.toString() ?? cleanPhone;

      List<String> pkgs = [];
      try {
        await SubscriptionService.applyStudentSubscriptionRecord(map);
        pkgs = (await SubscriptionService.getUnlockedPackages()).toList();
      } catch (pkgErr) {
        debugPrint(
            '[Auth] register applyStudentSubscriptionRecord notice: $pkgErr');
      }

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
      await prefs.setString('registered_phone', resolvedPhone);
      await prefs.setInt('selected_grade', resolvedGrade);
      await prefs.setInt('user_grade', resolvedGrade);
      await prefs.setString('user_stream', resolvedStream);
      await prefs.setString(_keySessionToken, effectiveToken);
      if (cleanLocation.isNotEmpty) {
        await prefs.setString(_keyLocation, cleanLocation);
      }

   return CredentialAuthResult(
        status: CredentialAuthStatus.success,
        message: _loc(
          languageCode,
          'ምዝገባዎ ተሳክቷል! መለያዎ በንቃት ተከፍቷል።',
          'Registration successful! Your session is now active.',
        ),
        studentName: effectiveName,
        phoneNumber: resolvedPhone,
        sessionToken: effectiveToken,
        unlockedPackages: pkgs,
      );
    } catch (e) {
      return _mapCaughtAuthError(
        e,
        isRegister: true,
        languageCode: languageCode,
      );
    }
  }

  /// Verifies active session token against database.
  static Future<bool> verifyAndEnforceSingleDeviceSession() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_keyDemoReviewer) == true) {
      return true;
    }
    final phone =
        prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '';
    if (phone.isEmpty) {
      return true;
    }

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


static Future<void> logout() async {
    try {
      SessionGuard.stopMonitoring();
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString(_keyPhone) ??
        prefs.getString('phone_number') ??
        prefs.getString('registered_phone') ??
        '';
    final token = prefs.getString(_keySessionToken) ??
        prefs.getString('session_token') ??
        '';
    final deviceId = await DeviceService.getPersistentDeviceId();
    final isDemo = prefs.getBool(_keyDemoReviewer) == true;

    if (phone.isNotEmpty && !isDemo) {
      try {
        await SessionService.clearRemoteSession(
          phone,
          sessionToken: token,
          deviceId: deviceId,
        );
      } catch (e) {
        debugPrint('[Auth] clearRemoteSession notice during logout: $e');
      }
    }

    await prefs.setBool(_keyIsAuth, false);
    await prefs.remove(_keyDemoReviewer);
    await prefs.remove(_keyLocation);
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
    await prefs.remove(_keySessionToken);
    await prefs.remove('session_token');

    try {
      await DeviceService.clearLocalBinding();
    } catch (_) {}
    try {
      await SessionService.clearSessionToken();
    } catch (_) {}
    try {
      await SubscriptionService.revokeSession();
    } catch (_) {}
    try {
      await OfflineManager.deleteAllDownloads();
    } catch (e) {
      debugPrint('[Auth] deleteAllDownloads notice during logout: $e');
    }
  }



  /// Returns non-session saved phone hint (e.g. just-registered phone) for pre-filling Login.
  static Future<String> getSavedPhoneHint() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyPhone) ??
        prefs.getString('registered_phone') ??
        prefs.getString('phone_number') ??
        '';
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
      'fullName':
          prefs.getString(_keyFullName) ?? prefs.getString('user_name') ?? '',
      'phoneNumber':
          prefs.getString(_keyPhone) ?? prefs.getString('phone_number') ?? '',
      'sessionToken': token,
    };
  }
}