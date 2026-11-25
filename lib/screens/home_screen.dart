// ignore_for_file: deprecated_member_use, overridden_fields, prefer_const_declarations, use_build_context_synchronously
import 'package:material_ui/material_ui.dart';
import 'dart:async';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'subject_selection_screen.dart';
import 'splash_screen.dart';
import 'unit_selection_screen.dart';
import 'unit_video_playlist_screen.dart';
import 'downloads_screen.dart';
import '../widgets/account_payment_status_card.dart';
import '../widgets/student_progress_summary_card.dart';
import '../services/offline_manager.dart';
import 'menu_pages.dart';
import 'ai_chat_coming_soon_screen.dart';
import 'fullscreen_video_player_screen.dart';
import 'how_to_start_screen.dart';
import 'price_plans_screen.dart';
import '../models/video_model.dart';
import '../services/video_service.dart';
import '../widgets/image_slider_carousel.dart';
import '../services/cache_services.dart';
import '../widgets/home_widgets.dart';
import '../widgets/subject_vector_widgets.dart';
import '../services/subscription_service.dart';
import '../services/device_session_service.dart';
import '../services/credential_auth_service.dart';
import '../services/student_progress_service.dart';
import '../main.dart';
import '../services/analytics_service.dart';
import '../widgets/account_upgrade_dialog.dart';
import '../widgets/register_student_dialog.dart';
import '../widgets/video_courses_catalog_tab.dart';
import 'student_progress_screen.dart';
import 'feedback_report_screen.dart';
import '../models/entrance_exam_models.dart';
import 'entrance_exam/entrance_subject_selection_screen.dart';
import 'entrance_exam/entrance_exam_leaderboard_screen.dart';

