import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'secret_vault.dart';

/// Handles authenticated requests to Hugging Face Private Datasets
/// while bypassing device Wi-Fi HTTP proxies (`findProxy = DIRECT`).
class HuggingFaceService {
  /// Returns true if [url] points to Hugging Face Hub / Datasets / LFS CDN.
  static bool isHuggingFaceUrl(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    final lower = url.trim().toLowerCase();
    return lower.contains('huggingface.co/') || lower.contains('hf.co/');
  }

  /// Returns `Authorization: Bearer <token>` ONLY for Hugging Face URLs.
  static Map<String, String> headersForUrl(String? url) {
    if (!isHuggingFaceUrl(url)) return const <String, String>{};
    final token = SecretVault.getHuggingFaceToken();
    if (token.isEmpty) return const <String, String>{};
    return <String, String>{
      'Authorization': 'Bearer $token',
    };
  }

  /// Applies Hugging Face auth headers onto an outgoing `http.BaseRequest`.
  static void applyHeaders(http.BaseRequest request) {
    final headers = headersForUrl(request.url.toString());
    if (headers.isNotEmpty) {
      request.headers.addAll(headers);
    }
  }

  /// Creates an HTTP client that bypasses phone Wi-Fi proxy sniffers on mobile.
  static http.Client createClient({
    Duration connectionTimeout = const Duration(seconds: 25),
  }) {
    if (kIsWeb) {
      return http.Client();
    }
    final ioClient = HttpClient()
      ..connectionTimeout = connectionTimeout
      ..findProxy = (_) => 'DIRECT';
    return IOClient(ioClient);
  }

  /// Convenience authenticated GET request using direct proxy-bypassed client.
  static Future<http.Response> get(
    String url, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final client = createClient();
    try {
      final uri = Uri.parse(url.trim());
      final headers = headersForUrl(url);
      return await client.get(uri, headers: headers).timeout(timeout);
    } finally {
      client.close();
    }
  }
}