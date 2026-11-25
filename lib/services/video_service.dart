import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/video_model.dart';
import 'offline_manager.dart';

class VideoService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  /// Normalizes subject names for querying
  static String _normalizeSubject(String rawSubject) {
    final s = rawSubject.toLowerCase().trim();
    if (s.contains('math')) return 'Mathematics';
    if (s.contains('phys')) return 'Physics';
    if (s.contains('chem')) return 'Chemistry';
    if (s.contains('bio')) return 'Biology';
    if (s.contains('civ')) return 'Civics';
    if (s.contains('eng')) return 'English';
    if (s.contains('econ')) return 'Economics';
    if (s.contains('geog') || s.contains('geo')) return 'Geography';
    if (s.contains('hist')) return 'History';
    if (s.contains('agri') || s.contains('agr')) return 'Agriculture';
    if (s.contains('ict') || s.contains('it') || s.contains('info') || s.contains('comp')) {
      return 'ICT';
    }
    return rawSubject;
  }

  static const Duration _networkTimeout = Duration(seconds: 6);

  /// Fetches the latest onboarding & tutorial video strictly from the `videos` table.
  static Future<VideoModel> fetchAppTutorialVideo() async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (hasConn) {
      try {
        final vResp = await _supabase
            .from('videos')
            .select('*')
            .inFilter('video_type', ['how_to_start', 'motivation'])
            .eq('is_active', true)
            .order('order_index', ascending: true)
            .limit(1)
            .maybeSingle()
            .timeout(_networkTimeout);

        if (vResp != null) {
          return VideoModel.fromJson(vResp);
        }
      } catch (e) {
        debugPrint('[VideoService] videos tutorial query note: $e');
      }

      try {
        final vResp = await _supabase
            .from('videos')
            .select('*')
            .or('subject.ilike.%tutorial%,subject.ilike.%start%')
            .order('order_index', ascending: true)
            .limit(1)
            .maybeSingle()
            .timeout(_networkTimeout);

        if (vResp != null) {
          return VideoModel.fromJson(vResp);
        }
      } catch (e) {
        debugPrint('[VideoService] videos tutorial fallback note: $e');
      }
    }

    final cached = await OfflineManager.getCachedTutorialsList(videoType: 'how_to_start');
    if (cached.isNotEmpty) {
      return cached.first;
    }

    return VideoModel(
      id: 'app_overview_video',
      grade: 0,
      subject: 'Tutorial',
      unitNumber: 1,
      partNumber: 1,
      title: 'እንዴት እንደሚጀመር (በቅርቡ ይለቀቃል)',
      videoUrl: '',
      storagePath: '',
      customThumbnailUrl: '',
      durationText: 'Coming Soon',
      orderIndex: 0,
    );
  }

  /// Fetches tutorial and motivation videos strictly from `videos` table (or offline cache).
  static Future<List<VideoModel>> fetchTutorialVideosList({String? videoType}) async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (hasConn) {
      try {
        var vQuery = _supabase
            .from('videos')
            .select('*')
            .eq('is_active', true);

        if (videoType == 'motivation') {
          vQuery = vQuery.eq('video_type', 'motivation');
        } else if (videoType == 'how_to_start') {
          vQuery = vQuery.eq('video_type', 'how_to_start');
        } else {
          vQuery = vQuery.inFilter('video_type', ['how_to_start', 'motivation']);
        }

        final vResp = await vQuery
            .order('order_index', ascending: true)
            .timeout(_networkTimeout);

        if (vResp.isNotEmpty) {
          final list = (vResp as List<dynamic>)
              .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
              .toList();
          OfflineManager.cacheTutorialsList(list);
          return list;
        }
      } catch (e) {
        debugPrint('[VideoService] videos tutorial query note: $e');
      }
    }

    final cached = await OfflineManager.getCachedTutorialsList(videoType: videoType);
    if (cached.isNotEmpty) {
      return cached;
    }

    final offlineVideos = await OfflineManager.getOfflineVideos();
    if (offlineVideos.isNotEmpty) {
      if (videoType != null && videoType.isNotEmpty && videoType.toLowerCase() != 'all') {
        return offlineVideos.where((v) {
          if (videoType == 'motivation') return v.isMotivation;
          if (videoType == 'how_to_start') return v.isHowToStart;
          return v.videoType.toLowerCase() == videoType.toLowerCase();
        }).toList();
      }
      return offlineVideos;
    }

    return [];
  }

  /// Fetches featured playable videos for the Home screen full-screen video section.
  static Future<List<VideoModel>> fetchFeaturedHomeVideos({int? grade}) async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    final offlineVideos = await OfflineManager.getOfflineVideos();

    if (hasConn) {
      try {
        var query = _supabase
            .from('videos')
            .select('*')
            .eq('is_active', true)
            .inFilter('video_type', ['curriculum', 'how_to_start', 'motivation']);

        if (grade != null && [9, 10, 11, 12].contains(grade)) {
          query = query.inFilter('grade', [0, grade]);
        }

        final resp = await query
            .order('order_index', ascending: true)
            .limit(12)
            .timeout(_networkTimeout);

        if (resp.isNotEmpty) {
          final list = (resp as List<dynamic>)
              .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
              .where((v) => v.hasDirectStream)
              .toList();
          if (list.isNotEmpty) {
            return list;
          }
        }
      } catch (e) {
        debugPrint('[VideoService] fetchFeaturedHomeVideos notice: $e');
      }
    }

    final cachedTutorials = await OfflineManager.getCachedTutorialsList();
    final combinedOffline = [
      ...offlineVideos,
      ...cachedTutorials.where((t) => t.hasDirectStream),
    ];
    return combinedOffline.where((v) => v.hasDirectStream).take(10).toList();
  }

  static Future<List<VideoModel>> getHowToStartVideos() async {
    return fetchTutorialVideosList(videoType: 'how_to_start');
  }

  static Future<List<VideoModel>> getMotivationVideos() async {
    return fetchTutorialVideosList(videoType: 'motivation');
  }

  static List<String> getSubjectsForGrade(int grade) {
    switch (grade) {
      case 9:
      case 10:
        return ['Mathematics', 'Physics', 'Chemistry', 'Biology', 'Civics', 'English', 'Geography', 'History', 'ICT'];
      case 11:
      case 12:
      default:
        return ['Mathematics', 'Physics', 'Chemistry', 'Biology', 'Agriculture', 'Economics', 'English', 'Geography', 'History', 'ICT'];
    }
  }

  /// Fetches subject cover banners from the `videos` table for the 16:9 Subject Cover Page.
  static Future<Map<String, String>> fetchSubjectCoverUrls({required int grade}) async {
    final Map<String, String> covers = {};
    for (final s in getSubjectsForGrade(grade)) {
      covers[s] = '';
    }

    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (hasConn) {
      try {
        final response = await _supabase
            .from('videos')
            .select('subject, cover_image_url, thumbnail_url, play_link, video_url, youtube_video_id')
            .eq('grade', grade)
            .order('order_index', ascending: true)
            .timeout(_networkTimeout);

        if (response.isNotEmpty) {
          for (final row in (response as List<dynamic>)) {
            final map = row as Map<String, dynamic>;
            final rawSubj = map['subject']?.toString() ?? '';
            if (rawSubj.isEmpty) continue;
            final normSubj = _normalizeSubject(rawSubj);
            String coverUrl =
                VideoModel.resolveThumbnailUrl(map['thumbnail_url']) ??
                    VideoModel.resolveThumbnailUrl(map['cover_image_url']) ??
                    '';
            if (coverUrl.trim().isEmpty || coverUrl.trim() == 'null') {
              final yid = (map['youtube_video_id']?.toString().trim().isNotEmpty ?? false)
                  ? map['youtube_video_id'].toString().trim()
                  : VideoModel.extractYoutubeIdFromUrl(
                      map['play_link']?.toString() ?? map['video_url']?.toString(),
                    );
              if (yid.isNotEmpty) {
                coverUrl = 'https://img.youtube.com/vi/$yid/hqdefault.jpg';
              }
            }
            if (coverUrl.isNotEmpty && coverUrl != 'null') {
              covers[normSubj] = coverUrl;
            }
          }
          await OfflineManager.cacheSubjectCovers(grade, covers);
        }
      } catch (e) {
        debugPrint('[VideoService] fetchSubjectCoverUrls notice: $e');
      }
    }

    final cached = await OfflineManager.getCachedSubjectCovers(grade);
    for (final entry in cached.entries) {
      if (entry.value.isNotEmpty && (covers[entry.key] == null || covers[entry.key]!.isEmpty)) {
        covers[entry.key] = entry.value;
      }
    }

    return covers;
  }

  /// Fetches curriculum video lessons strictly from `videos` table or offline downloads.
  static Future<List<VideoModel>> fetchVideos({
    required int grade,
    String? subject,
    int? unit,
    int? part,
  }) async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    final offlineVideos = await OfflineManager.getOfflineVideos();

    if (hasConn) {
      try {
        var query = _supabase
            .from('videos')
            .select('*')
            .eq('grade', grade)
            .eq('video_type', 'curriculum');

        if (subject != null && subject.trim().isNotEmpty && subject.toLowerCase() != 'all') {
          final normSubject = _normalizeSubject(subject);
          query = query.ilike('subject', '%$normSubject%');
        }

        if (unit != null && unit > 0) {
          query = query.eq('unit_number', unit);
        }

        if (part != null && part > 0) {
          query = query.eq('part_number', part);
        }

        final response = await query
            .order('order_index', ascending: true)
            .timeout(_networkTimeout);

        if (response.isNotEmpty) {
          final dbVideos = (response as List<dynamic>)
              .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
              .toList();

          return dbVideos.map((v) {
            final matching = offlineVideos.where((o) => o.id == v.id).firstOrNull;
            if (matching != null) {
              return v.copyWith(
                localFilePath: matching.localFilePath ?? v.localFilePath,
                localThumbnailPath: matching.localThumbnailPath ?? v.localThumbnailPath,
                fileSize: matching.fileSize ?? v.fileSize,
              );
            }
            return v;
          }).toList();
        }
      } catch (e) {
        debugPrint('[VideoService] Database fetch notice: $e');
      }
    }

    final matchingOffline = offlineVideos.where((v) {
      if (v.grade != grade) return false;
      if (subject != null && subject.trim().isNotEmpty && subject.toLowerCase() != 'all') {
        if (_normalizeSubject(v.subject) != _normalizeSubject(subject)) return false;
      }
      if (unit != null && unit > 0 && v.unitNumber != unit) return false;
      if (part != null && part > 0 && v.partNumber != part) return false;
      return true;
    }).toList();

    return matchingOffline;
  }

  static List<VideoModel> getCurriculumFallbackVideos({
    required int grade,
    String? subject,
    int? unit,
    int? part,
  }) {
    return [];
  }

  static Future<VideoModel> downloadVideo({
    required VideoModel video,
    Function(double progress, int bytesReceived, int totalBytes)? onProgress,
  }) {
    return OfflineManager.downloadAndSaveVideo(
      video,
      onProgress: onProgress,
    );
  }

  static Future<void> deleteDownloadedVideo(VideoModel video) {
    return OfflineManager.removeOfflineVideo(video.id);
  }
}
