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
      title: 'Smart Learn Ethiopian - የመተግበሪያ አጠቃቀም መመሪያ',
      videoUrl: null,
      storagePath: null,
      customThumbnailUrl: '',
      durationText: '5 mins',
      orderIndex: 0,
    );
  }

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
            .maybeSingle();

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
            .maybeSingle();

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
        final resp = await query.order('order_index', ascending: true);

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
          final resp = await _supabase.from('app_tutorials').select('*').order('id', ascending: true);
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
        final vResp = await vQuery.order('order_index', ascending: true);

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
        return ['Mathematics', 'Physics', 'Chemistry', 'Biology', 'Civics', 'English'];
      case 11:
      case 12:
      default:
        return ['Mathematics', 'Physics', 'Chemistry', 'Biology', 'Agriculture', 'Civics'];
    }
  }

  /// Fetches video lessons from database. Returns curriculum lessons if database has no entries.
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

        final response = await query.order('order_index', ascending: true);

        if (response.isNotEmpty) {
          final dbVideos = (response as List<dynamic>)
              .map((item) => VideoModel.fromJson(item as Map<String, dynamic>))
              .toList();

          // Sync with any local offline downloads
          return dbVideos.map((v) {
            final matching = offlineVideos.where((o) => o.id == v.id).firstOrNull;
            if (matching != null && matching.localFilePath != null) {
              return v.copyWith(
                localFilePath: matching.localFilePath,
                fileSize: matching.fileSize,
              );
            }
            return v;
          }).toList();
        }
      } catch (e) {
        debugPrint('[VideoService] Database fetch notice: $e');
      }
    }

    // If offline or DB has no rows for this grade/subject yet, provide curriculum-aligned lessons
    final fallbackList = getCurriculumFallbackVideos(
      grade: grade,
      subject: subject,
      unit: unit,
      part: part,
    );

    // Merge any offline downloaded state
    return fallbackList.map((v) {
      final matching = offlineVideos.where((o) => o.id == v.id).firstOrNull;
      if (matching != null && matching.localFilePath != null) {
        return v.copyWith(
          localFilePath: matching.localFilePath,
          fileSize: matching.fileSize,
        );
      }
      return v;
    }).toList();
  }

  /// Curriculum lesson videos with multiple units and multiple videos per unit
  static List<VideoModel> getCurriculumFallbackVideos({
    required int grade,
    String? subject,
    int? unit,
    int? part,
  }) {
    final List<String> subjects = (subject != null && subject != 'All')
        ? [_normalizeSubject(subject)]
        : getSubjectsForGrade(grade);

    final List<VideoModel> results = [];

    final Map<String, List<Map<String, String>>> subjectLessons = {
      'Mathematics': [
        {'title': 'Further on Sets & Venn Diagrams', 'dur': '18:40', 'yt': 'PkZNo7MFNFg'},
        {'title': 'Cartesian Product and Binary Relations', 'dur': '22:15', 'yt': '2e_76B7k2yM'},
        {'title': 'Set Operations & Solved Practice', 'dur': '15:10', 'yt': 'PkZNo7MFNFg'},
        {'title': 'The Real Number System & Radicals', 'dur': '19:30', 'yt': '2e_76B7k2yM'},
        {'title': 'Laws of Exponents & Scientific Form', 'dur': '16:45', 'yt': 'PkZNo7MFNFg'},
        {'title': 'Solving Linear & Quadratic Equations', 'dur': '24:00', 'yt': '2e_76B7k2yM'},
      ],
      'Chemistry': [
        {'title': 'Structure of the Atom & Subatomic Particles', 'dur': '20:15', 'yt': 'PkZNo7MFNFg'},
        {'title': 'Atomic Models & Electron Configuration', 'dur': '23:40', 'yt': '2e_76B7k2yM'},
        {'title': 'Periodic Trends: Electronegativity & Ionization', 'dur': '17:50', 'yt': 'PkZNo7MFNFg'},
        {'title': 'Chemical Bonding: Ionic & Covalent Molecules', 'dur': '25:10', 'yt': '2e_76B7k2yM'},
        {'title': 'Stoichiometry & Mole Calculations', 'dur': '21:30', 'yt': 'PkZNo7MFNFg'},
      ],
      'Physics': [
        {'title': 'Vectors in Two Dimensions & Components', 'dur': '19:20', 'yt': '2e_76B7k2yM'},
        {'title': 'Vector Addition, Subtraction & Dot Product', 'dur': '22:45', 'yt': 'PkZNo7MFNFg'},
        {'title': 'Uniform Acceleration & Equations of Motion', 'dur': '26:10', 'yt': '2e_76B7k2yM'},
        {'title': 'Newton Laws of Motion & Friction Forces', 'dur': '21:05', 'yt': 'PkZNo7MFNFg'},
        {'title': 'Work, Energy, and Power Conservation', 'dur': '18:55', 'yt': '2e_76B7k2yM'},
      ],
      'Biology': [
        {'title': 'Cell Biology: Organelles & Microscope Theory', 'dur': '16:40', 'yt': 'PkZNo7MFNFg'},
        {'title': 'Cell Division: Mitosis & Meiosis Comparison', 'dur': '22:15', 'yt': '2e_76B7k2yM'},
        {'title': 'Human Physiology: Digestive & Circulatory System', 'dur': '24:30', 'yt': 'PkZNo7MFNFg'},
        {'title': 'Genetics & Mendelian Inheritance Principles', 'dur': '19:50', 'yt': '2e_76B7k2yM'},
      ],
      'Civics': [
        {'title': 'Building Democratic Systems in Ethiopia', 'dur': '14:20', 'yt': '2e_76B7k2yM'},
        {'title': 'Rule of Law, Constitutionalism & Human Rights', 'dur': '18:10', 'yt': 'PkZNo7MFNFg'},
        {'title': 'Patriotism, Civic Duties & Community Progress', 'dur': '15:35', 'yt': '2e_76B7k2yM'},
      ],
      'English': [
        {'title': 'Advanced Grammar: Tenses & Active vs Passive', 'dur': '17:15', 'yt': 'PkZNo7MFNFg'},
        {'title': 'Reading Comprehension Strategies & Vocabulary', 'dur': '21:00', 'yt': '2e_76B7k2yM'},
        {'title': 'Academic Essay & Formal Writing Mastery', 'dur': '19:40', 'yt': 'PkZNo7MFNFg'},
      ],
      'Agriculture': [
        {'title': 'Ethiopian Agricultural Systems & Soil Types', 'dur': '18:30', 'yt': 'PkZNo7MFNFg'},
        {'title': 'Crop Production Technologies & Irrigation', 'dur': '20:45', 'yt': '2e_76B7k2yM'},
        {'title': 'Animal Husbandry & Sustainable Practices', 'dur': '16:50', 'yt': 'PkZNo7MFNFg'},
      ],
      'Economics': [
        {'title': 'Theory of Consumer Choice & Demand Elasticity', 'dur': '21:30', 'yt': '2e_76B7k2yM'},
        {'title': 'Market Structures: Perfect Competition vs Monopoly', 'dur': '24:15', 'yt': 'PkZNo7MFNFg'},
        {'title': 'National Income Accounting (GDP & GNP Models)', 'dur': '19:40', 'yt': '2e_76B7k2yM'},
      ],
    };

    int orderCounter = 1;

    for (final s in subjects) {
      final lessons = subjectLessons[s] ?? subjectLessons['Mathematics']!;
      final int maxUnits = (unit != null && unit > 0) ? unit : 4;
      final int startUnit = (unit != null && unit > 0) ? unit : 1;

      for (int u = startUnit; u <= maxUnits; u++) {
        // Multiple videos per unit: Part 1, Part 2, Part 3
        const int partsCount = 3;
        for (int p = 1; p <= partsCount; p++) {
          if (part != null && part > 0 && part != p) continue;

          final lessonIndex = ((u - 1) * partsCount + (p - 1)) % lessons.length;
          final lessonInfo = lessons[lessonIndex];

          final videoId = 'vid_g${grade}_${s.toLowerCase()}_u${u}_p$p';
          final titlePrefix = 'Unit $u Part $p:';
          final fullTitle = '$titlePrefix ${lessonInfo['title']}';

          results.add(
            VideoModel(
              id: videoId,
              grade: grade,
              subject: s,
              unitNumber: u,
              partNumber: p,
              title: fullTitle,
              videoUrl: null,
              youtubeVideoId: '',
              durationText: lessonInfo['dur'] ?? '18 mins',
              orderIndex: orderCounter++,
              videoType: 'lesson',
            ),
          );
        }
      }
    }

    return results;
  }
}
