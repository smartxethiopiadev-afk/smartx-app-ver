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
            .maybeSingle();

        if (resp != null) {
          return {
            'html': resp['price_plan_html']?.toString() ?? '',
            'bank_info': resp['bank_account_info']?.toString() ?? '',
            'telegram_url': resp['telegram_admin_url']?.toString() ?? 'https://t.me/habtamuyifiru',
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
            .maybeSingle();

        if (resp != null) {
          return {
            'html': resp['price_plan_html']?.toString() ?? '',
            'bank_info': resp['bank_account_info']?.toString() ?? '',
            'telegram_url': resp['telegram_admin_url']?.toString() ?? 'https://t.me/habtamuyifiru',
          };
        }
      } catch (e) {
        debugPrint('[VideoService] fetchPricePlanInfo fallback query: $e');
      }
    }

    return {
      'html': '',
      'bank_info': 'CBE Bank: 1000297614234 (Habtamu Yifiru)\nTelebirr: 0900297614 (Habtamu Yifiru)\nAwash Bank: 01425112345600 (Habtamu Yifiru)',
      'telegram_url': 'https://t.me/habtamuyifiru',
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
            .select('subject, cover_image_url, thumbnail_url')
            .eq('grade', grade)
            .order('order_index', ascending: true);

        if (response.isNotEmpty) {
          for (final row in (response as List<dynamic>)) {
            final map = row as Map<String, dynamic>;
            final rawSubj = map['subject']?.toString() ?? '';
            if (rawSubj.isEmpty) continue;
            final normSubj = _normalizeSubject(rawSubj);
            final coverUrl = map['cover_image_url']?.toString() ??
                map['thumbnail_url']?.toString() ??
                '';
            if (coverUrl.isNotEmpty) {
              covers[normSubj] = coverUrl;
            }
          }
        }
      } catch (e) {
        debugPrint('[VideoService] fetchSubjectCoverUrls notice: $e');
      }
    }
    return covers;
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
        {
          'title': 'Further on Sets & Venn Diagrams',
          'dur': '18:40',
          'thumb': 'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Complete breakdown of set notation, subsets, union, intersection, symmetric difference, and Venn diagram word problems.'
        },
        {
          'title': 'Cartesian Product and Binary Relations',
          'dur': '22:15',
          'thumb': 'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Ordered pairs, domain, range, inverse relations, and graphing linear inequalities.'
        },
        {
          'title': 'Set Operations & Solved Matric Questions',
          'dur': '15:10',
          'thumb': 'https://images.unsplash.com/photo-1596495578065-6e0763fa1178?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Step-by-step solutions to past Ethiopian National Exam questions on sets and logic.'
        },
        {
          'title': 'The Real Number System & Radicals',
          'dur': '19:30',
          'thumb': 'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Rationalizing denominators, properties of exponents, scientific notation, and upper/lower bounds.'
        },
        {
          'title': 'Laws of Exponents & Logarithmic Functions',
          'dur': '16:45',
          'thumb': 'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Mastering exponential growth, mantissa, characteristic, and logarithmic equations.'
        },
        {
          'title': 'Solving Linear & Quadratic Equations',
          'dur': '24:00',
          'thumb': 'https://images.unsplash.com/photo-1596495578065-6e0763fa1178?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Factorization, completing the square, quadratic formula, and discriminant analysis.'
        },
      ],
      'Chemistry': [
        {
          'title': 'Structure of the Atom & Subatomic Particles',
          'dur': '20:15',
          'thumb': 'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Discovery of electrons, protons, neutrons, isotopes, and relative atomic mass calculations.'
        },
        {
          'title': 'Atomic Models & Electron Configuration',
          'dur': '23:40',
          'thumb': 'https://images.unsplash.com/photo-1603126857599-f6e157fa2fe6?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Bohr model, quantum mechanical numbers, Aufbau principle, Pauli exclusion, and Hund rule.'
        },
        {
          'title': 'Periodic Trends: Electronegativity & Ionization',
          'dur': '17:50',
          'thumb': 'https://images.unsplash.com/photo-1532187863486-abf9dbad1b69?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Periodic classification, atomic radius, ionization energy, electron affinity, and metallic character.'
        },
        {
          'title': 'Chemical Bonding: Ionic & Covalent Molecules',
          'dur': '25:10',
          'thumb': 'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Lewis structures, VSEPR molecular geometry, hybridization, and intermolecular forces.'
        },
        {
          'title': 'Stoichiometry & Mole Calculations',
          'dur': '21:30',
          'thumb': 'https://images.unsplash.com/photo-1603126857599-f6e157fa2fe6?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Balancing redox equations, limiting reagents, percentage yield, and molarity solutions.'
        },
      ],
      'Physics': [
        {
          'title': 'Vectors in Two Dimensions & Components',
          'dur': '19:20',
          'thumb': 'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Resolving vectors into perpendicular components, unit vectors, and graphical vector addition.'
        },
        {
          'title': 'Vector Addition, Scalar & Cross Product',
          'dur': '22:45',
          'thumb': 'https://images.unsplash.com/photo-1507413245164-6160d8298b31?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Dot product, cross product, angle between vectors, and physics exam problem applications.'
        },
        {
          'title': 'Uniform Acceleration & Equations of Motion',
          'dur': '26:10',
          'thumb': 'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Kinematics equations, displacement-time graphs, free fall, and projectile motion.'
        },
        {
          'title': 'Newton Laws of Motion & Friction Forces',
          'dur': '21:05',
          'thumb': 'https://images.unsplash.com/photo-1507413245164-6160d8298b31?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Free-body diagrams, static and kinetic friction, inclined planes, and tension systems.'
        },
        {
          'title': 'Work, Energy, and Power Conservation',
          'dur': '18:55',
          'thumb': 'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Work-energy theorem, elastic & inelastic collisions, and conservation of momentum.'
        },
      ],
      'Biology': [
        {
          'title': 'Cell Biology: Organelles & Microscope Theory',
          'dur': '16:40',
          'thumb': 'https://images.unsplash.com/photo-1530026405186-ed1f139313f8?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Prokaryotic vs eukaryotic cells, fluid mosaic membrane model, osmosis, and active transport.'
        },
        {
          'title': 'Cell Division: Mitosis & Meiosis Comparison',
          'dur': '22:15',
          'thumb': 'https://images.unsplash.com/photo-1576086213369-97a306d36557?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Stages of cell cycle, crossing over, genetic variation, and cellular respiration.'
        },
        {
          'title': 'Human Physiology: Digestive & Circulatory System',
          'dur': '24:30',
          'thumb': 'https://images.unsplash.com/photo-1530026405186-ed1f139313f8?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Enzymatic digestion, heart structure, blood vessels, and gas exchange in alveoli.'
        },
        {
          'title': 'Genetics & Mendelian Inheritance Principles',
          'dur': '19:50',
          'thumb': 'https://images.unsplash.com/photo-1576086213369-97a306d36557?w=1000&auto=format&fit=crop&q=85',
          'desc': 'DNA replication, protein synthesis, monohybrid & dihybrid crosses, and Punnett squares.'
        },
      ],
      'Civics': [
        {
          'title': 'Building Democratic Systems in Ethiopia',
          'dur': '14:20',
          'thumb': 'https://images.unsplash.com/photo-1450101499163-c8848c66ca85?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Principles of democracy, human rights, obligations of citizens, and state branches.'
        },
        {
          'title': 'Rule of Law, Constitutionalism & Human Rights',
          'dur': '18:10',
          'thumb': 'https://images.unsplash.com/photo-1450101499163-c8848c66ca85?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Supremacy of the constitution, equality, justice, and conflict resolution.'
        },
        {
          'title': 'Patriotism, Civic Duties & Community Progress',
          'dur': '15:35',
          'thumb': 'https://images.unsplash.com/photo-1450101499163-c8848c66ca85?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Modern patriotism, voluntarism, industriousness, and self-reliance.'
        },
      ],
      'English': [
        {
          'title': 'Advanced Grammar: Tenses & Active vs Passive',
          'dur': '17:15',
          'thumb': 'https://images.unsplash.com/photo-1456513080510-7bf3a84b82f8?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Conditional clauses, reported speech, modal verbs, and matric grammar traps.'
        },
        {
          'title': 'Reading Comprehension Strategies & Vocabulary',
          'dur': '21:00',
          'thumb': 'https://images.unsplash.com/photo-1456513080510-7bf3a84b82f8?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Skimming, scanning, contextual vocabulary inference, and discourse markers.'
        },
        {
          'title': 'Academic Essay & Formal Writing Mastery',
          'dur': '19:40',
          'thumb': 'https://images.unsplash.com/photo-1456513080510-7bf3a84b82f8?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Paragraph coherence, thesis statements, punctuation rules, and exam composition.'
        },
      ],
      'Agriculture': [
        {
          'title': 'Ethiopian Agricultural Systems & Soil Types',
          'dur': '18:30',
          'thumb': 'https://images.unsplash.com/photo-1500937386664-56d1dfef3854?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Soil conservation, fertility management, crop rotation, and agro-ecological zones.'
        },
        {
          'title': 'Crop Production Technologies & Irrigation',
          'dur': '20:45',
          'thumb': 'https://images.unsplash.com/photo-1500937386664-56d1dfef3854?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Cereal and pulse cultivation, pest management, and modern irrigation methods.'
        },
        {
          'title': 'Animal Husbandry & Sustainable Practices',
          'dur': '16:50',
          'thumb': 'https://images.unsplash.com/photo-1500937386664-56d1dfef3854?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Livestock nutrition, breeding, disease prevention, and sustainable forestry.'
        },
      ],
      'Economics': [
        {
          'title': 'Theory of Consumer Choice & Demand Elasticity',
          'dur': '21:30',
          'thumb': 'https://images.unsplash.com/photo-1611974789855-9c2a0a7236a3?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Cardinal and ordinal utility, indifference curves, budget lines, and price elasticity.'
        },
        {
          'title': 'Market Structures: Perfect Competition vs Monopoly',
          'dur': '24:15',
          'thumb': 'https://images.unsplash.com/photo-1611974789855-9c2a0a7236a3?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Profit maximization, marginal cost, oligopoly, and monopolistic competition.'
        },
        {
          'title': 'National Income Accounting (GDP & GNP Models)',
          'dur': '19:40',
          'thumb': 'https://images.unsplash.com/photo-1611974789855-9c2a0a7236a3?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Expenditure and income approaches, inflation, unemployment, and fiscal policy.'
        },
      ],
      'Geography': [
        {
          'title': 'Topographic Maps, Relief & GIS Fundamentals',
          'dur': '18:20',
          'thumb': 'https://images.unsplash.com/photo-1526778548025-fa2f459cd5c1?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Contour lines, gradient calculation, drainage patterns, and map projections.'
        },
        {
          'title': 'Climate Zones of Africa & Horn of Africa',
          'dur': '20:10',
          'thumb': 'https://images.unsplash.com/photo-1526778548025-fa2f459cd5c1?w=1000&auto=format&fit=crop&q=85',
          'desc': 'ITCZ movement, agro-climatic zones of Ethiopia (Kolla, Woina Dega, Dega), and drought mitigation.'
        },
      ],
      'History': [
        {
          'title': 'Ancient Civilizations & Aksumite Heritage',
          'dur': '19:15',
          'thumb': 'https://images.unsplash.com/photo-1461360370896-922624d12aa1?w=1000&auto=format&fit=crop&q=85',
          'desc': 'Pre-Aksumite states, Aksumite trade and architecture, Zagwe dynasty, and Gondarine period.'
        },
        {
          'title': 'Modern Ethiopian History & Victory of Adwa',
          'dur': '22:00',
          'thumb': 'https://images.unsplash.com/photo-1461360370896-922624d12aa1?w=1000&auto=format&fit=crop&q=85',
          'desc': '19th-century state formation, anti-colonial resistance, and global historical movements.'
        },
      ],
      'ICT': [
        {
          'title': 'Information Systems, Networking & Internet',
          'dur': '17:45',
          'thumb': 'https://images.unsplash.com/photo-1517694712202-14dd9538aa97?w=1000&auto=format&fit=crop&q=85',
          'desc': 'LAN/WAN topologies, OSI model, IP addressing, database management, and web programming.'
        },
      ],
    };

    int orderCounter = 1;

    for (final s in subjects) {
      final lessons = subjectLessons[s] ?? subjectLessons['Mathematics']!;
      final String subjectCover = VideoModel.defaultSubjectCoverUrl(s);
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
          final thumbImg = lessonInfo['thumb'] ?? subjectCover;

          results.add(
            VideoModel(
              id: videoId,
              grade: grade,
              subject: s,
              unitNumber: u,
              partNumber: p,
              title: fullTitle,
              description: lessonInfo['desc'],
              videoUrl: null, // Strictly from database/Supabase storage
              customThumbnailUrl: thumbImg,
              coverImageUrl: subjectCover,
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
