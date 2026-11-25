import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'subscription_service.dart';

enum DeviceBindingStatus {
  granted,
  boundSuccessfully,
  mismatch,
  noSubscription,
  inactive,
  expired,
  offlineTampered,
  networkError,
}

class DeviceBindingResult {
  final DeviceBindingStatus status;
  final String? message;
  final String? registeredDeviceId;
  final String currentDeviceId;

  const DeviceBindingResult({
    required this.status,
    required this.currentDeviceId,
    this.message,
    this.registeredDeviceId,
  });

  bool get isAllowed =>
      status == DeviceBindingStatus.granted ||
      status == DeviceBindingStatus.boundSuccessfully;
}

enum SessionValidationStatus {
  valid,
  supersededByNewLogin,
  accountSuspended,
  notAuthenticated,
  networkError,
}

class SessionValidationResult {
  final SessionValidationStatus status;
  final String? message;
  final Map<String, dynamic>? studentData;

  const SessionValidationResult({
    required this.status,
    this.message,
    this.studentData,
  });

  bool get isValid => status == SessionValidationStatus.valid;
}

/// Persistent Device Identification & Session Binding Service.
class DeviceService {
  static const String _persistentDeviceIdKey =
      'smart_learn_persistent_device_id';
  static const String _verifiedBindingKey =
      'smart_learn_verified_session_token';
  static String? _cachedDeviceId;

  static Future<String> getPersistentDeviceId() async {
    if (_cachedDeviceId != null && _cachedDeviceId!.isNotEmpty) {
      return _cachedDeviceId!;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_persistentDeviceIdKey);
      if (saved != null && saved.isNotEmpty) {
        _cachedDeviceId = saved;
        return saved;
      }

      String platformSeed = '';
      try {
        final deviceInfo = DeviceInfoPlugin();
        if (kIsWeb) {
          final web = await deviceInfo.webBrowserInfo;
          platformSeed =
              '${web.browserName.name}:${web.platform}:${web.userAgent}';
        } else if (defaultTargetPlatform == TargetPlatform.android) {
          final android = await deviceInfo.androidInfo;
          platformSeed =
              '${android.id}:${android.brand}:${android.model}:${android.hardware}';
        } else if (defaultTargetPlatform == TargetPlatform.iOS) {
          final ios = await deviceInfo.iosInfo;
          platformSeed =
              '${ios.identifierForVendor}:${ios.model}:${ios.systemVersion}';
        } else {
          platformSeed = defaultTargetPlatform.name;
        }
      } catch (e) {
        debugPrint('[DeviceService] device_info_plus fallback notice: $e');
        platformSeed = defaultTargetPlatform.name;
      }

      final entropy = SessionService.generateUuidV4();
      final digest =
          sha256.convert(utf8.encode('$platformSeed::$entropy')).toString();
      final generatedId = 'dev_${digest.substring(0, 32)}';

      await prefs.setString(_persistentDeviceIdKey, generatedId);
      _cachedDeviceId = generatedId;
      return generatedId;
    } catch (e) {
      debugPrint('[DeviceService] getPersistentDeviceId error: $e');
      final fallback =
          'dev_${SessionService.generateUuidV4().replaceAll('-', '')}';
      _cachedDeviceId = fallback;
      return fallback;
    }
  }

  static Future<String> getDeviceId() async => getPersistentDeviceId();

  static Future<void> bindDeviceToSubscription(
    String phoneNumber,
    String packageId,
  ) async {
    try {
      final token = await SessionService.getExistingSessionToken();
      if (token.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_verifiedBindingKey, token);
    } catch (e) {
      debugPrint('[DeviceService] bindDeviceToSubscription notice: $e');
    }
  }

  static Future<bool> verifyOfflineTamperIntegrity() async => true;

  static Future<DeviceBindingResult> verifyAndBindSubscription({
    required String phoneNumber,
    required String packageId,
  }) async {
    final String deviceId = await getPersistentDeviceId();
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'\s+'), '').trim();

    if (cleanPhone.isEmpty) {
      return DeviceBindingResult(
        status: DeviceBindingStatus.noSubscription,
        currentDeviceId: deviceId,
        message: 'Please enter a valid phone number.',
      );
    }

    try {
      final validation = await SessionService.validateActiveSession(cleanPhone);

      if (validation.status == SessionValidationStatus.supersededByNewLogin) {
        return DeviceBindingResult(
          status: DeviceBindingStatus.mismatch,
          currentDeviceId: deviceId,
          message: validation.message ??
              'Account active on another device. Please log out from your previous device first',
        );
      }

      if (validation.status == SessionValidationStatus.accountSuspended) {
        return DeviceBindingResult(
          status: DeviceBindingStatus.inactive,
          currentDeviceId: deviceId,
          message: validation.message ?? 'This account is currently inactive.',
        );
      }

      if (validation.status == SessionValidationStatus.notAuthenticated) {
        return DeviceBindingResult(
          status: DeviceBindingStatus.noSubscription,
          currentDeviceId: deviceId,
          message: validation.message ?? 'Please log in first.',
        );
      }

      final prefs = await SharedPreferences.getInstance();
      final token = await SessionService.getExistingSessionToken();
      if (token.isEmpty) {
        return DeviceBindingResult(
          status: DeviceBindingStatus.noSubscription,
          currentDeviceId: deviceId,
          message: 'Please log in first.',
        );
      }
      await prefs.setString(_verifiedBindingKey, token);

      return DeviceBindingResult(
        status: DeviceBindingStatus.granted,
        currentDeviceId: deviceId,
        registeredDeviceId: deviceId,
        message: 'Session verified successfully.',
      );
    } catch (e) {
      debugPrint('[DeviceService] Subscription verification notice: $e');
      return DeviceBindingResult(
        status: DeviceBindingStatus.granted,
        currentDeviceId: deviceId,
        message: 'Session active.',
      );
    }
  }

  static Future<void> clearLocalBinding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_verifiedBindingKey);
    await prefs.setBool('is_authenticated', false);
    await SessionService.clearSessionToken();
  }
}

