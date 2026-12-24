import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Controls Android `FLAG_SECURE` per screen so only protected study pages
/// block screenshots and screen recording.
class ScreenSecurityService {
  static const MethodChannel _channel =
      MethodChannel('ethio_concept_center/screen_security');
  static int _activeLocks = 0;
  static const bool allowCapture = false; // true = allow everywhere

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> enable() async {
    _activeLocks++;
    if (_activeLocks == 1 && _isAndroid && !allowCapture) {
      try {
        await _channel.invokeMethod<bool>('enableSecure');
      } catch (e) {
        debugPrint('[ScreenSecurityService] enable notice: $e');
      }
    }
  }

  static Future<void> disable() async {
    if (_activeLocks > 0) {
      _activeLocks--;
    }
    if (_activeLocks == 0 && _isAndroid) {
      try {
        await _channel.invokeMethod<bool>('disableSecure');
      } catch (e) {
        debugPrint('[ScreenSecurityService] disable notice: $e');
      }
    }
  }
}