class HomeScreen extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleLanguage;
  final int initialIndex;
  final bool autoOpenUpgradeDialog;

  const HomeScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    required this.onToggleTheme,
    required this.onToggleLanguage,
    this.initialIndex = 0,
    this.autoOpenUpgradeDialog = false,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class HomeScreenWrapper extends HomeScreen {
  final HomeScreen actualWidget;
  
  @override
  final bool isDarkMode;
  @override
  final String languageCode;

  HomeScreenWrapper({
    required this.actualWidget,
    required this.isDarkMode,
    required this.languageCode,
  }) : super(
          isDarkMode: isDarkMode,
          languageCode: languageCode,
          onToggleTheme: actualWidget.onToggleTheme,
          onToggleLanguage: actualWidget.onToggleLanguage,
          initialIndex: actualWidget.initialIndex,
          autoOpenUpgradeDialog: actualWidget.autoOpenUpgradeDialog,
          key: actualWidget.key,
        );
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  @override
  HomeScreen get widget {
    try {
      final appState = AppStateProvider.of(context);
      return HomeScreenWrapper(
        actualWidget: super.widget,
        isDarkMode: appState.isDarkMode,
        languageCode: appState.languageCode,
      );
    } catch (_) {
      return super.widget;
    }
  }

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _currentIndex = 0;
  late AnimationController _fadeController;

  // Dynamic User Profile Fields loaded from SharedPreferences
  String _userName = '';
  String _userPhoneNumber = '';
  bool _isLoggedIn = false;

  late TextEditingController _homeSearchController;
  String _homeSearchQuery = '';

  int _selectedGradeForLibraryTab = 12;
  String _selectedHomeStream = 'Natural';
  bool _isHomeLiked = false;
  int _homeLikesCount = 0;
  bool _isTogglingLike = false;

  List<VideoModel> _howToStartVideos = [];
  List<VideoModel> _featuredHomeVideos = [];
  VideoModel? _activeHomeVideo;
  bool _isLoadingHomeVideos = false;
  bool _isLoadingFeaturedVideos = false;
  String _libraryMode = 'qa'; // 'qa' or 'notes'
  String _deviceId = '';

  // Dictionary for dynamic translation matching 'EN/አማርኛ'
  final Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'title': 'Grade 9–12 Learning',
      'tutorial_desc': 'Watch tutorial: Getting started with the learning app',
      'explore_title': 'Explore Your Learning Path',
      'explore_sub': 'Select your grade to access courses and resources.',
      'g9_title': 'Grade 9',
      'g9_sub': 'Start Your\nJourney!',
      'g10_title': 'Grade 10',
      'g10_sub': 'Expand your\nknowledge!',
      'g11_title': 'Grade 11',
      'g11_sub': 'Prepare for\nexcellence!',
      'g12_title': 'Grade 12',
      'g12_sub': 'Achieve your\ngoals!',
      'nav_home': 'Home',
      'nav_videos': 'Videos',
      'nav_quiz': 'Quizzes',
      'nav_notes': 'Notes',
      'nav_offline': 'Offline',
      'nav_courses': 'Offline',
      'nav_leaderboard': 'Ranks',
      'nav_library': 'Library',
      'nav_account': 'Account',
      'nav_profile': 'Profile',
      'nav_settings': 'Settings',
      'nav_new': 'New',
      'start_course_btn': 'Start Course',
      'featured_title': 'Featured Video Player',
      'featured_sub': 'Watch lessons in full screen directly from the database.',
      'pdf_preview_title': 'PDF Study Material Preview',
      'pdf_preview_sub': 'Interactive quick summary cheat cards. Switch pages below.',
      'pdf_prev_btn': 'Prev',
      'pdf_next_btn': 'Next',
      'pdf_download_btn': 'Download PDF',
      'pdf_page_label': 'Page',
    },
    'am': {
      'title': 'የ9–12ኛ ክፍል ትምህርት',
      'tutorial_desc': 'የማጠናከሪያ ቪዲዮ: መተግበሪያውን እንዴት መጠቀም እንደሚጀመር።',
      'explore_title': 'የመማር መንገድዎን ያስሱ',
      'explore_sub': 'ኮርሶችን እና ሀብቶችን ለማግኘት ክፍልዎን ይምረጡ።',
      'g9_title': 'ክፍል 9',
      'g9_sub': 'ጉዞዎን ይጀምሩ!',
      'g10_title': 'ክፍል 10',
      'g10_sub': 'እውቀትዎን ያሳድጉ!',
      'g11_title': 'ክፍል 11',
      'g11_sub': 'ለላቀ ውጤት ይዘጋጁ!',
      'g12_title': 'ክፍል 12',
      'g12_sub': 'ግብዎን ያሳኩ!',
      'nav_home': 'መነሻ',
      'nav_videos': 'ቪዲዮዎች',
      'nav_quiz': 'ጥያቄዎች',
      'nav_notes': 'ማስታወሻዎች',
      'nav_offline': 'ከመስመር ውጭ',
      'nav_courses': 'ከመስመር ውጭ',
      'nav_leaderboard': 'ደረጃ',
      'nav_library': 'ቤተ-መጽሐፍት',
      'nav_account': 'መለያ',
      'nav_profile': 'መገለጫ',
      'nav_settings': 'ማስተካከያዎች',
      'nav_new': 'አዲስ',
      'start_course_btn': 'ኮርስ ጀምር',
      'featured_title': 'የቪዲዮ ማጫወቻ (Full Screen)',
      'featured_sub': 'ከዳታቤዝ የተጫኑ ትምህርታዊ ቪዲዮዎችን በሙሉ ስክሪን ይመልከቱ።',
      'pdf_preview_title': 'የፒዲኤፍ ማጠቃለያ ማሳያ',
      'pdf_preview_sub': 'በይነተገናኝ አጫጭር የጥናት ካርዶች። ገጾችን ከታች ይቀይሩ።',
      'pdf_prev_btn': 'ቀዳሚ',
      'pdf_next_btn': 'ቀጣይ',
      'pdf_download_btn': 'ማውረድ (PDF)',
      'pdf_page_label': 'ገጽ',
    }
  };

  String _local(String key) {
    return _localizedValues[widget.languageCode]?[key] ?? key;
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _homeSearchController = TextEditingController();

    // Log Screen View
    logScreen('HomeScreen');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        BannerCacheService.prefetchAllBanners(context);
      }
    });

    _loadProfileData();
    SubscriptionService.addListener(_onSubscriptionChanged);
    _fadeController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1200),
    );

    _fadeController.forward();

    if (widget.autoOpenUpgradeDialog) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final isAuth = await CredentialAuthService.isAuthenticated();
        if (isAuth || !mounted) return; // Do not show upgrade popup after student login

        AccountUpgradeDialog.show(
          context,
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
          initialGrade: _selectedGradeForLibraryTab,
          onSuccess: () async {
            await _loadProfileData();
            if (mounted) setState(() {});
          },
        );
      });
    }
  }

  Future<void> _loadProfileData() async {
    final prefs = await SharedPreferences.getInstance();
    final devId = await DeviceService.getDeviceId();
    final bool isAuth = await CredentialAuthService.isAuthenticated();
    final cached = await CredentialAuthService.getCachedCredentials();
    final cachedName = cached['fullName'] ?? '';
    final cachedPhone = cached['phoneNumber'] ?? '';
    final savedName = prefs.getString('user_fullName') ?? prefs.getString('user_name') ?? '';
    final savedPhone = prefs.getString('user_phoneNumber') ?? prefs.getString('phone_number') ?? '';

    // Silent background device validation and subscription sync
    unawaited(SubscriptionService.validateAndSyncWithDatabase());

    setState(() {
      _deviceId = devId;
      if (isAuth && cachedName.isNotEmpty) {
        _isLoggedIn = true;
        _userName = cachedName;
        _userPhoneNumber = cachedPhone;
      } else if (isAuth && savedName.isNotEmpty) {
        _isLoggedIn = true;
        _userName = savedName;
        _userPhoneNumber = savedPhone.isNotEmpty ? savedPhone : '';
      } else {
        _isLoggedIn = false;
        _userName = widget.languageCode == 'am' ? 'ተማሪ' : 'Student';
        _userPhoneNumber = '';
      }
      String? savedUid = prefs.getString('user_id');
      if (savedUid == null && _isLoggedIn) {
        savedUid = 'user_${DateTime.now().millisecondsSinceEpoch}_${(1000 + (DateTime.now().microsecondsSinceEpoch % 9000))}';
        prefs.setString('user_id', savedUid);
      }

      // Auto-default library grade to student's unlocked grade or previously selected grade
      final savedGrade = prefs.getInt('selected_grade_preference') ?? prefs.getInt('last_lesson_grade');
      if (savedGrade != null && [9, 10, 11, 12].contains(savedGrade)) {
        _selectedGradeForLibraryTab = savedGrade;
      } else {
        // If student unlocked a grade (e.g., Grade 10, 11, 12), prioritize it automatically
        for (final g in [10, 11, 12, 9]) {
          if (SubscriptionService.isGradeUnlockedSync(g)) {
            _selectedGradeForLibraryTab = g;
            break;
          }
        }
      }
      
      debugPrint('Current user: $savedUid, deviceId: $_deviceId, loggedIn: $_isLoggedIn, defaultGrade: $_selectedGradeForLibraryTab');
    });
    _loadHomeVideos();
    _loadFeaturedHomeVideos();
    _loadHomeLikeState();
  }

  Future<void> _loadHomeLikeState() async {
    final res = await StudentProgressService.getHomeLikeState();
    if (!mounted) return;
    setState(() {
      _isHomeLiked = res['liked'] == true;
      _homeLikesCount = (res['likesCount'] as num?)?.toInt() ?? 0;
    });
  }

  Future<void> _handleToggleHomeLike() async {
    if (_isTogglingLike) return;
    setState(() => _isTogglingLike = true);
    final res = await StudentProgressService.toggleHomeLike(
      grade: _selectedGradeForLibraryTab,
    );
    if (!mounted) return;
    final bool liked = res['liked'] == true;
    final int count = (res['likesCount'] as num?)?.toInt() ?? 0;
    setState(() {
      _isHomeLiked = liked;
      _homeLikesCount = count;
      _isTogglingLike = false;
    });
    final bool isAm = widget.languageCode == 'am';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          liked
              ? (isAm
                  ? 'የጥናት ሂደትዎ ላይ ላይክ (Like) ተመዝግቧል!'
                  : 'Liked! Saved to student learning progress.')
              : (isAm ? 'ላይክ (Like) ተነስቷል።' : 'Like removed.'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _loadFeaturedHomeVideos() async {
    if (_isLoadingFeaturedVideos) return;
    if (mounted) {
      setState(() => _isLoadingFeaturedVideos = true);
    }
    try {
      final list = await VideoService.fetchFeaturedHomeVideos(
        grade: _selectedGradeForLibraryTab,
      );
      if (!mounted) return;
      setState(() {
        _featuredHomeVideos = list;
        _activeHomeVideo = list.isNotEmpty ? list.first : null;
        _isLoadingFeaturedVideos = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingFeaturedVideos = false);
      }
    }
  }

  Future<void> _loadHomeVideos() async {
    if (_isLoadingHomeVideos) return;
    setState(() {
      _isLoadingHomeVideos = true;
    });
    try {
      final hts = await VideoService.getHowToStartVideos();
      if (mounted) {
        setState(() {
          _howToStartVideos = hts;
          _isLoadingHomeVideos = false;
        });
      }
    } catch (_) {
      final cachedHts = await OfflineManager.getCachedTutorialsList(videoType: 'how_to_start');
      if (mounted) {
        setState(() {
          _howToStartVideos = cachedHts;
          _isLoadingHomeVideos = false;
        });
      }
    }
  }

  void _onSubscriptionChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    SubscriptionService.removeListener(_onSubscriptionChanged);
    _homeSearchController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isLight = !widget.isDarkMode;
    final bool isVideosActive = _currentIndex == 1;
    final bool isLibraryActive = _currentIndex == 2;
    final bool isLeaderboardActive = _currentIndex == 3;
    final bool isOfflineActive = _currentIndex == 4;
    final bool isAccountActive = _currentIndex == 5;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: isLight ? Colors.white : const Color(0xFF111827),
      appBar: AppBar(
        scrolledUnderElevation: 0,
        backgroundColor: (_currentIndex == 0)
            ? (isLight ? const Color(0xFF0D2353) : const Color(0xFF0F172A))
            : (isLight ? Colors.white : const Color(0xFF1F2937)),
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsets.only(left: 8.0, top: 6.0, bottom: 6.0),
          child: Tooltip(
            message: widget.languageCode == 'am' ? 'ዋና ማውጫ (Menu)' : 'Open Navigation Menu',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  _scaffoldKey.currentState?.openDrawer();
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: (_currentIndex == 0)
                        ? Colors.white.withValues(alpha: 0.16)
                        : null,
                    gradient: (_currentIndex == 0)
                        ? null
                        : const LinearGradient(
                            colors: [Color(0xFF0D2353), Color(0xFF1E40AF)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0D2353).withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                      width: 1.2,
                    ),
                  ),
                  child: const Icon(
                    Icons.menu_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: Text(
          isVideosActive
              ? (widget.languageCode == 'en' ? 'Video Lessons' : 'የቪዲዮ ትምህርቶች')
              : (isLibraryActive
                  ? (widget.languageCode == 'en' ? 'Academic Library' : 'የትምህርት ላይብረሪ')
                  : (isLeaderboardActive
                      ? (widget.languageCode == 'en' ? 'Leaderboard' : 'የተማሪዎች ደረጃ')
                      : (isOfflineActive
                          ? (widget.languageCode == 'en' ? 'Offline Downloads' : 'ከመስመር ውጭ (Downloads)')
                          : (isAccountActive
                              ? (widget.languageCode == 'en' ? 'Student Account' : 'የተማሪ መለያ')
                              : _local('title'))))),
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w900,
            color: (_currentIndex == 0)
                ? Colors.white
                : (isLight ? const Color(0xFF0D2353) : Colors.white),
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          // Light/Dark Theme Switcher (Represents custom dark mode icon)
          IconButton(
            icon: Icon(
              widget.isDarkMode ? Icons.wb_sunny_rounded : Icons.nights_stay_outlined,
              color: (_currentIndex == 0)
                  ? (widget.isDarkMode ? Colors.amberAccent : Colors.white)
                  : (isLight ? const Color(0xFF0D2353) : Colors.amberAccent),
              size: 24,
            ),
            onPressed: widget.onToggleTheme,
          ),

          // Compact, elegant language globe button matching design with EN/አማ
          GestureDetector(
            onTap: widget.onToggleLanguage,
            child: Container(
              margin: const EdgeInsets.only(right: 16, left: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: (_currentIndex == 0)
                    ? Colors.white.withValues(alpha: 0.18)
                    : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF374151)),
                borderRadius: BorderRadius.circular(12),
                border: (_currentIndex == 0)
                    ? Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.0)
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.public_outlined,
                    size: 18,
                    color: (_currentIndex == 0)
                        ? Colors.white
                        : (isLight ? const Color(0xFF0D2353) : const Color(0xFF38BDF8)),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    "EN/አማ",
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: (_currentIndex == 0)
                          ? Colors.white
                          : (isLight ? const Color(0xFF0D2353) : Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          )
        ],
      ),
      drawer: Drawer(
        backgroundColor: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
        width: 304,
        child: Column(
          children: [
            // 1. Clean Top Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(top: 46, bottom: 20, left: 20, right: 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0D2353), Color(0xFF1E3A8A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.only(
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.asset(
                          'assets/images/app_logo_512.png',
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF065F46).withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Color(0xFF34D399),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              widget.languageCode == 'am' ? 'ንቁ' : 'Active',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _isLoggedIn && _userName.trim().isNotEmpty
                        ? _userName
                        : (widget.languageCode == 'am' ? 'የተማሪ መለያ' : 'Student Portal'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _userPhoneNumber.trim().isNotEmpty
                        ? _userPhoneNumber
                        : (widget.languageCode == 'am' ? 'Grade 9–12 የጥናት ማዕከል' : 'Grade 9–12 Study Center'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            // 2. Grade Quick Switcher: G9 | G10 | G11 | G12
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isLight ? Colors.white : const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                  width: 1,
                ),
              ),
              child: Row(
                children: [9, 10, 11, 12].map((g) {
                  final bool isSel = _selectedGradeForLibraryTab == g;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedGradeForLibraryTab = g;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: isSel
                              ? (isLight ? const Color(0xFFEFF6FF) : const Color(0xFF0F172A))
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            'G$g',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: isSel ? FontWeight.w900 : FontWeight.w600,
                              color: isSel
                                  ? const Color(0xFF2563EB)
                                  : (isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            // 3. Clean Menu Items (Each opens a dedicated page)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 12.0),
                physics: const BouncingScrollPhysics(),
                children: [
                  _buildDrawerSectionTitle(
                    widget.languageCode == 'am' ? 'ምርጫዎች' : 'PREFERENCES',
                    isLight,
                  ),
                  _buildDrawerMenuRow(
                    icon: isLight ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
                    iconBg: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
                    iconColor: isLight ? const Color(0xFF475569) : Colors.amberAccent,
                    title: widget.languageCode == 'am'
                        ? (isLight ? 'ነጭ ገጽታ' : 'ጨለማ ገጽታ')
                        : (isLight ? 'Light Theme' : 'Dark Theme'),
                    subtitle: widget.languageCode == 'am' ? 'የማያ ገጽ እይታ' : 'Display appearance',
                    isLight: isLight,
                    trailing: SizedBox(
                      height: 28,
                      child: Switch(
                        value: widget.isDarkMode,
                        onChanged: (_) => widget.onToggleTheme(),
                        activeColor: Colors.white,
                        activeTrackColor: const Color(0xFF38BDF8),
                        inactiveThumbColor: Colors.white,
                        inactiveTrackColor: const Color(0xFF94A3B8),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    onTap: widget.onToggleTheme,
                  ),
                  _buildDrawerMenuRow(
                    icon: Icons.translate_rounded,
                    iconBg: const Color(0xFFE0F2FE),
                    iconColor: const Color(0xFF0284C7),
                    title: widget.languageCode == 'am' ? 'ቋንቋ' : 'Language',
                    subtitle: widget.languageCode == 'am' ? 'አማርኛ / English' : 'English / Amharic',
                    isLight: isLight,
                    trailing: Text(
                      widget.languageCode == 'am' ? 'አማ' : 'EN',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0284C7),
                      ),
                    ),
                    onTap: widget.onToggleLanguage,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      color: isLight
                          ? const Color(0xFFEEF2FF)
                          : const Color(0xFF1E293B).withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isLight
                            ? const Color(0xFFC7D2FE)
                            : const Color(0xFF4F46E5).withValues(alpha: 0.45),
                      ),
                    ),
                    child: _buildDrawerMenuRow(
                      icon: Icons.person_outline_rounded,
                      iconBg: const Color(0xFF4F46E5).withValues(alpha: 0.14),
                      iconColor: const Color(0xFF4F46E5),
                      title: widget.languageCode == 'am'
                          ? 'ድጋፍ እና መረጃ (Support)'
                          : 'Developer & Support',
                      subtitle: widget.languageCode == 'am'
                          ? 'ጥያቄ ወይም ሀሳብ ካለዎት ያግኙን'
                          : 'Questions or ideas? Reach out',
                      isLight: isLight,
                      trailing: Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 13,
                        color: isLight
                            ? const Color(0xFF4F46E5)
                            : const Color(0xFF818CF8),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DeveloperProfilePage(
                              isDarkMode: widget.isDarkMode,
                              languageCode: widget.languageCode,
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 8),
                  _buildDrawerSectionTitle(
                    widget.languageCode == 'am' ? 'ትምህርት' : 'LEARNING',
                    isLight,
                  ),
                  _buildDrawerMenuRow(
                    icon: Icons.play_arrow_rounded,
                    iconBg: const Color(0xFFFEE2E2),
                    iconColor: const Color(0xFFEF4444),
                    title: widget.languageCode == 'am' ? 'የቪዲዮ ትምህርቶች' : 'Video Lessons',
                    subtitle: widget.languageCode == 'am' ? 'ትምህርታዊ ቪዲዮዎች' : 'Lessons & guides',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _currentIndex = 1);
                    },
                  ),
                  _buildDrawerMenuRow(
                    icon: Icons.menu_book_rounded,
                    iconBg: const Color(0xFFDBEAFE),
                    iconColor: const Color(0xFF2563EB),
                    title: widget.languageCode == 'am' ? 'ማስታወሻ እና ጥያቄዎች' : 'Library & Notes',
                    subtitle: widget.languageCode == 'am' ? 'አጫጭር ማስታወሻዎችና ልምምድ' : 'Notes & practice sets',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _currentIndex = 2);
                    },
                  ),
                  _buildDrawerMenuRow(
                    icon: Icons.emoji_events_rounded,
                    iconBg: const Color(0xFFFEF3C7),
                    iconColor: const Color(0xFFD97706),
                    title: widget.languageCode == 'am' ? 'የተማሪዎች ደረጃ (Leaderboard)' : 'Leaderboard Ranks',
                    subtitle: widget.languageCode == 'am' ? 'የ12ኛ ክፍል መግቢያ ውጤቶች' : 'Grade 12 live rankings',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _currentIndex = 3);
                    },
                  ),
                  _buildDrawerMenuRow(
                    icon: Icons.bolt_rounded,
                    iconBg: const Color(0xFFDCFCE7),
                    iconColor: const Color(0xFF16A34A),
                    title: widget.languageCode == 'am' ? 'ከመስመር ውጭ ማዕከል' : 'Offline Hub',
                    subtitle: widget.languageCode == 'am' ? 'ያለ ኢንተርኔት ለማጥናት' : 'Saved study materials',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _currentIndex = 4);
                    },
                  ),
                  _buildDrawerMenuRow(
                    icon: Icons.insights_rounded,
                    iconBg: const Color(0xFFFEF3C7),
                    iconColor: const Color(0xFFD97706),
                    title: widget.languageCode == 'am' ? 'የትምህርት እድገት' : 'Student Progress',
                    subtitle: widget.languageCode == 'am' ? 'ሙሉ ውጤት እና ሰንጠረዥ' : 'Full progress & table',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => StudentProgressScreen(
                            initialGrade: _selectedGradeForLibraryTab,
                            isDarkMode: widget.isDarkMode,
                            languageCode: widget.languageCode,
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 8),
                  _buildDrawerSectionTitle(
                    widget.languageCode == 'am' ? 'ድጋፍ እና መረጃ' : 'SUPPORT & INFO',
                    isLight,
                  ),
                  _buildDrawerMenuRow(
                    icon: Icons.rate_review_rounded,
                    iconBg: const Color(0xFFEFF6FF),
                    iconColor: const Color(0xFF2563EB),
                    title: widget.languageCode == 'am' ? 'አስተያየት እና ሪፖርት' : 'Feedback & Report',
                    subtitle: widget.languageCode == 'am' ? 'ጥያቄ ወይም ሪፖርት ይላኩ' : 'Send feedback or issue',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FeedbackReportScreen(
                            isDarkMode: widget.isDarkMode,
                            languageCode: widget.languageCode,
                            initialTabIndex: 0,
                          ),
                        ),
                      );
                    },
                  ),
                  _buildDrawerMenuRow(
                    icon: Icons.info_outline_rounded,
                    iconBg: const Color(0xFFE0F2FE),
                    iconColor: const Color(0xFF0284C7),
                    title: widget.languageCode == 'am' ? 'ስለ መተግበሪያው' : 'About App',
                    subtitle: widget.languageCode == 'am' ? 'አጠቃላይ መረጃ እና ባህሪያት' : 'Overview & features',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AboutAppPage(
                            isDarkMode: widget.isDarkMode,
                            languageCode: widget.languageCode,
                          ),
                        ),
                      );
                    },
                  ),
                  _buildDrawerMenuRow(
                    icon: Icons.privacy_tip_rounded,
                    iconBg: const Color(0xFFE0F2FE),
                    iconColor: const Color(0xFF0284C7),
                    title: widget.languageCode == 'am' ? 'የግላዊነት መመሪያ' : 'Privacy Policy',
                    subtitle: widget.languageCode == 'am' ? 'ሙሉ የመረጃ ጥበቃ መመሪያ' : 'Full privacy & data safety policy',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PrivacyPolicyPage(
                            isDarkMode: widget.isDarkMode,
                            languageCode: widget.languageCode,
                          ),
                        ),
                      );
                    },
                  ),
                  _buildDrawerMenuRow(
                    icon: Icons.verified_user_rounded,
                    iconBg: const Color(0xFFE0F2FE),
                    iconColor: const Color(0xFF0284C7),
                    title: widget.languageCode == 'am' ? 'ህግጋት እና ደንቦች' : 'Terms & Policies',
                    subtitle: widget.languageCode == 'am' ? 'የአገልግሎት ደንቦች' : 'Student usage rules',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TermsPoliciesPage(
                            isDarkMode: widget.isDarkMode,
                            languageCode: widget.languageCode,
                          ),
                        ),
                      );
                    },
                  ),
                  _buildDrawerMenuRow(
                    icon: Icons.receipt_long_rounded,
                    iconBg: const Color(0xFFE0F2FE),
                    iconColor: const Color(0xFF0284C7),
                    title: widget.languageCode == 'am' ? 'የክፍያ ፓኬጆች' : 'Price Plans',
                    subtitle: widget.languageCode == 'am' ? 'ፓኬጆችና የክፍያ መመሪያ' : 'Plans & payment guide',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      PricePlansScreen.open(
                        context,
                        isLight: isLight,
                        languageCode: widget.languageCode,
                      );
                    },
                  ),
                ],
              ),
            ),

            // 4. Footer: Divider + Log Out
            Divider(
              color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
              height: 1.0,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
              child: _buildDrawerMenuRow(
                icon: Icons.logout_rounded,
                iconBg: const Color(0xFFFEE2E2),
                iconColor: const Color(0xFFEF4444),
                title: widget.languageCode == 'am' ? 'ውጣ (Log Out)' : 'Log Out',
                subtitle: null,
                isLight: isLight,
                onTap: () {
                  Navigator.pop(context);
                  _showLogOutConfirmationDialog();
                },
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                color: isLight ? const Color(0xFFF5F7FA) : const Color(0xFF111827),
                image: DecorationImage(
                        image: const AssetImage('assets/images/education_bg_pattern.png'),
                        repeat: ImageRepeat.repeat,
                        opacity: isLight ? 0.09 : 0.03,
                        colorFilter: isLight ? null : const ColorFilter.mode(Colors.white54, BlendMode.modulate),
                      ),
              ),
              child: _buildCurrentTab(isLight),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: isLight ? Colors.white : const Color(0xFF0F172A),
          border: Border(
            top: BorderSide(
              color: isLight
                  ? const Color(0xFFE2E8F0)
                  : const Color(0xFF334155).withValues(alpha: 0.85),
              width: 1.0,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: (isLight ? const Color(0xFF0F1B2B) : Colors.black)
                  .withValues(alpha: isLight ? 0.07 : 0.35),
              blurRadius: 16.0,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64.0,
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 3.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildBottomNavItem(
                    index: 0,
                    iconActive: Icons.home_rounded,
                    iconInactive: Icons.home_outlined,
                    label: _local('nav_home'),
                    isLight: isLight,
                  ),
                  _buildBottomNavItem(
                    index: 1,
                    iconActive: Icons.play_circle_filled_rounded,
                    iconInactive: Icons.play_circle_outline_rounded,
                    label: _local('nav_videos'),
                    isLight: isLight,
                  ),
                  _buildBottomNavItem(
                    index: 2,
                    iconActive: Icons.menu_book_rounded,
                    iconInactive: Icons.menu_book_outlined,
                    label: _local('nav_library'),
                    isLight: isLight,
                  ),
                  _buildBottomNavItem(
                    index: 3,
                    iconActive: Icons.emoji_events_rounded,
                    iconInactive: Icons.emoji_events_outlined,
                    label: _local('nav_leaderboard'),
                    isLight: isLight,
                  ),
                  _buildBottomNavItem(
                    index: 4,
                    iconActive: Icons.offline_bolt_rounded,
                    iconInactive: Icons.offline_bolt_outlined,
                    label: _local('nav_offline'),
                    isLight: isLight,
                  ),
                  _buildBottomNavItem(
                    index: 5,
                    iconActive: Icons.person_rounded,
                    iconInactive: Icons.person_outline_rounded,
                    label: _local('nav_account'),
                    isLight: isLight,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Tooltip(
          message: widget.languageCode == 'am' ? 'ስማርት AI አስተማሪ (Coming Soon)' : 'Smart AI Tutor (Coming Soon)',
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            elevation: 6,
            shadowColor: const Color(0xFF7C3AED).withValues(alpha: 0.5),
            child: InkWell(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => AiChatComingSoonScreen(
                      isDarkMode: widget.isDarkMode,
                      languageCode: widget.languageCode,
                    ),
                  ),
                );
              },
              customBorder: const CircleBorder(),
              child: Ink(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFFEC4899)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.4),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.smart_toy_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.white, width: 1),
                        ),
                        child: const Text(
                          'AI',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 7.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _buildCurrentTab(bool isLight) {
    switch (_currentIndex) {
      case 0:
        return _buildHomeScreenContent(isLight);
      case 1:
        return _buildModernVideosScreenTab(isLight); // Videos
      case 2:
        return _buildLibraryScreenTab(isLight); // Library (Short notes & Quizzes)
      case 3:
        return EntranceExamLeaderboardScreen(
          embedded: true,
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
        ); // Leaderboard Tab
      case 4:
        return _buildOfflineScreen(isLight); // Offline (Downloads & Offline Hub)
      case 5:
        return _buildAccountScreenTab(isLight); // Account
      default:
        return _buildHomeScreenContent(isLight);
    }
  }

  /// Pixel-Perfect Video Courses Tab matching the uploaded screenshot 100%
  Widget _buildModernVideosScreenTab(bool isLight) {
    return VideoCoursesCatalogTab(
      isLight: isLight,
      languageCode: widget.languageCode,
      onOpenCourse: (grade, subject, title) {
        _openSubjectUnits(subject, _getSubjectColor(subject), grade);
      },
    );
  }


  Color _getSubjectColor(String subjectId) {
    final sub = subjectId.toLowerCase();
    if (sub.contains('math')) return const Color(0xFF2563EB);
    if (sub.contains('phys')) return const Color(0xFF7C3AED);
    if (sub.contains('chem')) return const Color(0xFFEA580C);
    if (sub.contains('bio')) return const Color(0xFF16A34A);
    if (sub.contains('eng')) return const Color(0xFFDC2626);
    if (sub.contains('civ')) return const Color(0xFF0D9488);
    if (sub.contains('geo')) return const Color(0xFF059669);
    if (sub.contains('hist')) return const Color(0xFFD97706);
    if (sub.contains('econ')) return const Color(0xFF0F766E);
    if (sub.contains('ict') || sub.contains('tech')) return const Color(0xFF4F46E5);
    return const Color(0xFF2563EB);
  }


  void _openSubjectUnits(String subjectId, Color subjectColor, int grade) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UnitVideoPlaylistScreen(
          grade: grade,
          subject: subjectId,
          subjectColor: subjectColor,
          unitNumber: 1,
          unitTitle: 'Unit 1: $subjectId',
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
        ),
      ),
    );
  }



  Widget _buildUnifiedSegmentedGradeSelectorForLibrary(bool isLight) {
    final List<int> grades = [9, 10, 11, 12];

    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFEFF3F8) : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(24.0),
        border: Border.all(
          color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          width: 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Row(
          children: grades.map((gradeNum) {
            final bool isSelected = _selectedGradeForLibraryTab == gradeNum;
            final String title = widget.languageCode == 'en' ? 'G-$gradeNum' : 'ክ-$gradeNum';

            Color activeColor;
            switch (gradeNum) {
              case 9:
                activeColor = const Color(0xFF3B82F6);
                break;
              case 10:
                activeColor = const Color(0xFF10B981);
                break;
              case 11:
                activeColor = const Color(0xFFEA580C);
                break;
              case 12:
                activeColor = const Color(0xFF8B5CF6);
                break;
              default:
                activeColor = const Color(0xFF3B82F6);
            }

            return Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedGradeForLibraryTab = gradeNum;
                  });
                  SharedPreferences.getInstance().then((prefs) {
                    prefs.setInt('selected_grade_preference', gradeNum);
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: isSelected ? activeColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(20.0),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: activeColor.withValues(alpha: 0.2),
                              blurRadius: 16.0,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.0,
                        fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                        color: isSelected
                            ? Colors.white
                            : (isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8)),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildLibraryModeSelector(bool isLight, bool isAmharic, Color subColor) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFEFF3F8) : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _libraryMode = 'qa';
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _libraryMode == 'qa'
                      ? (isLight ? Colors.white : const Color(0xFF0284C7))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _libraryMode == 'qa'
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.quiz_rounded,
                      size: 16,
                      color: _libraryMode == 'qa'
                          ? (isLight ? const Color(0xFF0284C7) : Colors.white)
                          : subColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isAmharic ? 'ጥያቄ እና መልስ' : 'Q&A Quizzes',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _libraryMode == 'qa'
                            ? (isLight ? const Color(0xFF0F172A) : Colors.white)
                            : subColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _libraryMode = 'notes';
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _libraryMode == 'notes'
                      ? (isLight ? Colors.white : const Color(0xFF10B981))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _libraryMode == 'notes'
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      size: 16,
                      color: _libraryMode == 'notes'
                          ? (isLight ? const Color(0xFF10B981) : Colors.white)
                          : subColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isAmharic ? 'አጭር ማስታወሻ' : 'Short Notes',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _libraryMode == 'notes'
                            ? (isLight ? const Color(0xFF0F172A) : Colors.white)
                            : subColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLibraryScreenTab(bool isLight) {
    final bool isAmharic = widget.languageCode == 'am';
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    final List<Map<String, dynamic>> allSubjects = [
      {
        'id': 'Mathematics',
        'amTitle': 'ሂሳብ',
        'enTitle': 'Mathematics',
        'color': const Color(0xFF3B82F6),
        'lightBg': const Color(0xFFEFF6FF),
        'illustration': const DraftingGeometryWidget(),
      },
      {
        'id': 'Biology',
        'amTitle': 'ስነ-ህይወት',
        'enTitle': 'Biology',
        'color': const Color(0xFF10B981),
        'lightBg': const Color(0xFFECFDF5),
        'illustration': const CellBiologyWidget(),
      },
      {
        'id': 'Physics',
        'amTitle': 'ፊዚክስ',
        'enTitle': 'Physics',
        'color': const Color(0xFFDC2626),
        'lightBg': const Color(0xFFFEF2F2),
        'illustration': const AtomPhysicsWidget(),
      },
      {
        'id': 'Chemistry',
        'amTitle': 'ኬሚስትሪ',
        'enTitle': 'Chemistry',
        'color': const Color(0xFFEA580C),
        'lightBg': const Color(0xFFFFF7ED),
        'illustration': const ChemistryFlaskWidget(),
      },
      {
        'id': 'English',
        'amTitle': 'እንግሊዝኛ',
        'enTitle': 'English',
        'color': const Color(0xFF7C3AED),
        'lightBg': const Color(0xFFF5F3FF),
        'illustration': const EnglishBookWidget(),
      },
    ];

    if (_selectedGradeForLibraryTab == 9 || _selectedGradeForLibraryTab == 10) {
      allSubjects.add({
        'id': 'Civics',
        'amTitle': 'የዜግነት ትምህርት',
        'enTitle': 'Civics',
        'color': const Color(0xFF1E88E5),
        'lightBg': const Color(0xFFEFF6FF),
        'illustration': const CivicsGavelWidget(),
      });
    }

    if (_selectedGradeForLibraryTab == 11 || _selectedGradeForLibraryTab == 12) {
      allSubjects.add({
        'id': 'Agriculture',
        'amTitle': 'ግብርና',
        'enTitle': 'Agriculture',
        'color': const Color(0xFF16A34A),
        'lightBg': const Color(0xFFF0FDF4),
        'illustration': const AgricultureSproutWidget(),
      });
    }

    allSubjects.addAll([
      {
        'id': 'Geography',
        'amTitle': 'ጂኦግራፊ',
        'enTitle': 'Geography',
        'color': const Color(0xFF8E24AA),
        'lightBg': const Color(0xFFFDF4FF),
        'illustration': const WorldMapGeographyWidget(),
      },
      {
        'id': 'History',
        'amTitle': 'ታሪክ',
        'enTitle': 'History',
        'color': const Color(0xFFD97706),
        'lightBg': const Color(0xFFFEF3C7),
        'illustration': const AksumObeliskWidget(),
      },
      {
        'id': 'Economics',
        'amTitle': 'ኢኮኖሚክስ',
        'enTitle': 'Economics',
        'color': const Color(0xFF0F766E),
        'lightBg': const Color(0xFFF0FDFA),
        'illustration': const EconomicsChartWidget(),
      },
      {
        'id': 'ICT',
        'amTitle': 'ኢንፎርሜሽን ቴክኖሎጂ (ICT)',
        'enTitle': 'ICT',
        'color': const Color(0xFF0284C7),
        'lightBg': const Color(0xFFF0F9FF),
        'illustration': const IctComputerWidget(),
      },
    ]);

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
        image: DecorationImage(
          image: const AssetImage('assets/images/education_bg_pattern.png'),
          repeat: ImageRepeat.repeat,
          opacity: isLight ? 0.08 : 0.03,
          colorFilter: isLight ? null : const ColorFilter.mode(Colors.white54, BlendMode.modulate),
        ),
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4.0),

            // Grade Selector
            _buildUnifiedSegmentedGradeSelectorForLibrary(isLight),
            const SizedBox(height: 14.0),

            // Mode Selector: Q&A Quizzes vs Short Notes (Matches Screenshot 3)
            _buildLibraryModeSelector(isLight, isAmharic, subColor),
            const SizedBox(height: 18.0),

            // Subject Cards Grid
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16.0,
                mainAxisSpacing: 16.0,
                childAspectRatio: 0.92,
              ),
              itemCount: allSubjects.length,
              itemBuilder: (context, index) {
                final subject = allSubjects[index];

                Color getGradeColor(int g) {
                  switch (g) {
                    case 9:
                      return const Color(0xFF0084FF);
                    case 10:
                      return const Color(0xFF10B981);
                    case 11:
                      return const Color(0xFFEA580C);
                    case 12:
                      return const Color(0xFF8B5CF6);
                    default:
                      return const Color(0xFF0084FF);
                  }
                }

                return InteractiveSubjectCard(
                  amTitle: subject['amTitle'],
                  enTitle: subject['enTitle'],
                  color: subject['color'],
                  illustration: subject['illustration'],
                  isLight: isLight,
                  gradeColor: getGradeColor(_selectedGradeForLibraryTab),
                  languageCode: widget.languageCode,
                  grade: _selectedGradeForLibraryTab,
                  btnText: _libraryMode == 'notes'
                      ? (isAmharic ? 'ማስታወሻ አንብብ' : 'SHORT NOTES')
                      : (isAmharic ? 'ፈተና ጀምር' : 'START QUIZ'),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => UnitSelectionScreen(
                          grade: _selectedGradeForLibraryTab,
                          subjectId: subject['id'],
                          enTitle: subject['enTitle'],
                          amTitle: subject['amTitle'],
                          color: subject['color'],
                          icon: subject['illustration'],
                          isDarkMode: widget.isDarkMode,
                          languageCode: widget.languageCode,
                          onToggleTheme: widget.onToggleTheme,
                          onToggleLanguage: widget.onToggleLanguage,
                          isShortNotesMode: _libraryMode == 'notes',
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerSectionTitle(String title, bool isLight) {
    return Padding(
      padding: const EdgeInsets.only(left: 10.0, right: 10.0, top: 12.0, bottom: 4.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11.0,
          fontWeight: FontWeight.w900,
          color: isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildDrawerMenuRow({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    String? subtitle,
    required bool isLight,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 7.0),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      color: iconColor,
                      size: 21,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: isLight ? const Color(0xFF0F172A) : Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.0,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _animateItem({required Widget child, required int index}) {
    final curver = CurvedAnimation(
      parent: _fadeController,
      curve: Interval(
        (0.05 + (index * 0.12)).clamp(0.0, 1.0),
        (0.55 + (index * 0.12)).clamp(0.0, 1.0),
        curve: Curves.easeOutCubic,
      ),
    );
    return FadeTransition(
      opacity: _fadeController,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.0, 0.14),
          end: Offset.zero,
        ).animate(curver),
        child: child,
      ),
    );
  }

  Widget _buildHomeScreenContent(bool isLight) {
    final bool isAm = widget.languageCode == 'am';
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 0. Prominent "Hello Students!" Header & Search Bar - Full bleed to the top!
          _animateItem(
            index: 0,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18.0, 6.0, 18.0, 10.0),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isLight
                      ? [const Color(0xFF0D2353), const Color(0xFF153375), const Color(0xFF1E3A8A)]
                      : [const Color(0xFF0F172A), const Color(0xFF1E293B)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0D2353).withValues(alpha: isLight ? 0.30 : 0.45),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF38BDF8), Color(0xFF3B82F6)],
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
                        ),
                        child: const Center(
                          child: Icon(Icons.school_rounded, color: Colors.white, size: 24),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  isAm ? 'ሰላም ተማሪዎች!' : 'Hello Students! 👋',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _isLoggedIn && _userName.isNotEmpty
                                  ? _userName
                                  : (isAm
                                      ? 'የ9 - 12ኛ ክፍል ትምህርቶች እና የፈተና ዝግጅት'
                                      : 'Grade 9 - 12 e-Learning & Matric Prep'),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      // Upgrade / Free Trial badge
                      GestureDetector(
                        onTap: () {
                          AccountUpgradeDialog.show(context, initialGrade: _selectedGradeForLibraryTab);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded, color: Colors.amberAccent, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                isAm ? 'ይክፈቱ' : 'Unlock',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Search Bar
                  Container(
                    decoration: BoxDecoration(
                      color: isLight ? Colors.white : const Color(0xFF334155),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _homeSearchController,
                      onChanged: (val) {
                        setState(() {
                          _homeSearchQuery = val.trim().toLowerCase();
                        });
                      },
                      style: TextStyle(
                        color: isLight ? const Color(0xFF0F172A) : Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        hintText: isAm
                            ? 'ትምህርት፣ ዩኒት፣ ኖት ወይም ጥያቄ ፈልግ (Search)...'
                            : 'Search subjects, units, notes, or quizzes...',
                        hintStyle: TextStyle(
                          color: isLight ? const Color(0xFF94A3B8) : const Color(0xFFCBD5E1),
                          fontSize: 13,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: Color(0xFF0284C7),
                          size: 22,
                        ),
                        suffixIcon: _homeSearchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                color: const Color(0xFF64748B),
                                onPressed: () {
                                  _homeSearchController.clear();
                                  setState(() {
                                    _homeSearchQuery = '';
                                  });
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 4.0, 16.0, 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search results if student is querying
                if (_homeSearchQuery.isNotEmpty) ...[
                  Builder(
                    builder: (context) {
                      final subjects = VideoService.getSubjectsForGrade(_selectedGradeForLibraryTab)
                          .where((s) => s.toLowerCase().contains(_homeSearchQuery))
                          .toList();
                      final videos = _featuredHomeVideos
                          .where((v) =>
                              v.title.toLowerCase().contains(_homeSearchQuery) ||
                              v.subject.toLowerCase().contains(_homeSearchQuery))
                          .toList();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isLight ? Colors.white : const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFF0284C7).withValues(alpha: 0.4),
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.manage_search_rounded, color: Color(0xFF0284C7), size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  isAm ? 'የፍለጋ ውጤቶች' : 'Search Results',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (subjects.isEmpty && videos.isEmpty)
                              Text(
                                isAm ? 'ተዛማጅ ውጤት አልተገኘም።' : 'No matching subjects or videos found.',
                                style: TextStyle(fontSize: 12.5, color: subColor),
                              ),
                            ...subjects.map(
                              (subj) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.school_rounded, color: Color(0xFF0284C7), size: 18),
                                ),
                                title: Text(
                                  subj,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                                subtitle: Text(
                                  'Grade $_selectedGradeForLibraryTab • Notes & Quizzes',
                                  style: TextStyle(fontSize: 11, color: subColor),
                                ),
                                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                                onTap: () => _navigateToGradeScreen(_selectedGradeForLibraryTab),
                              ),
                            ),
                            ...videos.map(
                              (v) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.play_arrow_rounded, color: Color(0xFF10B981), size: 18),
                                ),
                                title: Text(
                                  v.title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                                subtitle: Text(
                                  'Grade ${v.grade} • ${v.subject}',
                                  style: TextStyle(fontSize: 11, color: subColor),
                                ),
                                trailing: const Icon(Icons.fullscreen_rounded, size: 18),
                                onTap: () => _openHomeVideoFullscreen(v),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],

                // 1. App Feature Display (DB-driven ImageSliderCarousel)
                _animateItem(
                  index: 1,
                  child: ImageSliderCarousel(
                    isDarkMode: !isLight,
                    languageCode: widget.languageCode,
                    selectedGrade: _selectedGradeForLibraryTab,
                  ),
                ),

                const SizedBox(height: 12.0),

                // 2. Grade 12 / Grade Dropdown + Background Image + Natural/Social Toggle + Student Like Card
                _animateItem(
                  index: 2,
                  child: _buildGradeStreamAndLikeCard(isLight, isAm),
                ),

                const SizedBox(height: 12.0),

                // 3. Dedicated "How to Start" Action Banner
                _animateItem(
                  index: 3,
                  child: HowToStartBanner(
                    video: _howToStartVideos.isNotEmpty ? _howToStartVideos.first : null,
                    isDarkMode: !isLight,
                    languageCode: widget.languageCode,
                    onGradeSelected: (grade) => _navigateToGradeScreen(grade),
                    onContinuePressed: () => HowToStartScreen.open(
                      context,
                      video: _howToStartVideos.isNotEmpty ? _howToStartVideos.first : null,
                      isDarkMode: widget.isDarkMode,
                      languageCode: widget.languageCode,
                      initialCategory: 'how_to_start',
                    ),
                  ),
                ),

                const SizedBox(height: 14.0),

                // 4. Full-Screen Video Player Section (DB-driven featured videos)
                _animateItem(
                  index: 4,
                  child: _buildHomeFullscreenVideoSection(isLight, isAm, textColor, subColor),
                ),

                const SizedBox(height: 16.0),

                // 5. Section Title: Grade selection
                _animateItem(
                  index: 5,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Text(
                      widget.languageCode == 'en' ? 'Select Your Grade' : 'ክፍልዎን ይምረጡ',
                      style: TextStyle(
                        fontSize: 16.0,
                        fontWeight: FontWeight.w900,
                        color: isLight ? const Color(0xFF0F172A) : Colors.white,
                      ),
                    ),
                  ),
                ),

                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 14.0,
                  mainAxisSpacing: 14.0,
                  childAspectRatio: 1.02,
                  children: [
                    // Grade 9
                    _animateItem(
                      index: 5,
                      child: _InteractiveGradeCard(
                        title: _local('g9_title'),
                        subtitle: _local('g9_sub'),
                        icon: Icons.school_rounded,
                        primaryColor: const Color(0xFF2563EB),
                        secondaryColor: const Color(0xFF1D4ED8),
                        isLight: isLight,
                        statusText: widget.languageCode == 'en' ? "GRADE 9" : "ክፍል 9",
                        buttonText: _local('start_course_btn'),
                        onTap: () => _navigateToGradeScreen(9),
                        progress: 0.0,
                        isUnlocked: SubscriptionService.isGradeUnlockedSync(9),
                      ),
                    ),
                    // Grade 10
                    _animateItem(
                      index: 6,
                      child: _InteractiveGradeCard(
                        title: _local('g10_title'),
                        subtitle: _local('g10_sub'),
                        icon: Icons.auto_stories_rounded,
                        primaryColor: const Color(0xFF059669),
                        secondaryColor: const Color(0xFF047857),
                        isLight: isLight,
                        statusText: widget.languageCode == 'en' ? "GRADE 10" : "ክፍል 10",
                        buttonText: _local('start_course_btn'),
                        onTap: () => _navigateToGradeScreen(10),
                        progress: 0.0,
                        isUnlocked: SubscriptionService.isGradeUnlockedSync(10),
                      ),
                    ),
                    // Grade 11
                    _animateItem(
                      index: 7,
                      child: _InteractiveGradeCard(
                        title: _local('g11_title'),
                        subtitle: _local('g11_sub'),
                        icon: Icons.science_rounded,
                        primaryColor: const Color(0xFFD97706),
                        secondaryColor: const Color(0xFFB45309),
                        isLight: isLight,
                        statusText: widget.languageCode == 'en' ? "GRADE 11" : "ክፍል 11",
                        buttonText: _local('start_course_btn'),
                        onTap: () => _navigateToGradeScreen(11),
                        progress: 0.0,
                        isUnlocked: SubscriptionService.isGradeUnlockedSync(11),
                      ),
                    ),
                    // Grade 12
                    _animateItem(
                      index: 8,
                      child: _InteractiveGradeCard(
                        title: _local('g12_title'),
                        subtitle: _local('g12_sub'),
                        icon: Icons.military_tech_rounded,
                        primaryColor: const Color(0xFF7C3AED),
                        secondaryColor: const Color(0xFF6D28D9),
                        isLight: isLight,
                        statusText: widget.languageCode == 'en' ? "GRADE 12" : "ክፍል 12",
                        buttonText: _local('start_course_btn'),
                        onTap: () => _navigateToGradeScreen(12),
                        progress: 0.0,
                        isUnlocked: SubscriptionService.isGradeUnlockedSync(12),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22.0),

                // 6. Section Title: Entrance Exam 12 (Natural & Social Streams)
                _animateItem(
                  index: 9,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.languageCode == 'en'
                                  ? 'Entrance Exam 12 (Exam Mode)'
                                  : 'የ12ኛ ክፍል መግቢያ ፈተና (Exam Mode)',
                              style: TextStyle(
                                fontSize: 16.0,
                                fontWeight: FontWeight.w900,
                                color: isLight ? const Color(0xFF0F172A) : Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2.0),
                            Text(
                              widget.languageCode == 'en'
                                  ? 'Natural & Social streams separated cleanly'
                                  : 'Natural እና Social በግልጽ የተለዩ ፈተናዎች',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          setState(() => _currentIndex = 3);
                        },
                        borderRadius: BorderRadius.circular(14.0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11.0, vertical: 7.0),
                          decoration: BoxDecoration(
                            color: isLight ? const Color(0xFFFFFBEB) : const Color(0xFF78350F).withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(14.0),
                            border: Border.all(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                              width: 1.1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.emoji_events_rounded, color: Color(0xFFF59E0B), size: 15.0),
                              const SizedBox(width: 5.0),
                              Text(
                                widget.languageCode == 'en' ? 'Leaderboard' : 'ደረጃዎች',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFD97706),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12.0),

                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 14.0,
                  mainAxisSpacing: 14.0,
                  childAspectRatio: 1.0,
                  children: [
                    _animateItem(
                      index: 10,
                      child: _InteractiveGradeCard(
                        title: widget.languageCode == 'am'
                            ? EntranceStream.natural.amharicName
                            : EntranceStream.natural.displayName,
                        subtitle: widget.languageCode == 'en'
                            ? 'Nat. Maths, Physics, Chem, Bio...'
                            : 'Natural ሒሳብ፣ ፊዚክስ፣ ኬሚስትሪ...',
                        icon: Icons.biotech_rounded,
                        primaryColor: EntranceStream.natural.accentColor,
                        secondaryColor: EntranceStream.natural.secondaryColor,
                        isLight: isLight,
                        statusText: widget.languageCode == 'en' ? 'NATURAL STREAM' : 'ተፈጥሮ ሳይንስ',
                        buttonText: widget.languageCode == 'en' ? 'Open Natural' : 'Natural ክፈት',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => EntranceSubjectSelectionScreen(
                                stream: EntranceStream.natural,
                                isDarkMode: widget.isDarkMode,
                                languageCode: widget.languageCode,
                              ),
                            ),
                          );
                        },
                        progress: 0.0,
                        isUnlocked: SubscriptionService.hasExamMode12AccessSync(stream: 'Natural'),
                      ),
                    ),
                    _animateItem(
                      index: 11,
                      child: _InteractiveGradeCard(
                        title: widget.languageCode == 'am'
                            ? EntranceStream.social.amharicName
                            : EntranceStream.social.displayName,
                        subtitle: widget.languageCode == 'en'
                            ? 'Soc. Maths, History, Geo, Econ...'
                            : 'Social ሒሳብ፣ ታሪክ፣ ጂኦግራፊ...',
                        icon: Icons.public_rounded,
                        primaryColor: EntranceStream.social.accentColor,
                        secondaryColor: EntranceStream.social.secondaryColor,
                        isLight: isLight,
                        statusText: widget.languageCode == 'en' ? 'SOCIAL STREAM' : 'ማህበራዊ ሳይንስ',
                        buttonText: widget.languageCode == 'en' ? 'Open Social' : 'Social ክፈት',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => EntranceSubjectSelectionScreen(
                                stream: EntranceStream.social,
                                isDarkMode: widget.isDarkMode,
                                languageCode: widget.languageCode,
                              ),
                            ),
                          );
                        },
                        progress: 0.0,
                        isUnlocked: SubscriptionService.hasExamMode12AccessSync(stream: 'Social'),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 84.0),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openHomeVideoFullscreen(VideoModel video) {
    final String streamUrl = video.streamUrl.trim();
    if (video.isYoutubeVideo || streamUrl.isEmpty) {
      HowToStartScreen.open(
        context,
        video: video,
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
        initialCategory: video.isMotivation ? 'motivation' : 'how_to_start',
      );
      return;
    }

    FullscreenVideoPlayerScreen.open(
      context,
      videoUrl: streamUrl,
      title: video.title.isNotEmpty ? video.title : video.subject,
      subtitle: video.grade > 0 ? 'Grade ${video.grade} • ${video.subject}' : video.subject,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
    );
  }

  Widget _buildGradeStreamAndLikeCard(bool isLight, bool isAm) {
    final bool isNatural = _selectedHomeStream == 'Natural';
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0D2353).withValues(alpha: isLight ? 0.14 : 0.4),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/grade12_bg.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0D2353)),
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF091638).withValues(alpha: 0.90),
                      const Color(0xFF1E3A8A).withValues(alpha: 0.80),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Grade Dropdown Selector
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: _selectedGradeForLibraryTab,
                              isExpanded: true,
                              dropdownColor: const Color(0xFF0F172A),
                              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                              items: [9, 10, 11, 12].map((g) {
                                return DropdownMenuItem<int>(
                                  value: g,
                                  child: Text(isAm ? '$gኛ ክፍል (Grade $g)' : 'Grade $g Class'),
                                );
                              }).toList(),
                              onChanged: (val) async {
                                if (val == null) return;
                                setState(() => _selectedGradeForLibraryTab = val);
                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setInt('selected_grade_preference', val);
                                _loadFeaturedHomeVideos();
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Go to Grade Button
                      ElevatedButton.icon(
                        onPressed: () => _navigateToGradeScreen(_selectedGradeForLibraryTab),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                        label: Text(
                          isAm ? 'ክፈት' : 'Grade $_selectedGradeForLibraryTab',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF38BDF8),
                          foregroundColor: const Color(0xFF091638),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Student Progressive Like Button
                      InkWell(
                        onTap: _handleToggleHomeLike,
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          decoration: BoxDecoration(
                            color: _isHomeLiked
                                ? const Color(0xFFEF4444)
                                : Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _isHomeLiked
                                  ? const Color(0xFFFCA5A5)
                                  : Colors.white.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isHomeLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                              if (_homeLikesCount > 0) ...[
                                const SizedBox(width: 4),
                                Text(
                                  '$_homeLikesCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Natural vs Social Science Toggle Buttons
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _selectedHomeStream = 'Natural');
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => EntranceSubjectSelectionScreen(
                                  stream: EntranceStream.natural,
                                  isDarkMode: widget.isDarkMode,
                                  languageCode: widget.languageCode,
                                ),
                              ),
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                            decoration: BoxDecoration(
                              color: isNatural
                                  ? const Color(0xFF10B981)
                                  : Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isNatural
                                    ? const Color(0xFF34D399)
                                    : Colors.white.withValues(alpha: 0.24),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.biotech_rounded, color: Colors.white, size: 16),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    isAm ? 'Natural Science' : 'Natural Science',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _selectedHomeStream = 'Social');
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => EntranceSubjectSelectionScreen(
                                  stream: EntranceStream.social,
                                  isDarkMode: widget.isDarkMode,
                                  languageCode: widget.languageCode,
                                ),
                              ),
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                            decoration: BoxDecoration(
                              color: !isNatural
                                  ? const Color(0xFFF59E0B)
                                  : Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: !isNatural
                                    ? const Color(0xFFFBBF24)
                                    : Colors.white.withValues(alpha: 0.24),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.public_rounded, color: Colors.white, size: 16),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    isAm ? 'Social Science' : 'Social Science',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeFullscreenVideoSection(
    bool isLight,
    bool isAm,
    Color textColor,
    Color subColor,
  ) {
    final active = _activeHomeVideo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _local('featured_title'),
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                    ),
                  ),
                  Text(
                    _local('featured_sub'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: subColor,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded, size: 20, color: Color(0xFF0284C7)),
              onPressed: _loadFeaturedHomeVideos,
              tooltip: isAm ? 'አድስ' : 'Refresh',
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_isLoadingFeaturedVideos && active == null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isLight ? Colors.white : const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
              ),
            ),
            child: const Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          )
        else if (active == null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isLight ? Colors.white : const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.smart_display_outlined, color: Color(0xFF0284C7), size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isAm
                        ? 'በዳታቤዝ ውስጥ ለ $_selectedGradeForLibraryTabኛ ክፍል ገና ተለይቶ የቀረበ ቪዲዮ የለም።'
                        : 'No featured videos published in database for Grade $_selectedGradeForLibraryTab yet.',
                    style: TextStyle(fontSize: 12.5, color: subColor, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          )
        else ...[
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (active.effectiveCoverUrl.startsWith('http'))
                    Image.network(
                      active.effectiveCoverUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Image.asset(
                        'assets/images/grade12_bg.png',
                        fit: BoxFit.cover,
                      ),
                    )
                  else
                    Image.asset('assets/images/grade12_bg.png', fit: BoxFit.cover),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.black.withValues(alpha: 0.35),
                          Colors.black.withValues(alpha: 0.84),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                  Center(
                    child: InkWell(
                      onTap: () => _openHomeVideoFullscreen(active),
                      borderRadius: BorderRadius.circular(36),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB).withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 36,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        active.grade > 0
                            ? 'Grade ${active.grade} • ${active.subject}'
                            : active.subject,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 10,
                    child: ElevatedButton.icon(
                      onPressed: () => _openHomeVideoFullscreen(active),
                      icon: const Icon(Icons.fullscreen_rounded, size: 16),
                      label: Text(
                        isAm ? 'ሙሉ ስክሪን' : 'Full Screen',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 10,
                    child: Text(
                      active.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_featuredHomeVideos.length > 1) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _featuredHomeVideos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (ctx, idx) {
                  final v = _featuredHomeVideos[idx];
                  final selected = active.id == v.id;
                  return InkWell(
                    onTap: () => setState(() => _activeHomeVideo = v),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF2563EB)
                            : (isLight ? Colors.white : const Color(0xFF1E293B)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFF2563EB)
                              : (isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
                        ),
                      ),
                      child: Text(
                        v.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : textColor,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ],
    );
  }

  void _openSubjectsForGrade(int grade, {required bool isShortNotes}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('selected_grade_preference', grade);
    setState(() {
      _selectedGradeForLibraryTab = grade;
    });
    String sub = "Mathematics";
    String title = "Unit 1: Functions and Calculus Intro";
    int colorInt = 0xFF0084FF;
    if (grade == 9) {
      sub = "Mathematics";
      title = "Unit 1: Number Systems and Logic";
      colorInt = 0xFF0084FF;
    } else if (grade == 10) {
      sub = "Biology";
      title = "Unit 2: Cells and Microorganisms";
      colorInt = 0xFF10B981;
    } else if (grade == 11) {
      sub = "Physics";
      title = "Unit 3: Electromagnetism and Magnet";
      colorInt = 0xFFF59E0B;
    } else if (grade == 12) {
      sub = "Mathematics";
      title = "Unit 1: Sequence & Series Matric Prep";
      colorInt = 0xFF8B5CF6;
    }
    await prefs.setInt('last_lesson_grade', grade);
    await prefs.setString('last_lesson_subject', sub);
    await prefs.setString('last_lesson_title', title);
    await prefs.setInt('last_lesson_color', colorInt);
    _loadProfileData();

    if (mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => SubjectSelectionScreen(
            grade: grade,
            isDarkMode: widget.isDarkMode,
            languageCode: widget.languageCode,
            onToggleTheme: widget.onToggleTheme,
            onToggleLanguage: widget.onToggleLanguage,
            isFromHome: true,
            isShortNotesMode: isShortNotes,
          ),
        ),
      );
    }
  }

  void _navigateToGradeScreen(int grade) {
    // Log Grade Selection Screen View
    logScreen('GradeSelectionScreen');

    _showGradeModeSelectionSheet(grade);
  }

  void _showGradeModeSelectionSheet(int grade) {
    final bool isLight = !widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';
    final Color bgColor = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textPrimary = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color textSecondary = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Grab Handle
              Center(
                child: Container(
                  width: 44,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: isLight ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Title
              Text(
                isAm ? 'ክፍል $grade - ምን ማጥናት ይፈልጋሉ?' : 'Grade $grade - What do you want to learn?',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),

              // Subtitle
              Text(
                isAm
                    ? 'እባክዎ የሚፈልጉትን የጥናት አይነት ይምረጡ።'
                    : 'Select your preferred study mode below.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 20),

              // Option 1: Interactive Quizzes
              _buildStudyModeOption(
                icon: Icons.quiz_rounded,
                iconColor: const Color(0xFF0284C7),
                iconBgColor: const Color(0xFFE0F2FE),
                title: isAm ? 'በይነተገናኝ ፈተናዎች' : 'Interactive Quizzes',
                subtitle: isAm
                    ? 'የእያንዳንዱን ምዕራፍ ፈተናዎች ይለማመዱ እና ውጤትዎን ይከታተሉ።'
                    : 'Practice unit-by-unit exam questions and track scores.',
                isLight: isLight,
                borderColor: borderColor,
                textPrimary: textPrimary,
                textSecondary: textSecondary,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openSubjectsForGrade(grade, isShortNotes: false);
                },
              ),
              const SizedBox(height: 12),

              // Option 2: Short Notes
              _buildStudyModeOption(
                icon: Icons.menu_book_rounded,
                iconColor: const Color(0xFF10B981),
                iconBgColor: const Color(0xFFDCFCE7),
                title: isAm ? 'አጫጭር ማስታወሻዎች' : 'Short Notes',
                subtitle: isAm
                    ? 'ፈጣን የማጠቃለያ ማስታወሻዎች፣ ፎርሙላዎች እና የምዕራፍ ማጠቃለያዎች።'
                    : 'Quick revision guides, formulas, and unit summaries.',
                isLight: isLight,
                borderColor: borderColor,
                textPrimary: textPrimary,
                textSecondary: textSecondary,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openSubjectsForGrade(grade, isShortNotes: true);
                },
              ),
              const SizedBox(height: 12),

              // Option 3: Upgrade to Unlock Grade
              _buildStudyModeOption(
                icon: Icons.verified_rounded,
                iconColor: Colors.white,
                iconBgColor: const Color(0xFF0284C7),
                title: isAm ? 'ክፍል $grade ሙሉ በሙሉ ክፈት' : 'Upgrade to Unlock Grade $grade',
                subtitle: isAm
                    ? 'ምዕራፍ 1 ነፃ ሙከራ ነው። ሙሉውን ስርዓተ-ትምህርት ለመክፈት ይንኩ።'
                    : 'Unit 1 is free trial. Tap to unlock full curriculum.',
                isLight: isLight,
                borderColor: const Color(0xFF0284C7).withValues(alpha: 0.4),
                titleColor: const Color(0xFF0284C7),
                textPrimary: textPrimary,
                textSecondary: textSecondary,
                onTap: () {
                  Navigator.of(ctx).pop();
                  AccountUpgradeDialog.show(
                    context,
                    isDarkMode: widget.isDarkMode,
                    languageCode: widget.languageCode,
                    initialGrade: grade,
                    onSuccess: () => _loadProfileData(),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStudyModeOption({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required String subtitle,
    required bool isLight,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    Color? titleColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isLight ? Colors.white : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.2),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Icon(icon, color: iconColor, size: 24),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: titleColor ?? textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: textSecondary,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: titleColor ?? textSecondary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildOfflineScreen(bool isLight) {
    return DownloadsHubScreen(
      isEmbedded: true,
      onBrowseCurriculum: () {
        setState(() {
          _currentIndex = 0;
        });
      },
    );
  }

  Widget _buildAccountScreenTab(bool isLight) {
    final bool isAmharic = widget.languageCode == 'am';
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
        image: DecorationImage(
          image: const AssetImage('assets/images/education_bg_pattern.png'),
          repeat: ImageRepeat.repeat,
          opacity: isLight ? 0.08 : 0.03,
          colorFilter: isLight ? null : const ColorFilter.mode(Colors.white54, BlendMode.modulate),
        ),
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Compact Student Progress Summary Card on Account Tab (opens full screen)
            StudentProgressSummaryCard(
              key: ValueKey('acct_progress_${_selectedGradeForLibraryTab}_$_userPhoneNumber'),
              initialGrade: _selectedGradeForLibraryTab,
              isDarkMode: widget.isDarkMode,
              languageCode: widget.languageCode,
            ),

            const SizedBox(height: 18),

            // Clean Student Profile Header Card with Register (includes Receipt Upload) & Login
            Container(
              padding: const EdgeInsets.all(18.0),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20.0),
                border: Border.all(color: borderColor, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.2),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF0084FF), Color(0xFF0056B3)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0084FF).withValues(alpha: 0.3),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.person_rounded,
                          size: 32,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _userName.isNotEmpty
                                  ? _userName
                                  : (isAmharic ? 'የተማሪ መለያ' : 'Student Account'),
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (_isLoggedIn && _userPhoneNumber.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                _userPhoneNumber,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: subColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: SizedBox(
                          height: 46,
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final res = await RegisterStudentDialog.show(
                                context,
                                isDarkMode: widget.isDarkMode,
                                languageCode: widget.languageCode,
                                initialGrade: _selectedGradeForLibraryTab,
                                onSuccess: () async {
                                  await _loadProfileData();
                                  if (mounted) setState(() {});
                                },
                              );
                              if (res == true) {
                                await _loadProfileData();
                                if (mounted) setState(() {});
                              }
                            },
                            icon: const Icon(Icons.app_registration_rounded, size: 18, color: Colors.white),
                            label: Text(
                              isAmharic ? 'ይመዝገቡ (Register)' : 'Register',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 5,
                        child: SizedBox(
                          height: 46,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final res = await AccountUpgradeDialog.show(
                                context,
                                isDarkMode: widget.isDarkMode,
                                languageCode: widget.languageCode,
                                onSuccess: () async {
                                  await _loadProfileData();
                                  if (mounted) setState(() {});
                                },
                              );
                              if (res == true) {
                                await _loadProfileData();
                                if (mounted) setState(() {});
                              }
                            },
                            icon: const Icon(Icons.login_rounded, size: 18, color: Color(0xFF0284C7)),
                            label: Text(
                              isAmharic ? 'ይግቡ (Login)' : 'Login',
                              style: const TextStyle(
                                color: Color(0xFF0284C7),
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFF0284C7), width: 1.3),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Payment Receipt & Subscription Status Card
            AccountPaymentStatusCard(
              isDarkMode: widget.isDarkMode,
              languageCode: widget.languageCode,
              isRegistered: _isLoggedIn,
              studentPhone: _isLoggedIn ? _userPhoneNumber : null,
              studentName: _isLoggedIn ? _userName : null,
              defaultGrade: _selectedGradeForLibraryTab,
              onStatusChanged: () async {
                await _loadProfileData();
                if (mounted) setState(() {});
              },
            ),

            const SizedBox(height: 76),
          ],
        ),
      ),
    );
  }
















  Widget _buildBottomNavItem({
    required int index,
    required IconData iconActive,
    required IconData iconInactive,
    required String label,
    required bool isLight,
  }) {
    final bool isSelected = _currentIndex == index;
    final Color activeColor = isLight ? const Color(0xFF2563EB) : const Color(0xFF38BDF8);
    final Color inactiveColor = isLight ? const Color(0xFF64748B) : Colors.white.withValues(alpha: 0.70);
    
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() {
            _currentIndex = index;
          });
          switch (index) {
            case 0:
              logScreen('HomeScreen');
              break;
            case 1:
              logScreen('VideosScreen');
              break;
            case 2:
              logScreen('LibraryScreen');
              break;
            case 3:
              logScreen('LeaderboardScreen');
              break;
            case 4:
              logScreen('OfflineScreen');
              break;
            case 5:
              logScreen('AccountScreen');
              break;
          }
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Elegant glowing capsule indicator behind active icon
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: isSelected ? 12.0 : 8.0,
                vertical: 4.0,
              ),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? LinearGradient(
                        colors: isLight
                            ? [
                                const Color(0xFF2563EB).withValues(alpha: 0.12),
                                const Color(0xFF3B82F6).withValues(alpha: 0.08),
                              ]
                            : [
                                const Color(0xFF38BDF8).withValues(alpha: 0.26),
                                const Color(0xFF0284C7).withValues(alpha: 0.16),
                              ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: isSelected ? null : Colors.transparent,
                borderRadius: BorderRadius.circular(22.0),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: (isLight ? const Color(0xFF2563EB) : const Color(0xFF38BDF8)).withValues(alpha: 0.15),
                          blurRadius: 8.0,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: AnimatedScale(
                scale: isSelected ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                child: Icon(
                  isSelected ? iconActive : iconInactive,
                  color: isSelected ? activeColor : inactiveColor,
                  size: 22.0,
                ),
              ),
            ),
            const SizedBox(height: 2.0),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2.0),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: isSelected ? 10.5 : 10.0,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? activeColor : inactiveColor,
                    letterSpacing: -0.15,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2.0),
            // Luminous tiny dot indicator for active tab
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              width: isSelected ? 4.5 : 0.0,
              height: isSelected ? 4.5 : 0.0,
              decoration: BoxDecoration(
                color: activeColor,
                shape: BoxShape.circle,
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: activeColor.withValues(alpha: 0.6),
                          blurRadius: 4.0,
                          spreadRadius: 0.5,
                        ),
                      ]
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }


  // Dedicated pages in menu_pages.dart handle About, Privacy Policy, and Terms.

  void _showLogOutConfirmationDialog() {
    showDialog(
      context: context,
      builder: (context) {
        final bool isLight = Theme.of(context).brightness == Brightness.light;
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
          title: Text(
            widget.languageCode == 'en' ? 'Log Out' : 'መለያ ውጣ',
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          content: Text(
            widget.languageCode == 'en'
                ? 'Are you sure you want to log out of your student profile? Your local study stats will remain saved.'
                : 'ከመለያዎ መውጣት እርግጠኛ ነዎት? የዚህ መሣሪያ የጥናት ሂደትዎ አይጠፋም።',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: Text(
                widget.languageCode == 'en' ? 'Cancel' : 'ሰርዝ',
                style: TextStyle(fontWeight: FontWeight.bold, color: isLight ? Colors.black54 : Colors.white70),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await CredentialAuthService.logout();
                await OfflineManager.clearAll();
                await SubscriptionService.revokeSession();

                // Reload stats and profile defaults dynamically
                _loadProfileData(); 
                
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        widget.languageCode == 'en' ? "Successfully logged out!" : "በስኬት ወጥተዋል!",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );

                  // Navigate to SplashScreen and remove all other screens in history
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                      builder: (context) => SplashScreen(
                        isDarkMode: widget.isDarkMode,
                        languageCode: widget.languageCode,
                        onToggleTheme: widget.onToggleTheme,
                        onToggleLanguage: widget.onToggleLanguage,
                      ),
                    ),
                    (route) => false,
                  );
                }
              },
              child: Text(
                widget.languageCode == 'en' ? 'Confirm Log Out' : 'ውጣ',
                style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.blue),
              ),
            ),
          ],
        );
      },
    );
  }

}

