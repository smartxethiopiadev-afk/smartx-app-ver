import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/video_model.dart';
import 'content_support_service.dart';
import 'offline_manager.dart';
import 'supabase_failover_service.dart';

class VideoService {
  static SupabaseClient get _supabase => SupabaseFailoverService.client;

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
    if (s.contains('ict') ||
        s.contains('it') ||
        s.contains('info') ||
        s.contains('comp')) {
      return 'ICT';
    }
    return rawSubject;
  }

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

  static Future<VideoModel> fetchAppTutorialVideo() async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (hasConn) {
      try {
        final resp = await _supabase
            .from('learning_contents')
            .select('*')
            .inFilter(
                'content_type', ['how_to_start', 'motivation', 'app_tutorial'])
            .eq('is_active', true)
            .order('order_index', ascending: true)
            .limit(1)
            .maybeSingle()
            .timeout(_networkTimeout);

        if (resp != null) {
          return VideoModel.fromJson(resp);
        }
      } catch (e) {
        debugPrint('[VideoService] learning_contents tutorial fetch note: $e');
      }

      try {
        final vResp = await _supabase
            .from('learning_contents')
            .select('*')
            .eq('content_type', 'video')
            .ilike('subject', '%tutorial%')
            .order('order_index', ascending: true)
            .limit(1)
            .maybeSingle()
            .timeout(_networkTimeout);

        if (vResp != null) {
          return VideoModel.fromJson(vResp);
        }
      } catch (e) {
        debugPrint(
            '[VideoService] learning_contents video tutorial query note: $e');
      }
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

  static Future<Map<String, dynamic>> fetchPricePlanInfo() async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (hasConn) {
      try {
        final resp = await _supabase
            .from('learning_contents')
            .select('*')
            .inFilter(
                'content_type', ['price_plan', 'how_to_start', 'app_tutorial'])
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
    }

    return {
      'html': '',
      'bank_info': '',
      'telegram_url': '',
    };
  }
  
  
  static Future<List<VideoModel>> fetchTutorialVideosList(
      {String? videoType}) async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    final bool isFiltered = videoType != null &&
        videoType.isNotEmpty &&
        videoType.toLowerCase() != 'all';

    List<VideoModel> filterByType(List<VideoModel> list) {
      if (!isFiltered) return list;
      final normalized = videoType.toLowerCase().trim();
      return list.where((v) {
        if (normalized == 'motivation') return v.isMotivation;
        if (normalized == 'how_to_start') return v.isHowToStart;
        return v.videoType.toLowerCase() == normalized;
      }).toList();
    }

    if (hasConn) {
      try {
        final resp = await _supabase
            .from('learning_contents')
            .select('*')
            .or(
              'content_type.in.(how_to_start,motivation,app_tutorial),'
              'video_type.in.(how_to_start,motivation,app_tutorial)',
            )
            .eq('is_active', true)
            .order('order_index', ascending: true)
            .limit(200)
            .timeout(_networkTimeout);

        if (resp.isNotEmpty) {
          final list = (resp as List<dynamic>)
              .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
              .toList();
          await OfflineManager.cacheTutorialsList(list);
          return filterByType(list);
        }
      } catch (e) {
        debugPrint('[VideoService] learning_contents tutorial query note: $e');
      }
    }

    final cached =
        await OfflineManager.getCachedTutorialsList(videoType: videoType);
    if (cached.isNotEmpty) {
      return cached;
    }

    final offlineVideos = await OfflineManager.getOfflineVideos();
    if (offlineVideos.isNotEmpty) {
      // Downloaded grade lessons do not belong in the guides list.
      return filterByType(offlineVideos.where((v) => v.grade <= 0).toList());
    }

    return [];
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
        return [
          'Mathematics',
          'Physics',
          'Chemistry',
          'Biology',
          'Civics',
          'English',
          'Geography',
          'History',
          'ICT'
        ];
      case 11:
      case 12:
      default:
        return [
          'Mathematics',
          'Physics',
          'Chemistry',
          'Biology',
          'Agriculture',
          'Economics',
          'English',
          'Geography',
          'History',
          'ICT'
        ];
    }
  }

  static Future<Map<String, String>> fetchSubjectCoverUrls(
      {required int grade}) async {
    final Map<String, String> covers = {};
    for (final s in getSubjectsForGrade(grade)) {
      covers[s] = '';
    }

    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (hasConn) {
      try {
        final response = await _supabase
            .from('learning_contents')
            .select(
                'subject, cover_image_url, thumbnail_url, play_link, video_url, youtube_video_id')
            .eq('content_type', 'video')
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
              final yid =
                  (map['youtube_video_id']?.toString().trim().isNotEmpty ??
                          false)
                      ? map['youtube_video_id'].toString().trim()
                      : VideoModel.extractYoutubeIdFromUrl(
                          map['play_link']?.toString() ??
                              map['video_url']?.toString(),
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
      if (entry.value.isNotEmpty &&
          (covers[entry.key] == null || covers[entry.key]!.isEmpty)) {
        covers[entry.key] = entry.value;
      }
    }

    return covers;
  }

  /// Fetches video lessons (warming `ContentLinkCache` for the grade too).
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
        // Keep the offline link copy updated without delaying the videos.
        unawaited(ContentLinkCache.getRowsForGrade(grade));

        var query = _supabase
            .from('learning_contents')
            .select('*')
            .eq('content_type', 'video')
            .eq('grade', grade);

        if (subject != null &&
            subject.trim().isNotEmpty &&
            subject.toLowerCase() != 'all') {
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

          return dbVideos.where((v) => v.grade > 0).map((v) {
            final matching =
                offlineVideos.where((o) => o.id == v.id).firstOrNull;
            if (matching != null) {
              return v.copyWith(
                localFilePath: matching.localFilePath ?? v.localFilePath,
                localThumbnailPath:
                    matching.localThumbnailPath ?? v.localThumbnailPath,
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

    return offlineVideos.where((v) {
      if (v.grade != grade) return false;
      if (subject != null &&
          subject.trim().isNotEmpty &&
          subject.toLowerCase() != 'all') {
        if (_normalizeSubject(v.subject) != _normalizeSubject(subject)) {
          return false;
        }
      }
      if (unit != null && unit > 0 && v.unitNumber != unit) return false;
      if (part != null && part > 0 && v.partNumber != part) return false;
      return true;
    }).toList();
  }

  /// The newest database row of one video, keeping the downloaded file.
  /// Returns [video] unchanged offline or when the request fails.
  static Future<VideoModel> fetchFreshVideo(VideoModel video) async {
    if (!await OfflineManager.isNetworkAvailable()) return video;
    try {
      final row = await _supabase
          .from('learning_contents')
          .select('*')
          .eq('id', video.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 6));
      if (row == null) return video;
      return VideoModel.fromJson(row).copyWith(
        localFilePath: video.localFilePath,
        localThumbnailPath: video.localThumbnailPath,
        fileSize: video.fileSize,
      );
    } catch (e) {
      debugPrint('[VideoService] fetchFreshVideo notice: $e');
      return video;
    }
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


