import 'dart:convert';

/// Placeholder vault stored safely in Git (zero secrets committed).
/// Overwritten automatically during CI release build with XOR-scrambled bytes.
class SecretVault {
  static const List<int> _k = <int>[];
  static const List<int> _d = <int>[];
  static const String _localEnvToken =
      String.fromEnvironment('HF_READ_TOKEN', defaultValue: '');

  static String getHuggingFaceToken() {
    if (_d.isNotEmpty && _k.isNotEmpty) {
      final bytes = List<int>.generate(
        _d.length,
        (i) => _d[i] ^ _k[i % _k.length],
      );
      return utf8.decode(bytes);
    }
    return _localEnvToken.trim();
  }
}