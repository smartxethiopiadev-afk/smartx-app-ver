import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores the student's own Like and Favorite marks for videos (on-device).
class VideoEngagementService {
  static const String _likeKey = 'ecc_video_likes_v1';
  static const String _favKey = 'ecc_video_favorites_v1';

  static final ValueNotifier<int> changes = ValueNotifier<int>(0);
  static Set<String> _likes = {};
  static Set<String> _favs = {};
  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _likes = _decode(prefs.getString(_likeKey));
      _favs = _decode(prefs.getString(_favKey));
    } catch (_) {}
    _loaded = true;
    changes.value++;
  }

  static Set<String> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      return (jsonDecode(raw) as List).map((e) => e.toString()).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static bool isLiked(String id) => _likes.contains(id);
  static bool isFavorite(String id) => _favs.contains(id);

  static Future<void> toggleLike(String id) async {
    await ensureLoaded();
    _likes.contains(id) ? _likes.remove(id) : _likes.add(id);
    await _save(_likeKey, _likes);
  }

  static Future<void> toggleFavorite(String id) async {
    await ensureLoaded();
    _favs.contains(id) ? _favs.remove(id) : _favs.add(id);
    await _save(_favKey, _favs);
  }

  static Future<void> _save(String key, Set<String> value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(value.toList()));
    } catch (_) {}
    changes.value++;
  }
}
