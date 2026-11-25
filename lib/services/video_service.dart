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

  /// App Overview Tutorial Video (Default stream fallback if database has no entry yet)
  static VideoModel getAppOverviewVideo() {
    return VideoModel(
      id: 'app_overview_video',
      grade: 0,
      subject: 'Tutorial',
      unitNumber: 1,
      partNumber: 1,
      title: 'Ethio Concept Center - የመተግበሪያ አጠቃቀም መመሪያ',
      videoUrl: null,
      storagePath: null,
      customThumbnailUrl: '',
      durationText: '5 mins',
      orderIndex: 0,
    );
  }

  static const Duration _networkTimeout = Duration(seconds: 6);

  /// Fetches the latest onboarding & tutorial video strictly from Supabase database.
  /// Checks `app_tutorials` or `videos` table.
  static Future<VideoModel> fetchAppTutorialVideo() async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (hasConn) {
      try {
        final resp = await _supabase
            .from('app_tutorials')
            .select('*')
            .order('id', ascending: false)
            .limit(1)
            .maybeSingle()
            .timeout(_networkTimeout);

        if (resp != null) {
          return VideoModel.fromJson(resp);
        }
      } catch (e) {
        debugPrint('[VideoService] app_tutorials table fetch note: $e');
      }

      try {
        final vResp = await _supabase
            .from('videos')
            .select('*')
            .ilike('subject', '%tutorial%')
            .order('order_index', ascending: true)
            .limit(1)
            .maybeSingle()
            .timeout(_networkTimeout);

        if (vResp != null) {
          return VideoModel.fromJson(vResp);
        }
      } catch (e) {
        debugPrint('[VideoService] videos table tutorial query note: $e');
      }
    }

    // If not found in the database, return a model with empty videoUrl so the UI displays "Coming Soon" screen!
    return VideoModel(
      id: 'app_overview_video',
      grade: 0,
      subject: 'Tutorial',
      unitNumber: 1,
      partNumber: 1,
      title: 'እንዴት እንደሚጀመር (በቅርቡ ይለቀቃል)',
      videoUrl: '', // Empty means coming soon!
      storagePath: '',
      customThumbnailUrl: '',
      durationText: 'Coming Soon',
      orderIndex: 0,
    );
  }

  /// Fetches price plan info and payment details directly from `app_tutorials` table.
  /// Looks for the row with `price_plan_html` or the primary tutorial row.
  static Future<Map<String, dynamic>> fetchPricePlanInfo() async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (hasConn) {
      try {
        final resp = await _supabase
            .from('app_tutorials')
            .select('*')
            .not('price_plan_html', 'is', null)
            .limit(1)
            .maybeSingle()
            .timeout(_networkTimeout);

        if (resp != null) {
          return {
            'html': resp['price_plan_html']?.toString() ?? '',
            'bank_info': resp['bank_account_info']?.toString() ?? '',
            'telegram_url': resp['telegram_admin_url']?.toString() ?? '',
          };
        }
      } catch (e) {
        debugPrint('[VideoService] fetchPricePlanInfo specific query: $e');
      }

      // Try general first tutorial row
      try {
        final resp = await _supabase
            .from('app_tutorials')
            .select('*')
            .limit(1)
            .maybeSingle()
            .timeout(_networkTimeout);

        if (resp != null) {
          return {
            'html': resp['price_plan_html']?.toString() ?? '',
            'bank_info': resp['bank_account_info']?.toString() ?? '',
            'telegram_url': resp['telegram_admin_url']?.toString() ?? '',
          };
        }
      } catch (e) {
        debugPrint('[VideoService] fetchPricePlanInfo fallback query: $e');
      }
    }

    return {
      'html': '',
      'bank_info': '',
      'telegram_url': '',
    };
  }

  /// Fetches list of tutorial and motivation videos from database (`app_tutorials`).
  /// Supports filtering by `videoType` ('how_to_start', 'motivation', or null for all).
  static Future<List<VideoModel>> fetchTutorialVideosList({String? videoType}) async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (hasConn) {
      try {
        var query = _supabase.from('app_tutorials').select('*');
        if (videoType != null && videoType.isNotEmpty && videoType.toLowerCase() != 'all') {
          query = query.eq('video_type', videoType);
        }
        final resp = await query
            .order('order_index', ascending: true)
            .timeout(_networkTimeout);

        if (resp.isNotEmpty) {
          final list = (resp as List<dynamic>)
              .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
              .toList();
          // Cache to local storage for instant offline viewing
          OfflineManager.cacheTutorialsList(list);
          return list;
        }
      } catch (e) {
        debugPrint('[VideoService] app_tutorials query note: $e');
        // If column query failed, try basic select and filter locally
        try {
          final resp = await _supabase
              .from('app_tutorials')
              .select('*')
              .order('id', ascending: true)
              .timeout(_networkTimeout);
          if (resp.isNotEmpty) {
            final list = (resp as List<dynamic>)
                .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
                .toList();
            OfflineManager.cacheTutorialsList(list);
            if (videoType != null && videoType.isNotEmpty && videoType.toLowerCase() != 'all') {
              return list.where((v) {
                if (videoType == 'motivation') return v.isMotivation;
                if (videoType == 'how_to_start') return v.isHowToStart;
                return v.videoType.toLowerCase() == videoType.toLowerCase();
              }).toList();
            }
            return list;
          }
        } catch (_) {}
      }

      // Fallback to videos table where subject or title contains tutorial or motivation
      try {
        var vQuery = _supabase.from('videos').select('*');
        if (videoType == 'motivation') {
          vQuery = vQuery.or('subject.ilike.%motivation%,title.ilike.%motivation%');
        } else if (videoType == 'how_to_start') {
          vQuery = vQuery.or('subject.ilike.%tutorial%,subject.ilike.%start%,title.ilike.%start%');
        } else {
          vQuery = vQuery.or('subject.ilike.%tutorial%,subject.ilike.%motivation%');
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

    // When offline or on query failure, retrieve cached tutorials seamlessly
    final cached = await OfflineManager.getCachedTutorialsList(videoType: videoType);
    if (cached.isNotEmpty) {
      return cached;
    }

    // Secondary fallback: check downloaded offline videos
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

  /// Strictly fetches How to Start tutorials (3-5 items)
  static Future<List<VideoModel>> getHowToStartVideos() async {
    return fetchTutorialVideosList(videoType: 'how_to_start');
  }

  /// Strictly fetches Motivation videos (3-5 items)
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

  /// Fetches subject cover banners from the `videos` table (`cover_image_url`) for the 16:9 Subject Cover Page.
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
          // Catch and persist cover images in local cache once online, displaying offline at any time!
          await OfflineManager.cacheSubjectCovers(grade, covers);
        }
      } catch (e) {
        debugPrint('[VideoService] fetchSubjectCoverUrls notice: $e');
      }
    }

    // When offline or if online fetch didn't return some covers, read from cached covers
    final cached = await OfflineManager.getCachedSubjectCovers(grade);
    for (final entry in cached.entries) {
      if (entry.value.isNotEmpty && (covers[entry.key] == null || covers[entry.key]!.isEmpty)) {
        covers[entry.key] = entry.value;
      }
    }

    return covers;
  }

  /// Fetches video lessons from database. Returns offline downloads if database is unreachable or empty.
  static Future<List<VideoModel>> fetchVideos({
    required int grade,
    String? subject,
    int? unit,
    int? part,
  }) async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    final offlineVideos = await OfflineManager.getOfflineVideos();

    if (hasConn) {
      // Query `videos` table strictly for academic grade curriculum lessons (Grade 9, 10, 11, 12)
      // This strictly separates Grade 9 from app tutorials.
      try {
        var query = _supabase.from('videos').select('*').eq('grade', grade);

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

          // Sync with any local offline downloads (both video file & local thumbnail)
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

    // If offline or DB has no rows, check if student has downloaded offline videos for this grade/subject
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

  /// Fallback videos helper - returns empty list so all video lessons are loaded strictly from the database
  static List<VideoModel> getCurriculumFallbackVideos({
    required int grade,
    String? subject,
    int? unit,
    int? part,
  }) {
    return [];
  }

  /// Downloads a video lesson and its 16:9 cover thumbnail for offline playback
  static Future<VideoModel> downloadVideo({
    required VideoModel video,
    Function(double progress, int bytesReceived, int totalBytes)? onProgress,
  }) {
    return OfflineManager.downloadAndSaveVideo(
      video,
      onProgress: onProgress,
    );
  }

  /// Deletes a downloaded offline video copy and its cached thumbnail
  static Future<void> deleteDownloadedVideo(VideoModel video) {
    return OfflineManager.removeOfflineVideo(video.id);
  }
}
