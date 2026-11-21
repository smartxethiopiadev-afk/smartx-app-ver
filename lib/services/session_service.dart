import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'device_service.dart';
import 'subscription_service.dart';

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

/// Session Token & Server-Side Single-Device Lock Validation Service.
class SessionService {
  static const String _keySessionToken = 'smart_learn_session_token';
  static const String _keyLastLoginAt = 'smart_learn_last_login_at';

  static String? _cachedSessionToken;
  static final Random _secureRandom = Random.secure();

  /// Explicitly clears the active remote session in Supabase on logout so another device can log in.
  static Future<bool> clearRemoteSession(
    String phoneNumber, {
    String? sessionToken,
    String? deviceId,
  }) async {
    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phoneNumber);
    if (cleanPhone.isEmpty) return false;

    final effectiveToken = sessionToken ?? (_cachedSessionToken ?? '');
    final effectiveDeviceId = deviceId ?? await DeviceService.getPersistentDeviceId();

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
        debugPrint('[SessionService] Remote session cleared via RPC for $cleanPhone');
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('[SessionService] clearRemoteSession RPC notice: $e');
      return false;
    }
  }

  /// Generates a standard RFC-4122 Version 4 UUID string.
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

  /// Persists an explicit server-accepted session token locally.
  static Future<void> setSessionToken(String token) async {
    _cachedSessionToken = token;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keySessionToken, token);
      await prefs.setString(_keyLastLoginAt, DateTime.now().toUtc().toIso8601String());
    } catch (e) {
      debugPrint('[SessionService] setSessionToken error: $e');
    }
  }

  /// Gets the existing session token, or generates and persists a new UUID v4 token.
  static Future<String> getOrCreateSessionToken() async {
    if (_cachedSessionToken != null && _cachedSessionToken!.isNotEmpty) {
      return _cachedSessionToken!;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      String? saved = prefs.getString(_keySessionToken);
      if (saved == null || saved.isEmpty) {
        saved = prefs.getString('session_token');
      }

      if (saved != null && saved.isNotEmpty) {
        _cachedSessionToken = saved;
        await prefs.setString(_keySessionToken, saved);
        return saved;
      }

      final newToken = generateUuidV4();
      await setSessionToken(newToken);
      return newToken;
    } catch (e) {
      debugPrint('[SessionService] getOrCreateSessionToken error: $e');
      final fallbackToken = generateUuidV4();
      _cachedSessionToken = fallbackToken;
      return fallbackToken;
    }
  }

  /// Rotates local session token.
  static Future<String> rotateSessionToken() async {
    final newToken = generateUuidV4();
    await setSessionToken(newToken);
    return newToken;
  }

  /// Returns the current active session token.
  static Future<String> getSessionToken() async {
    return getOrCreateSessionToken();
  }

  /// Clears the active local session token (on logout).
  static Future<void> clearSessionToken() async {
    _cachedSessionToken = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keySessionToken);
      await prefs.remove(_keyLastLoginAt);
    } catch (_) {}
  }

  /// Deprecated direct table write — session locking now happens server-side inside
  /// `login_student_strict` and `register_student_strict`. Kept as no-op compatibility shim
  /// that validates the active session cleanly without overwriting another device's lock.
  static Future<bool> syncSessionTokenToSupabase({
    required String phoneNumber,
    required String sessionToken,
    String? fullName,
  }) async {
    final validation = await validateActiveSession(phoneNumber);
    return validation.isValid;
  }

  /// Validates the current device's [active_session_token] & [device_id] server-side via RPC.
  static Future<SessionValidationResult> validateActiveSession(String phoneNumber) async {
    final cleanPhone = SubscriptionService.sanitizeEthiopianPhone(phoneNumber);
    if (cleanPhone.isEmpty) {
      return const SessionValidationResult(
        status: SessionValidationStatus.notAuthenticated,
        message: 'No phone number.',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final localToken = prefs.getString(_keySessionToken) ?? _cachedSessionToken ?? '';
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
              message: 'Account active on another device. Please log out from your previous device first',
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

      return const SessionValidationResult(status: SessionValidationStatus.valid);
    } catch (e) {
      debugPrint('[SessionService] validateActiveSession network notice: $e');
      return const SessionValidationResult(status: SessionValidationStatus.valid);
    }
  }

  /// Formats a session token for compact preview.
  static String formatForDisplay(String token) {
    if (token.length <= 16) return token;
    return '${token.substring(0, 8)}...${token.substring(token.length - 6)}';
  }
}
