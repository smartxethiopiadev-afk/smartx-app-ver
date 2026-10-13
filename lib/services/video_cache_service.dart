import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/video_model.dart';

/// High-Performance Local Cache Layer for Course, Unit & Tutorial Videos
/// Ensures instant zero-latency loading upon mobile application start
class VideoCacheService {
  static final VideoCacheService _instance = VideoCacheService._internal();
  factory VideoCacheService() => _instance;
  VideoCacheService._internal();

  static const String _kTutorialVideosKey = 'cached_tutorial_videos_v2';
  static const String _kGradeVideosPrefix = 'cached_videos_g';
  static const String _kSubjectVideosPrefix = 'cached_subject_videos_';

  // In-memory memory-tier fast cache
  final Map<String, List<VideoModel>> _memoryCache = {};

  /// Cache tutorial & how-to-start videos locally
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

  /// Retrieve cached tutorial & how-to-start videos
  Future<List<VideoModel>> getCachedTutorialVideos() async {
    if (_memoryCache.containsKey(_kTutorialVideosKey)) {
      return _memoryCache[_kTutorialVideosKey]!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kTutorialVideosKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final list = decoded.map((item) => VideoModel.fromJson(item as Map<String, dynamic>)).toList();
        _memoryCache[_kTutorialVideosKey] = list;
        return list;
      }
    } catch (e) {
      debugPrint('VideoCacheService: Failed to load cached tutorials: $e');
    }
    return [];
  }

  /// Cache videos for a specific grade & subject
  Future<void> cacheSubjectVideos(int grade, String subject, List<VideoModel> videos) async {
    final key = '$_kSubjectVideosPrefix${grade}_${subject.toLowerCase().replaceAll(' ', '_')}';
    try {
      _memoryCache[key] = videos;
      final prefs = await SharedPreferences.getInstance();
      final jsonList = videos.map((v) => v.toJson()).toList();
      await prefs.setString(key, jsonEncode(jsonList));
    } catch (e) {
      debugPrint('VideoCacheService: Failed to cache subject videos: $e');
    }
  }

  /// Retrieve cached videos for a specific grade & subject
  Future<List<VideoModel>> getCachedSubjectVideos(int grade, String subject) async {
    final key = '$_kSubjectVideosPrefix${grade}_${subject.toLowerCase().replaceAll(' ', '_')}';
    if (_memoryCache.containsKey(key)) {
      return _memoryCache[key]!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final list = decoded.map((item) => VideoModel.fromJson(item as Map<String, dynamic>)).toList();
        _memoryCache[key] = list;
        return list;
      }
    } catch (e) {
      debugPrint('VideoCacheService: Failed to load cached subject videos: $e');
    }
    return [];
  }

  /// Cache all videos for a given grade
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

  /// Retrieve cached videos for a given grade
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
        final list = decoded.map((item) => VideoModel.fromJson(item as Map<String, dynamic>)).toList();
        _memoryCache[key] = list;
        return list;
      }
    } catch (e) {
      debugPrint('VideoCacheService: Failed to load cached grade videos: $e');
    }
    return [];
  }
}