/// Session Token & Server-Side Single-Device Lock Validation Service.
class SessionService {
  static const String _keySessionToken = 'smart_learn_session_token';
  static const String _keyLastLoginAt = 'smart_learn_last_login_at';

  static String? _cachedSessionToken;
  static final Random _secureRandom = Random.secure();

  static Future<bool> clearRemoteSession(
    String phoneNumber, {
    String? sessionToken,
    String? deviceId,
  }) async {
    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phoneNumber);
    if (cleanPhone.isEmpty) return false;

    final effectiveToken = sessionToken ?? (_cachedSessionToken ?? '');
    final effectiveDeviceId =
        deviceId ?? await DeviceService.getPersistentDeviceId();

    try {
      final supabase = Supabase.instance.client;
      final res = await supabase.rpc(
        'logout_student_strict',
        params: {
          'p_phone_number': cleanPhone,
          'p_session_token': effectiveToken,
          'p_device_id': effectiveDeviceId,
        },
      ).timeout(const Duration(seconds: 7));

      if (res is Map && res['success'] == true) {
        debugPrint(
            '[SessionService] Remote session cleared via RPC for $cleanPhone');
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('[SessionService] clearRemoteSession RPC notice: $e');
      return false;
    }
  }

  static String generateUuidV4() {
    final values = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    values[6] = (values[6] & 0x0f) | 0x40;
    values[8] = (values[8] & 0x3f) | 0x80;

    final hex = values.map((b) => b.toRadixString(16).padLeft(2, '0')).toList();
    return '${hex[0]}${hex[1]}${hex[2]}${hex[3]}-'
        '${hex[4]}${hex[5]}-'
        '${hex[6]}${hex[7]}-'
        '${hex[8]}${hex[9]}-'
        '${hex[10]}${hex[11]}${hex[12]}${hex[13]}${hex[14]}${hex[15]}';
  }

