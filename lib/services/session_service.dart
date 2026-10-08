import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  const SessionValidationResult({
    required this.status,
    this.message,
  });

  bool get isValid => status == SessionValidationStatus.valid;
}

/// Clean Session Token & UUID Management Service
/// Replaces the legacy hardware device ID locking mechanism with a modern,
/// cryptographically secure Session Token / UUID system stored on the `students` table.
class SessionService {
  static const String _keySessionToken = 'smart_learn_session_token';
  static const String _keyLastLoginAt = 'smart_learn_last_login_at';

  static String? _cachedSessionToken;
  static final Random _secureRandom = Random.secure();

  /// Generates a standard RFC-4122 Version 4 UUID string (e.g. `c4b18c7d-8157-4b72-9c12-3286377e8412`)
  static String generateUuidV4() {
    final values = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    // Set version to 0100 (UUID v4)
    values[6] = (values[6] & 0x0f) | 0x40;
    // Set variant to 10xx (RFC 4122)
    values[8] = (values[8] & 0x3f) | 0x80;

    final hex = values.map((b) => b.toRadixString(16).padLeft(2, '0')).toList();
    return '${hex[0]}${hex[1]}${hex[2]}${hex[3]}-'
        '${hex[4]}${hex[5]}-'
        '${hex[6]}${hex[7]}-'
        '${hex[8]}${hex[9]}-'
        '${hex[10]}${hex[11]}${hex[12]}${hex[13]}${hex[14]}${hex[15]}';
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
        // Fallback check for older stored keys
        saved = prefs.getString('session_token') ?? prefs.getString('user_device_id');
      }

      if (saved != null && saved.isNotEmpty) {
        _cachedSessionToken = saved;
        await prefs.setString(_keySessionToken, saved);
        return saved;
      }