class _InteractiveGradeCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color primaryColor;
  final Color secondaryColor;
  final bool isLight;
  final VoidCallback onTap;
  final String statusText;
  final String buttonText;
  final double progress;
  final bool isUnlocked;

  const _InteractiveGradeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.primaryColor,
    required this.secondaryColor,
    required this.isLight,
    required this.onTap,
    required this.statusText,
    required this.buttonText,
    required this.progress,
    this.isUnlocked = true,
  });

  @override
  State<_InteractiveGradeCard> createState() => _InteractiveGradeCardState();
}

class _InteractiveGradeCardState extends State<_InteractiveGradeCard> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (event) {
        setState(() {
          _scale = 0.96;
        });
      },
      onPointerUp: (event) {
        setState(() {
          _scale = 1.0;
        });
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          transform: Matrix4.identity()..scale(_scale),
          transformAlignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.isLight ? Colors.white : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(18.0),
            border: Border.all(
              color: widget.primaryColor.withValues(alpha: widget.isLight ? 0.28 : 0.45),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.primaryColor.withValues(alpha: widget.isLight ? 0.08 : 0.20),
                blurRadius: 14.0,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 13.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Upper row containing icon badge and grade status tag
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [widget.primaryColor, widget.secondaryColor],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12.0),
                      boxShadow: [
                        BoxShadow(
                          color: widget.primaryColor.withValues(alpha: 0.35),
                          blurRadius: 8.0,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        widget.icon,
                        color: Colors.white,
                        size: 22.0,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: widget.primaryColor.withValues(alpha: widget.isLight ? 0.12 : 0.25),
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    child: Text(
                      widget.statusText,
                      style: TextStyle(
                        fontSize: 10.0,
                        fontWeight: FontWeight.w900,
                        color: widget.primaryColor,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10.0),

              // Title and Subtitle
              Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16.0,
                  fontWeight: FontWeight.w900,
                  color: widget.isLight ? const Color(0xFF0F172A) : Colors.white,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2.0),
              Expanded(
                child: Text(
                  widget.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w600,
                    color: widget.isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                    height: 1.25,
                  ),
                ),
              ),

              const SizedBox(height: 8.0),

              // Action button - with matching primary brand color
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8.5),
                decoration: BoxDecoration(
                  color: widget.isLight ? Colors.white : const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(20.0),
                  border: Border.all(
                    color: widget.primaryColor,
                    width: 1.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.primaryColor.withValues(alpha: 0.14),
                      blurRadius: 6.0,
                      offset: const Offset(0, 2),
                    )
                  ],
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      widget.buttonText,
                      style: TextStyle(
                        color: widget.primaryColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(width: 4.0),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: widget.primaryColor,
                      size: 13.0,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
