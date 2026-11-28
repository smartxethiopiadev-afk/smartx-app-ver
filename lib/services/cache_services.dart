import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/video_model.dart';
import 'offline_manager.dart';

/// High-performance offline caching and prefetching service for DB-driven home banners.
class BannerCacheService {
  static const String _cachedBannerUrlsKey = 'cached_banner_urls_v3';
  static final Map<String, Uint8List> _memoryCache = {};
  static final Map<String, String> _diskCachePaths = {};
  static final ValueNotifier<int> cacheUpdateNotifier = ValueNotifier<int>(0);
  static bool _isPrefetching = false;

  /// Official Home Page Showcase Banner URLs (synced with public.learning_contents).
  static const List<String> defaultHomeBannerUrls = [
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021352_734.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021357_668.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021400_258.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021402_864.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021405_142.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021406_916.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021408_614.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021410_173.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021412_109.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021414_081.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021416_169.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021417_505.jpg',
  ];

  /// Fetches banner image URLs from Supabase `learning_contents` table + SharedPreferences cache,
  /// falling back to [defaultHomeBannerUrls] when offline or DB has no banner URLs yet.
  static Future<List<String>> fetchBannerUrls() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final online = await OfflineManager.isNetworkAvailable();

      if (online) {
        try {
          final resp = await Supabase.instance.client
              .from('learning_contents')
              .select('cover_image_url, thumbnail_url, category')
              .eq('is_active', true)
              .eq('content_type', 'announcement')
              .order('order_index', ascending: true)
              .limit(20)
              .timeout(const Duration(seconds: 6));

          final List<String> urls = [];
          for (final row in resp) {
            final cover = (row['cover_image_url'] ?? '').toString().trim();
            final thumb = (row['thumbnail_url'] ?? '').toString().trim();
            final chosen = cover.isNotEmpty ? cover : thumb;
            if (chosen.startsWith('http') && !urls.contains(chosen)) {
              urls.add(chosen);
            }
          }

          if (urls.isNotEmpty) {
            await prefs.setStringList(_cachedBannerUrlsKey, urls);
            return urls;
          }
        } catch (e) {
          debugPrint('[BannerCacheService] DB banner query notice: $e');
        }
      }

      final cached = prefs.getStringList(_cachedBannerUrlsKey);
      if (cached != null && cached.isNotEmpty) {
        return cached;
      }
      return List<String>.from(defaultHomeBannerUrls);
    } catch (e) {
      debugPrint('[BannerCacheService] fetchBannerUrls notice: $e');
      return List<String>.from(defaultHomeBannerUrls);
    }
  }

  /// Prefetch active DB home banners in parallel in the background.
  static Future<void> prefetchAllBanners([BuildContext? context]) async {
    if (_isPrefetching) return;
    _isPrefetching = true;

    try {
      final urls = await fetchBannerUrls();
      if (urls.isEmpty) return;

      final futures = urls.asMap().entries.map((entry) async {
        await _cacheSingleBanner(entry.value, entry.key, context);
      });
      await Future.wait(futures);
    } catch (e) {
      debugPrint('[BannerCacheService] Prefetch notice: $e');
    } finally {
      _isPrefetching = false;
    }
  }

  static Future<Uint8List?> _cacheSingleBanner(
    String url,
    int index, [
    BuildContext? context,
  ]) async {
    if (_memoryCache.containsKey(url)) {
      if (context != null && context.mounted) {
        try {
          precacheImage(MemoryImage(_memoryCache[url]!), context);
        } catch (_) {}
      }
      return _memoryCache[url];
    }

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

    try {
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final bytes = response.bodyBytes;
        _memoryCache[url] = bytes;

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

  static Uint8List? getCachedBytes(String url) => _memoryCache[url];

  static String? getCachedFilePath(String url) => _diskCachePaths[url];

  static bool isCached(String url) =>
      _memoryCache.containsKey(url) || _diskCachePaths.containsKey(url);
}

/// High-Performance Local Cache Layer for Course, Unit & Tutorial Videos.
class VideoCacheService {
  static final VideoCacheService _instance = VideoCacheService._internal();
  factory VideoCacheService() => _instance;
  VideoCacheService._internal();

  static const String _kTutorialVideosKey = 'cached_tutorial_videos_v2';
  static const String _kGradeVideosPrefix = 'cached_videos_g';
  static const String _kSubjectVideosPrefix = 'cached_subject_videos_';

  final Map<String, List<VideoModel>> _memoryCache = {};

  Future<void> cacheTutorialVideos(List<VideoModel> videos) async {
    try {
      _memoryCache[_kTutorialVideosKey] = videos;
      final prefs = await SharedPreferences.getInstance();
      final jsonList = videos.map((v) => v.toJson()).toList();
      await prefs.setString(_kTutorialVideosKey, jsonEncode(jsonList));
    } catch (e) {
      debugPrint('VideoCacheService: Failed to cache tutorial videos: $e');
    }
  }

  Future<List<VideoModel>> getCachedTutorialVideos() async {
    if (_memoryCache.containsKey(_kTutorialVideosKey)) {
      return _memoryCache[_kTutorialVideosKey]!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kTutorialVideosKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final list = decoded
            .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
            .toList();
        _memoryCache[_kTutorialVideosKey] = list;
        return list;
      }
    } catch (e) {
      debugPrint('VideoCacheService: Failed to load cached tutorials: $e');
    }
    return [];
  }

  Future<void> cacheSubjectVideos(
    int grade,
    String subject,
    List<VideoModel> videos,
  ) async {
    final key =
        '$_kSubjectVideosPrefix${grade}_${subject.toLowerCase().replaceAll(' ', '_')}';
    try {
      _memoryCache[key] = videos;
      final prefs = await SharedPreferences.getInstance();
      final jsonList = videos.map((v) => v.toJson()).toList();
      await prefs.setString(key, jsonEncode(jsonList));
    } catch (e) {
      debugPrint('VideoCacheService: Failed to cache subject videos: $e');
    }
  }

  Future<List<VideoModel>> getCachedSubjectVideos(
    int grade,
    String subject,
  ) async {
    final key =
        '$_kSubjectVideosPrefix${grade}_${subject.toLowerCase().replaceAll(' ', '_')}';
    if (_memoryCache.containsKey(key)) {
      return _memoryCache[key]!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final list = decoded
            .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
            .toList();
        _memoryCache[key] = list;
        return list;
      }
    } catch (e) {
      debugPrint('VideoCacheService: Failed to load cached subject videos: $e');
    }
    return [];
  }

  Future<void> cacheGradeVideos(int grade, List<VideoModel> videos) async {
    final key = '$_kGradeVideosPrefix$grade';
    try {
      _memoryCache[key] = videos;
      final prefs = await SharedPreferences.getInstance();
      final jsonList = videos.map((v) => v.toJson()).toList();
      await prefs.setString(key, jsonEncode(jsonList));
    } catch (e) {
      debugPrint('VideoCacheService: Failed to cache grade videos: $e');
    }
  }

  Future<List<VideoModel>> getCachedGradeVideos(int grade) async {
    final key = '$_kGradeVideosPrefix$grade';
    if (_memoryCache.containsKey(key)) {
      return _memoryCache[key]!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final list = decoded
            .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
            .toList();
        _memoryCache[key] = list;
        return list;
      }
    } catch (e) {
      debugPrint('VideoCacheService: Failed to load cached grade videos: $e');
    }
    return [];
  }
}