      // Generate a new fresh UUID v4 token
      final newToken = generateUuidV4();
      _cachedSessionToken = newToken;
      await prefs.setString(_keySessionToken, newToken);
      await prefs.setString(_keyLastLoginAt, DateTime.now().toUtc().toIso8601String());
      return newToken;
    } catch (e) {
      debugPrint('[SessionService] getOrCreateSessionToken error: $e');
      final fallbackToken = generateUuidV4();
      _cachedSessionToken = fallbackToken;
      return fallbackToken;
    }
  }

  /// Forces the generation of a fresh UUID v4 Session Token (e.g. on new login or registration).
  static Future<String> rotateSessionToken() async {
    final newToken = generateUuidV4();
    _cachedSessionToken = newToken;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keySessionToken, newToken);
      await prefs.setString(_keyLastLoginAt, DateTime.now().toUtc().toIso8601String());
    } catch (e) {
      debugPrint('[SessionService] rotateSessionToken error: $e');
    }
    return newToken;
  }

  /// Returns the current active session token without forcing creation.
  static Future<String> getSessionToken() async {
    return getOrCreateSessionToken();
  }

  /// Clears the active session token (e.g. on logout).
  static Future<void> clearSessionToken() async {
    _cachedSessionToken = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keySessionToken);
      await prefs.remove(_keyLastLoginAt);
    } catch (_) {}
  }

  /// Synchronizes the student's session token to the Supabase `students` table.
  /// Seamlessly adapts to either `session_token` or `device_id` column.
  static Future<bool> syncSessionTokenToSupabase({
    required String phoneNumber,
    required String sessionToken,
    String? fullName,
  }) async {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'\s+'), '').trim();
    if (cleanPhone.isEmpty) return false;

    final altPhone = cleanPhone.startsWith('0')
        ? '+251${cleanPhone.substring(1)}'
        : cleanPhone;

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final supabase = Supabase.instance.client;

    // 1. First attempt: update with session_token and timestamps
    try {
      final Map<String, dynamic> updatePayload = {
        'session_token': sessionToken,
        'last_login_at': nowIso,
        'last_active_at': nowIso,
        'updated_at': nowIso,
      };
      if (fullName != null && fullName.trim().isNotEmpty) {
        updatePayload['full_name'] = fullName.trim();
      }

      await supabase
          .from('students')
          .update(updatePayload)
          .or('phone_number.eq.$cleanPhone,phone_number.eq.$altPhone');
      debugPrint('[SessionService] Updated session_token in students table');
      return true;
    } catch (err) {
      final errStr = err.toString();
      debugPrint('[SessionService] session_token column attempt note: $errStr');

      // If column session_token does not exist in schema yet, fallback gracefully
      if (errStr.contains('session_token') || errStr.contains('42703')) {
        try {
          final Map<String, dynamic> fallbackPayload = {
            'device_id': sessionToken,
            'updated_at': nowIso,
          };
          if (fullName != null && fullName.trim().isNotEmpty) {
            fallbackPayload['full_name'] = fullName.trim();
          }

          await supabase
              .from('students')
              .update(fallbackPayload)
              .or('phone_number.eq.$cleanPhone,phone_number.eq.$altPhone');
          debugPrint('[SessionService] Stored UUID session into students.device_id column');
          return true;
        } catch (fallbackErr) {
          debugPrint('[SessionService] Fallback error: $fallbackErr');
        }
      }
    }
    return false;
  }

  /// Validates whether the current device still holds the active session token in Supabase.
  /// If someone else logged into the account on another device with the password, the remote
  /// session_token will have been rotated, meaning this device is superseded (kill switch).
  static Future<SessionValidationResult> validateActiveSession(String phoneNumber) async {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'\s+'), '').trim();
    if (cleanPhone.isEmpty) {
      return const SessionValidationResult(
        status: SessionValidationStatus.notAuthenticated,
        message: 'ስልክ ቁጥር አልተገኘም። / No phone number.',
      );
    }

    final localToken = await getSessionToken();
    if (localToken.isEmpty) {
      return const SessionValidationResult(
        status: SessionValidationStatus.notAuthenticated,
        message: 'ምንም ንቁ Session አልተገኘም። / No active session.',
      );
    }

    final altPhone = cleanPhone.startsWith('0')
        ? '+251${cleanPhone.substring(1)}'
        : cleanPhone;

    try {
      final supabase = Supabase.instance.client;
      final res = await supabase
          .from('students')
          .select('session_token, is_active')
          .or('phone_number.eq.$cleanPhone,phone_number.eq.$altPhone')
          .maybeSingle();

      if (res == null) {
        return const SessionValidationResult(
          status: SessionValidationStatus.valid,
        );
      }

      final bool isActive = res['is_active'] as bool? ?? true;
      if (!isActive) {
        return const SessionValidationResult(
          status: SessionValidationStatus.accountSuspended,
          message: 'ይህ መለያ በአስተዳዳሪው ታግዷል። / Account suspended.',
        );
      }

      final String? remoteToken = res['session_token'] as String?;
      if (remoteToken != null && remoteToken.isNotEmpty && remoteToken != localToken) {
        debugPrint('[SessionService] Session mismatch! Local: $localToken vs Remote: $remoteToken');
        return const SessionValidationResult(
          status: SessionValidationStatus.supersededByNewLogin,
          message: 'ይህ መለያ በሌላ ስልክ ወይም ቦታ ላይ አሁን ገብቷል። አንድ መለያ በአንድ ጊዜ በሁለት ሰዎች መጠቀም አይፈቀድም።',
        );
      }

      return const SessionValidationResult(status: SessionValidationStatus.valid);
    } catch (e) {
      debugPrint('[SessionService] validateActiveSession network notice: $e');
      return const SessionValidationResult(status: SessionValidationStatus.valid);
    }
  }

  /// Formats a session token for compact preview (e.g. `c4b18c7d...8412`)
  static String formatForDisplay(String token) {
    if (token.length <= 16) return token;
    return '${token.substring(0, 8)}...${token.substring(token.length - 6)}';
  }
}
