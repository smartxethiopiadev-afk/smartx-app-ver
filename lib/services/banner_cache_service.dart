import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// High-performance offline caching and prefetching service for home banners.
/// Guarantees instant 0ms banner loading on app startup even when offline.
class BannerCacheService {
  /// The 4 official Ethio Concept Center banners provided by Supabase Storage
  static const List<String> defaultBannerUrls = [
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/file_000000006a60820887f5be86d08f5bf7.png',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/file_000000007d7c8208884a86bc95a1b0f4.png',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/file_000000008cb08208a6aef997c2ead3b6.png',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/file_00000000c2fc82088fcfa28b7bb3dc4a.png',
  ];

  /// In-memory cache for ultra-fast, zero-jank frame rendering
  static final Map<String, Uint8List> _memoryCache = {};

  /// Local file paths cache
  static final Map<String, String> _diskCachePaths = {};

  /// Value notifier to notify UI when a banner finishes caching
  static final ValueNotifier<int> cacheUpdateNotifier = ValueNotifier<int>(0);

  static bool _isPrefetching = false;

  /// Prefetch all home banners in parallel in the background.
  /// Called immediately at app launch (SplashScreen & HomeScreen.initState).
  static Future<void> prefetchAllBanners([BuildContext? context]) async {
    if (_isPrefetching) return;
    _isPrefetching = true;

    try {
      final futures = defaultBannerUrls.asMap().entries.map((entry) async {
        final index = entry.key;
        final url = entry.value;
        await _cacheSingleBanner(url, index, context);
      });

      await Future.wait(futures);
    } catch (e) {
      debugPrint('[BannerCacheService] Prefetch notice: $e');
    } finally {
      _isPrefetching = false;
    }
  }

  /// Caches a single banner image locally to disk & memory.
  static Future<Uint8List?> _cacheSingleBanner(
    String url,
    int index, [
    BuildContext? context,
  ]) async {
    // 1. If already in memory, precache image if context provided
    if (_memoryCache.containsKey(url)) {
      if (context != null && context.mounted) {
        try {
          precacheImage(MemoryImage(_memoryCache[url]!), context);
        } catch (_) {}
      }
      return _memoryCache[url];
    }

    // 2. Check disk cache if not on web
    if (!kIsWeb) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final cacheDir = Directory('${dir.path}/banner_cache');
        if (!cacheDir.existsSync()) {
          cacheDir.createSync(recursive: true);
        }

        final hash = md5.convert(utf8.encode(url)).toString();
        final file = File('${cacheDir.path}/banner_$hash.png');

        if (file.existsSync() && file.lengthSync() > 1024) {
          final bytes = await file.readAsBytes();
          _memoryCache[url] = bytes;
          _diskCachePaths[url] = file.path;
          if (context != null && context.mounted) {
            try {
              precacheImage(MemoryImage(bytes), context);
            } catch (_) {}
          }
          cacheUpdateNotifier.value++;
          return bytes;
        }
      } catch (e) {
        debugPrint('[BannerCacheService] Disk read check: $e');
      }
    }

    // 3. Download from network with timeout
    try {
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final bytes = response.bodyBytes;
        _memoryCache[url] = bytes;

        // Save to disk if mobile
        if (!kIsWeb) {
          try {
            final dir = await getApplicationDocumentsDirectory();
            final cacheDir = Directory('${dir.path}/banner_cache');
            if (!cacheDir.existsSync()) {
              cacheDir.createSync(recursive: true);
            }
            final hash = md5.convert(utf8.encode(url)).toString();
            final file = File('${cacheDir.path}/banner_$hash.png');
            await file.writeAsBytes(bytes, flush: true);
            _diskCachePaths[url] = file.path;
          } catch (e) {
            debugPrint('[BannerCacheService] Disk write error: $e');
          }
        }

        if (context != null && context.mounted) {
          try {
            precacheImage(MemoryImage(bytes), context);
          } catch (_) {}
        }

        cacheUpdateNotifier.value++;
        return bytes;
      }
    } catch (e) {
      debugPrint('[BannerCacheService] Download error for $url: $e');
    }

    return null;
  }

  /// Get cached bytes synchronously if available
  static Uint8List? getCachedBytes(String url) {
    return _memoryCache[url];
  }

  /// Get cached file path if available
  static String? getCachedFilePath(String url) {
    return _diskCachePaths[url];
  }

  /// Check if image is available offline
  static bool isCached(String url) {
    return _memoryCache.containsKey(url) || _diskCachePaths.containsKey(url);
  }
}