  static Future<void> setSessionToken(String token) async {
    _cachedSessionToken = token;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keySessionToken, token);
      await prefs.setString(
          _keyLastLoginAt, DateTime.now().toUtc().toIso8601String());
    } catch (e) {
      debugPrint('[SessionService] setSessionToken error: $e');
    }
  }

  static Future<String> getExistingSessionToken() async {
    if (_cachedSessionToken != null && _cachedSessionToken!.isNotEmpty) {
      return _cachedSessionToken!;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final bool isAuth = prefs.getBool('is_authenticated') ?? false;
      if (!isAuth) return '';

      String? saved = prefs.getString(_keySessionToken);
      if (saved == null || saved.isEmpty) {
        saved = prefs.getString('session_token');
      }

      if (saved != null && saved.isNotEmpty) {
        _cachedSessionToken = saved;
        return saved;
      }
    } catch (e) {
      debugPrint('[SessionService] getExistingSessionToken notice: $e');
    }
    return '';
  }

  static Future<String> getOrCreateSessionToken() async =>
      getExistingSessionToken();

  static Future<String> getSessionToken() async => getExistingSessionToken();

  static Future<void> deleteLocalSessionFiles() async {
    if (kIsWeb) return;
    try {
      final List<Directory?> dirs = [];
      try {
        dirs.add(await getApplicationDocumentsDirectory());
      } catch (_) {}
      try {
        dirs.add(await getApplicationSupportDirectory());
      } catch (_) {}
      try {
        dirs.add(await getTemporaryDirectory());
      } catch (_) {}

      for (final dir in dirs) {
        if (dir == null || !await dir.exists()) continue;
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is File) {
            final name = entity.uri.pathSegments.last.toLowerCase();
            if (name.contains('session') || name.endsWith('.sess')) {
              try {
                await entity.delete();
              } catch (_) {}
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[SessionService] deleteLocalSessionFiles notice: $e');
    }
  }

  static Future<void> clearSessionToken() async {
    _cachedSessionToken = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keySessionToken);
      await prefs.remove('session_token');
      await prefs.remove(_keyLastLoginAt);
      await prefs.remove('smart_learn_verified_session_token');
    } catch (_) {}
    await deleteLocalSessionFiles();
  }

  static Future<SessionValidationResult> validateActiveSession(
    String phoneNumber,
  ) async {
    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phoneNumber);
    if (cleanPhone.isEmpty) {
      return const SessionValidationResult(
        status: SessionValidationStatus.notAuthenticated,
        message: 'No phone number.',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final localToken =
        prefs.getString(_keySessionToken) ?? _cachedSessionToken ?? '';
    if (localToken.isEmpty) {
      return const SessionValidationResult(
        status: SessionValidationStatus.notAuthenticated,
        message: 'No active session.',
      );
    }

    final deviceId = await DeviceService.getPersistentDeviceId();

    try {
      final supabase = Supabase.instance.client;
      final res = await supabase.rpc(
        'validate_student_session',
        params: {
          'p_phone_number': cleanPhone,
          'p_session_token': localToken,
          'p_device_id': deviceId,
        },
      ).timeout(const Duration(seconds: 7));

      if (res is Map) {
        final map = Map<String, dynamic>.from(res);
        final bool valid = map['valid'] == true;
        final String status = map['status']?.toString() ?? '';

        if (!valid) {
          if (status == 'account_suspended') {
            return SessionValidationResult(
              status: SessionValidationStatus.accountSuspended,
              message: 'This account is suspended. Please contact support.',
              studentData: map,
            );
          }
          if (status == 'session_revoked') {
            return SessionValidationResult(
              status: SessionValidationStatus.supersededByNewLogin,
              message:
                  'Account active on another device. Please log out from your previous device first',
              studentData: map,
            );
          }
          return SessionValidationResult(
            status: SessionValidationStatus.notAuthenticated,
            message: 'Session is no longer active. Please log in again.',
            studentData: map,
          );
        }

        return SessionValidationResult(
          status: SessionValidationStatus.valid,
          studentData: map,
        );
      }

      return const SessionValidationResult(
          status: SessionValidationStatus.valid);
    } catch (e) {
      debugPrint('[SessionService] validateActiveSession network notice: $e');
      return const SessionValidationResult(
          status: SessionValidationStatus.valid);
    }
  }

  static String formatForDisplay(String token) {
    if (token.length <= 16) return token;
    return '${token.substring(0, 8)}...${token.substring(token.length - 6)}';
  }
}
