import 'dart:io';
import 'package:flutter/foundation.dart';
// ignore_for_file: deprecated_member_use, overridden_fields, prefer_const_declarations, use_build_context_synchronously, unused_element
import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:ui';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'subject_selection_screen.dart';
import 'splash_screen.dart';
import 'unit_selection_screen.dart';
import 'video_subject_selection_screen.dart';
import 'video_unit_selection_screen.dart';
import 'video_lesson_screen.dart';
import '../services/offline_manager.dart';
import '../services/download_service.dart';
import 'quiz_screen.dart';
import 'pdf_viewer_screen.dart';
import 'downloads_screen.dart';
import 'developer_profile_screen.dart';
import 'ai_chat_coming_soon_screen.dart';
import 'video_coming_soon_screen.dart';
import 'fullscreen_video_player_screen.dart';
import 'how_to_start_screen.dart';
import '../models/video_model.dart';
import '../services/video_service.dart';
import '../widgets/curriculum_video_player_dialog.dart';
import '../widgets/image_slider_carousel.dart';
import '../services/banner_cache_service.dart';
import '../widgets/how_to_start_banner.dart';
import '../widgets/subject_vector_widgets.dart';
import '../widgets/interactive_subject_card.dart';
import '../services/subscription_service.dart';
import '../services/device_service.dart';
import '../services/credential_auth_service.dart';
import '../widgets/academic_progress_charts.dart';
import '../main.dart';
import '../services/analytics_service.dart';
import '../widgets/account_upgrade_dialog.dart';
import '../widgets/locked_unit_paywall_dialog.dart';
import '../services/session_guard.dart';
import '../widgets/register_student_dialog.dart';
import '../services/contact_service.dart';
import '../services/short_note_service.dart';
import '../services/quiz_service.dart';
import '../models/question_model.dart';
import '../widgets/video_courses_catalog_tab.dart';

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
  String _userName = "Abebe Bekele";
  String _userPhoneNumber = "+251 911 234 567";
  bool _isLoggedIn = false;

  // Profile Form Controllers matching screenshot fields
  late TextEditingController _fullNameController;
  late TextEditingController _phoneController;
  late TextEditingController _homeSearchController;
  String _homeSearchQuery = '';

  int _selectedGradeForLibraryTab = 9;
  List<VideoModel> _homeFeaturedVideos = [];
  List<VideoModel> _howToStartVideos = [];
  List<VideoModel> _motivationVideos = [];
  bool _isLoadingHomeVideos = false;
  String _libraryMode = 'qa'; // 'qa' or 'notes'
  String _deviceId = '';
  int? _selectedGradeForVideosTab;
  int _selectedUnitForVideosTab = 0; // 0 for All Units, 1, 2, 3...
  String _selectedSubjectForVideosTab = 'All';
  String _videoSubjectGrade9 = 'All';
  String _videoSubjectGrade10 = 'All';
  String _videoSubjectGrade11 = 'All';
  String _videoSubjectGrade12 = 'All';
  final Set<String> _homeDownloadingVideoIds = {};
  final Set<String> _homeDownloadedVideoIds = {};
  bool _showAllGrade9Videos = false;
  final Map<int, bool> _expandedGradeSections = {};
  final Set<String> _homeLikedCourseIds = {};
  final Map<String, int> _homeCourseLikesOverride = {};
  final Map<String, int> _homeCourseCommentsCount = {};
  final Map<String, List<String>> _homeCourseUserComments = {};

  // Dictionary for dynamic translation matching 'EN/አማርኛ'
  final Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'title': 'Ethio Concept Center',
      'tutorial_desc': 'Watch tutorial: Getting started with Ethio Concept Center',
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
      'nav_leaderboard': 'Leaderboard',
      'nav_library': 'Library',
      'nav_account': 'Account',
      'nav_profile': 'Profile',
      'nav_settings': 'Settings',
      'nav_new': 'New',
      'start_course_btn': 'Start Course',
      'featured_title': 'Today\'s Featured Lessons',
      'featured_sub': 'Select a lesson below to watch instantly in the player.',
      'pdf_preview_title': 'PDF Study Material Preview',
      'pdf_preview_sub': 'Interactive quick summary cheat cards. Switch pages below.',
      'pdf_prev_btn': 'Prev',
      'pdf_next_btn': 'Next',
      'pdf_download_btn': 'Download PDF',
      'pdf_page_label': 'Page',
    },
    'am': {
      'title': 'ኢትዮ ኮንሰፕት ሴንተር',
      'tutorial_desc': 'የማጠናከሪያ ቪዲዮ: በኢትዮ ኮንሰፕት ሴንተር መተግበሪያ እንዴት እንደሚጀመር።',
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
      'nav_leaderboard': 'መሪዎች ሰሌዳ',
      'nav_library': 'ቤተ-መጽሐፍት',
      'nav_account': 'መለያ',
      'nav_profile': 'መገለጫ',
      'nav_settings': 'ማስተካከያዎች',
      'nav_new': 'አዲስ',
      'start_course_btn': 'ኮርስ ጀምር',
      'featured_title': 'የዛሬው ልዩ ትምህርቶች',
      'featured_sub': 'በቀጥታ ለመመልከት ከታች ካሉት ቪዲዮዎች አንዱን ይምረጡ።',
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
    _fullNameController = TextEditingController();
    _phoneController = TextEditingController();
    _homeSearchController = TextEditingController();

    // Log Screen View
    logScreen('HomeScreen');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        BannerCacheService.prefetchAllBanners(context);
      }
    });

    _loadProfileData();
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
    final cached = await CredentialAuthService.getCachedCredentials();
    final cachedName = cached['fullName'] ?? '';
    final cachedPhone = cached['phoneNumber'] ?? '';
    final savedName = prefs.getString('user_fullName') ?? prefs.getString('user_name') ?? '';
    final savedPhone = prefs.getString('user_phoneNumber') ?? prefs.getString('phone_number') ?? '';
    final bool authState = prefs.getBool('is_authenticated') ?? false;

    // Silent background device validation and subscription sync
    unawaited(SubscriptionService.validateAndSyncWithDatabase());

    setState(() {
      _deviceId = devId;
      if (cachedName.isNotEmpty) {
        _isLoggedIn = true;
        _userName = cachedName;
        _userPhoneNumber = cachedPhone;
      } else if (savedName.isNotEmpty) {
        _isLoggedIn = authState;
        _userName = savedName;
        _userPhoneNumber = savedPhone.isNotEmpty ? savedPhone : '';
      } else {
        _isLoggedIn = false;
        _userName = widget.languageCode == 'am' ? 'ተማሪ' : 'Student';
        _userPhoneNumber = widget.languageCode == 'am' ? 'ያልተመዘገበ' : 'Guest';
      }
      String? savedUid = prefs.getString('user_id');
      if (savedUid == null && _isLoggedIn) {
        savedUid = 'user_${DateTime.now().millisecondsSinceEpoch}_${(1000 + (DateTime.now().microsecondsSinceEpoch % 9000))}';
        prefs.setString('user_id', savedUid);
      }

      // Populate text controllers
      _fullNameController.text = _isLoggedIn ? _userName : '';
      _phoneController.text = _isLoggedIn ? _userPhoneNumber.replaceAll(RegExp(r'^\+251\s*'), '') : '';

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
  }

  Future<void> _loadHomeVideos() async {
    if (_isLoadingHomeVideos) return;
    setState(() {
      _isLoadingHomeVideos = true;
    });
    try {
      final list = await VideoService.fetchTutorialVideosList();
      final hts = await VideoService.getHowToStartVideos();
      final mot = await VideoService.getMotivationVideos();
      if (mounted) {
        setState(() {
          _homeFeaturedVideos = list;
          _howToStartVideos = hts;
          _motivationVideos = mot;
          _isLoadingHomeVideos = false;
        });
      }
    } catch (_) {
      final cachedHts = await OfflineManager.getCachedTutorialsList(videoType: 'how_to_start');
      final cachedMot = await OfflineManager.getCachedTutorialsList(videoType: 'motivation');
      if (mounted) {
        setState(() {
          _howToStartVideos = cachedHts;
          _motivationVideos = cachedMot;
          _homeFeaturedVideos = [...cachedHts, ...cachedMot];
          _isLoadingHomeVideos = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _homeSearchController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isLight = !widget.isDarkMode;
    final bool isVideosActive = _currentIndex == 1;
    final bool isLibraryActive = _currentIndex == 2;
    final bool isOfflineActive = _currentIndex == 3;
    final bool isAccountActive = _currentIndex == 4;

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
                  : (isOfflineActive
                      ? (widget.languageCode == 'en' ? 'Offline Downloads' : 'ከመስመር ውጭ (Downloads)')
                      : (isAccountActive
                          ? (widget.languageCode == 'en' ? 'Student Account' : 'የተማሪ መለያ')
                          : _local('title')))),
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
        width: 310,
        child: Column(
          children: [
            // =================================================================
            // 1. TOP HEADER: Rich Cobalt Blue Container with Rounded Bottom-Right
            // =================================================================
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(top: 48, bottom: 22, left: 20, right: 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0D2353), Color(0xFF153375), Color(0xFF1E3A8A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.only(
                  bottomRight: Radius.circular(38),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Avatar & Active Badge Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Avatar with graduation cap
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.25),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.school_rounded,
                            size: 26,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      // Pill: "● Active"
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF065F46).withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(16),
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
                              widget.languageCode == 'am' ? 'Active' : 'Active',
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
                  const SizedBox(height: 16),
                  // App Branding Title: Ethio Concept Center
                  Text(
                    'Ethio Concept Center',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  // Subtitle (phone or student status)
                  Text(
                    _userPhoneNumber.trim().isNotEmpty
                        ? _userPhoneNumber
                        : (_userName.trim().isNotEmpty ? _userName : (widget.languageCode == 'am' ? 'የተማሪ ፖርታል' : 'Student Learning Portal')),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            // =================================================================
            // 2. GRADE SEGMENTED BAR: G9 | G10 | G11 | G12
            // =================================================================
            Container(
              margin: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isLight ? Colors.white : const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [9, 10, 11, 12].map((g) {
                  final bool isSel = _selectedGradeForLibraryTab == g;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedGradeForLibraryTab = g;
                          _selectedGradeForVideosTab = g;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: isSel
                              ? (isLight ? Colors.white : const Color(0xFF0F172A))
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: isSel
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: isLight ? 0.08 : 0.25),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Center(
                          child: Text(
                            'G$g',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSel ? FontWeight.w900 : FontWeight.w600,
                              color: isSel
                                  ? (isLight ? const Color(0xFF0F172A) : Colors.white)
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

            // =================================================================
            // 3. DRAWER MENU SECTIONS
            // =================================================================
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 12.0),
                physics: const BouncingScrollPhysics(),
                children: [
                  // --- PREFERENCES ---
                  _buildDrawerSectionTitle('PREFERENCES', isLight),
                  
                  // Light/Dark Mode Switch Tile
                  _buildDrawerMenuRow(
                    icon: isLight ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
                    iconBg: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
                    iconColor: isLight ? const Color(0xFF475569) : Colors.amberAccent,
                    title: isLight ? 'Light Mode' : 'Dark Mode',
                    subtitle: isLight ? 'On' : 'Off',
                    isLight: isLight,
                    trailing: SizedBox(
                      height: 28,
                      child: Switch(
                        value: !widget.isDarkMode,
                        onChanged: (val) => widget.onToggleTheme(),
                        activeColor: Colors.white,
                        activeTrackColor: const Color(0xFF38BDF8),
                        inactiveThumbColor: Colors.white,
                        inactiveTrackColor: const Color(0xFF64748B),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    onTap: widget.onToggleTheme,
                  ),

                  // Language Tile
                  _buildDrawerMenuRow(
                    icon: Icons.translate_rounded,
                    iconBg: const Color(0xFFE0F2FE),
                    iconColor: const Color(0xFF0284C7),
                    title: 'Language',
                    subtitle: widget.languageCode == 'am' ? 'Amharic' : 'English',
                    isLight: isLight,
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        widget.languageCode == 'am' ? 'አማ' : 'EN',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                    ),
                    onTap: widget.onToggleLanguage,
                  ),

                  const SizedBox(height: 10),

                  // --- LEARNING ---
                  _buildDrawerSectionTitle('LEARNING', isLight),

                  // Video Lessons
                  _buildDrawerMenuRow(
                    icon: Icons.play_arrow_rounded,
                    iconBg: const Color(0xFFFEE2E2),
                    iconColor: const Color(0xFFEF4444),
                    title: 'Video Lessons',
                    subtitle: 'Video Lessons',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _currentIndex = 1);
                    },
                  ),

                  // Library & Notes
                  _buildDrawerMenuRow(
                    icon: Icons.menu_book_rounded,
                    iconBg: const Color(0xFFDBEAFE),
                    iconColor: const Color(0xFF2563EB),
                    title: 'Library & Notes',
                    subtitle: 'Quizzes & Short Notes',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _currentIndex = 2);
                    },
                  ),

                  // Offline Hub
                  _buildDrawerMenuRow(
                    icon: Icons.bolt_rounded,
                    iconBg: const Color(0xFFDCFCE7),
                    iconColor: const Color(0xFF16A34A),
                    title: 'Offline Hub',
                    subtitle: 'Zero Data Learning',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _currentIndex = 3);
                    },
                  ),

                  const SizedBox(height: 10),

                  // --- APP & DEVELOPER ---
                  _buildDrawerSectionTitle('APP & DEVELOPER', isLight),

                  // Developer
                  _buildDrawerMenuRow(
                    icon: Icons.code_rounded,
                    iconBg: const Color(0xFFF3E8FF),
                    iconColor: const Color(0xFF9333EA),
                    title: 'Developer',
                    subtitle: 'Habtamu Y. (HAB IT)',
                    isLight: isLight,
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C3AED),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'HAB IT',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DeveloperProfileScreen(
                            isDarkMode: widget.isDarkMode,
                            languageCode: widget.languageCode,
                          ),
                        ),
                      );
                    },
                  ),

                  // About App
                  _buildDrawerMenuRow(
                    icon: Icons.info_outline_rounded,
                    iconBg: const Color(0xFFE0F2FE),
                    iconColor: const Color(0xFF0284C7),
                    title: 'About App',
                    subtitle: 'v1.0.0 Stable',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      _showAboutAppModal(isLight);
                    },
                  ),

                  // Terms & Policies (ውሎች እና መመሪያዎች - Unified)
                  _buildDrawerMenuRow(
                    icon: Icons.verified_user_rounded,
                    iconBg: const Color(0xFFE0F2FE),
                    iconColor: const Color(0xFF0284C7),
                    title: widget.languageCode == 'am' ? 'ውሎች እና መመሪያዎች' : 'Terms & Policies',
                    subtitle: widget.languageCode == 'am' ? 'የአገልግሎትና የግላዊነት ደንቦች' : 'Terms, Privacy & Rules',
                    isLight: isLight,
                    onTap: () {
                      Navigator.pop(context);
                      _showTermsAndConditionsModal(isLight);
                    },
                  ),
                ],
              ),
            ),

            // =================================================================
            // 4. DRAWER FOOTER: Divider + Log Out
            // =================================================================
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
                title: 'Log Out',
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
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isLight 
                ? [const Color(0xFF0D2353), const Color(0xFF153375)] 
                : [const Color(0xFF0F172A), const Color(0xFF1E293B)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(
            top: BorderSide(
              color: isLight 
                  ? const Color(0xFFE2E8F0) 
                  : const Color(0xFF1E293B),
              width: 1.0,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: isLight 
                  ? const Color(0xFF0F1B2B).withValues(alpha: 0.07) 
                  : Colors.black.withValues(alpha: 0.45),
              blurRadius: 24.0,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20.0, sigmaY: 20.0),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 66.0,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 4.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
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
                        iconActive: Icons.offline_bolt_rounded,
                        iconInactive: Icons.offline_bolt_outlined,
                        label: _local('nav_offline'),
                        isLight: isLight,
                      ),
                      _buildBottomNavItem(
                        index: 4,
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
        return _buildLibraryScreenTab(isLight); // Library (Short notes & Quizzes in Quiz style)
      case 3:
        return _buildOfflineScreen(isLight); // Offline (Downloads & Offline Hub)
      case 4:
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

  /// Old video tab preserved as private unused method
  Widget _buildOldVideosScreenTab(bool isLight) {
    final bool isAmharic = widget.languageCode == 'am';
    final Color textColor =
        isLight ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // 1. Sleek Top Bar with Offline Downloads button
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB).withValues(alpha: isLight ? 0.12 : 0.22),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.play_circle_fill_rounded,
                          color: Color(0xFF2563EB),
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isAmharic ? 'የቪዲዮ ትምህርቶች' : 'Video Lessons',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w900,
                          color: textColor,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const DownloadsScreen(
                            initialTabIndex: 2, // Videos tab
                          ),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: isLight ? 0.12 : 0.22),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.download_done_rounded,
                            size: 15,
                            color: Color(0xFF10B981),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isAmharic ? 'የወረዱ ቪዲዮዎች' : 'Offline Videos',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 2. GRADE 9 TITLE & ORDERED SUBJECTS SYSTEM (No uppercase grade select bar)
          SliverToBoxAdapter(
            child: Builder(
              builder: (context) {
                final grade9Subjects = _getSubjectCardList(9, isAmharic);
                final bool showAllG9 = _showAllGrade9Videos;
                final displayedG9 = showAllG9 ? grade9Subjects : grade9Subjects.take(4).toList();
                final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Grade 9 Title Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isAmharic ? '9ኛ ክፍል' : 'GRADE 9',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isAmharic ? 'የ9ኛ ክፍል የትምህርት አይነቶች' : 'Grade 9 Curriculum Subjects',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          Text(
                            '${grade9Subjects.length} ${isAmharic ? "የትምህርት አይነቶች" : "Subjects"}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Grade 9 Ordered Subject Cards (with 15% side margins on cover)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: displayedG9.map((sub) {
                          return _buildSubjectCoverCard(
                            subject: sub,
                            grade: 9,
                            isLight: isLight,
                            isAmharic: isAmharic,
                            textColor: textColor,
                            subColor: subColor,
                          );
                        }).toList(),
                      ),
                    ),

                    // See All / Collapse Button for Grade 9
                    if (grade9Subjects.length > 4)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _showAllGrade9Videos = !_showAllGrade9Videos;
                            });
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB).withValues(alpha: isLight ? 0.08 : 0.18),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFF2563EB).withValues(alpha: 0.3),
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  showAllG9
                                      ? (isAmharic ? 'አሳጥር (ያነሱ አሳይ)' : 'Show Less')
                                      : (isAmharic
                                          ? 'ሁሉንም የ9ኛ ክፍል ትምህርቶች እይ (See All ${grade9Subjects.length})'
                                          : 'See All Grade 9 Subjects (${grade9Subjects.length})'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: const Color(0xFF2563EB),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  showAllG9
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  color: const Color(0xFF2563EB),
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Divider before continuing grades
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Divider(
                        color: borderColor,
                        thickness: 1,
                      ),
                    ),

                    // 3. GRADE 10, 11, 12 CONTINUING IN ORDER BELOW
                    ...[10, 11, 12].map((g) {
                      final gradeSubjects = _getSubjectCardList(g, isAmharic);
                      final bool isExpanded = _expandedGradeSections[g] ?? false;
                      final displayedSubjects = isExpanded ? gradeSubjects : gradeSubjects.take(3).toList();

                      Color gBadgeColor;
                      switch (g) {
                        case 10:
                          gBadgeColor = const Color(0xFF059669);
                          break;
                        case 11:
                          gBadgeColor = const Color(0xFFEA580C);
                          break;
                        default:
                          gBadgeColor = const Color(0xFF7C3AED);
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Grade Section Header
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                                  decoration: BoxDecoration(
                                    color: gBadgeColor,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    isAmharic ? '$gኛ ክፍል' : 'GRADE $g',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isAmharic ? 'የ$gኛ ክፍል የትምህርት አይነቶች' : 'Grade $g Curriculum Subjects',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: textColor,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${gradeSubjects.length} ${isAmharic ? "የትምህርት አይነቶች" : "Subjects"}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Grade Subjects Cards
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              children: displayedSubjects.map((sub) {
                                return _buildSubjectCoverCard(
                                  subject: sub,
                                  grade: g,
                                  isLight: isLight,
                                  isAmharic: isAmharic,
                                  textColor: textColor,
                                  subColor: subColor,
                                );
                              }).toList(),
                            ),
                          ),

                          // See All for this Grade
                          if (gradeSubjects.length > 3)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                              child: InkWell(
                                onTap: () {
                                  setState(() {
                                    _expandedGradeSections[g] = !isExpanded;
                                  });
                                },
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    color: gBadgeColor.withValues(alpha: isLight ? 0.08 : 0.18),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: gBadgeColor.withValues(alpha: 0.3),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        isExpanded
                                            ? (isAmharic ? 'አሳጥር (ያነሱ አሳይ)' : 'Show Less')
                                            : (isAmharic
                                                ? 'ሁሉንም የ$gኛ ክፍል ትምህርቶች እይ (See All ${gradeSubjects.length})'
                                                : 'See All Grade $g Subjects (${gradeSubjects.length})'),
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w900,
                                          color: gBadgeColor,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(
                                        isExpanded
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        color: gBadgeColor,
                                        size: 18,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            child: Divider(
                              color: borderColor,
                              thickness: 0.8,
                            ),
                          ),
                        ],
                      );
                    }),
                  ],
                );
              },
            ),
          ),

          const SliverToBoxAdapter(
            child: SizedBox(height: 38),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _getSubjectCardList(int grade, bool isAm) {
    final List<Map<String, dynamic>> list = [
      {
        'id': 'Mathematics',
        'enTitle': 'Mathematics',
        'amTitle': 'ሂሳብ (Mathematics)',
        'units': 9,
        'color': const Color(0xFF2563EB),
        'coverUrl': VideoModel.defaultCoverForSubject('Mathematics'),
        'tagline': isAm
            ? 'ካልኩለስ፣ ጂኦሜትሪ፣ አልጀብራ እና የፈተና ጥያቄዎች'
            : 'Calculus, Geometry, Algebra & Exam Solutions',
      },
      {
        'id': 'Physics',
        'enTitle': 'Physics',
        'amTitle': 'ፊዚክስ (Physics)',
        'units': 6,
        'color': const Color(0xFFDC2626),
        'coverUrl': VideoModel.defaultCoverForSubject('Physics'),
        'tagline': isAm
            ? 'ሜካኒክስ፣ ሞገድ፣ ኤሌክትሪሲቲ እና ማግኔቲዝም'
            : 'Mechanics, Waves, Electricity & Magnetism',
      },
      {
        'id': 'Chemistry',
        'enTitle': 'Chemistry',
        'amTitle': 'ኬሚስትሪ (Chemistry)',
        'units': 6,
        'color': const Color(0xFFEA580C),
        'coverUrl': VideoModel.defaultCoverForSubject('Chemistry'),
        'tagline': isAm
            ? 'ኦርጋኒክ፣ አቶሚክ መዋቅር እና ኬሚካላዊ ግብረ-መልሶች'
            : 'Organic, Atomic Structure & Chemical Reactions',
      },
      {
        'id': 'Biology',
        'enTitle': 'Biology',
        'amTitle': 'ስነ-ህይወት (Biology)',
        'units': 6,
        'color': const Color(0xFF16A34A),
        'coverUrl': VideoModel.defaultCoverForSubject('Biology'),
        'tagline': isAm
            ? 'ጄኔቲክስ፣ ህዋስ፣ ፊዚዮሎጂ እና ስነ-ምህዳር'
            : 'Genetics, Cell Biology, Physiology & Ecosystems',
      },
    ];

    if (grade == 9 || grade == 10) {
      list.add({
        'id': 'Civics',
        'enTitle': 'Civics',
        'amTitle': 'የዜግነት ትምህርት (Civics)',
        'units': 5,
        'color': const Color(0xFF0284C7),
        'coverUrl': VideoModel.defaultCoverForSubject('Civics'),
        'tagline': isAm
            ? 'ህገ-መንግስት፣ ዴሞክራሲ እና ስነ-ምግባር'
            : 'Constitution, Democracy & Ethical Values',
      });
    }

    if (grade == 11 || grade == 12) {
      list.add({
        'id': 'Agriculture',
        'enTitle': 'Agriculture',
        'amTitle': 'ግብርና (Agriculture)',
        'units': 6,
        'color': const Color(0xFF059669),
        'coverUrl': VideoModel.defaultCoverForSubject('Agriculture'),
        'tagline': isAm
            ? 'የሰብል ማልማት፣ የአፈር ጥበቃ እና እንስሳት እርባታ'
            : 'Crop Science, Soil Management & Animal Breeding',
      });
      list.add({
        'id': 'Economics',
        'enTitle': 'Economics',
        'amTitle': 'ኢኮኖሚክስ (Economics)',
        'units': 6,
        'color': const Color(0xFFD97706),
        'coverUrl': VideoModel.defaultCoverForSubject('Economics'),
        'tagline': isAm
            ? 'ማይክሮ፣ ማክሮ ኢኮኖሚክስ እና የገበያ ትንታኔ'
            : 'Micro & Macro Economics & Market Analysis',
      });
    }

    list.addAll([
      {
        'id': 'English',
        'enTitle': 'English',
        'amTitle': 'እንግሊዝኛ (English)',
        'units': 8,
        'color': const Color(0xFF7C3AED),
        'coverUrl': VideoModel.defaultCoverForSubject('English'),
        'tagline': isAm
            ? 'ግራመር፣ ንባብ፣ ቃላት እና የብሄራዊ ፈተና ዝግጅት'
            : 'Grammar, Comprehension, Vocabulary & Exam Prep',
      },
      {
        'id': 'Geography',
        'enTitle': 'Geography',
        'amTitle': 'ጂኦግራፊ (Geography)',
        'units': 6,
        'color': const Color(0xFF0D9488),
        'coverUrl': VideoModel.defaultCoverForSubject('Geography'),
        'tagline': isAm
            ? 'የካርታ ጥናት፣ የአየር ንብረት እና የተፈጥሮ ሀብት'
            : 'Map Reading, Climate Systems & Natural Resources',
      },
      {
        'id': 'History',
        'enTitle': 'History',
        'amTitle': 'ታሪክ (History)',
        'units': 6,
        'color': const Color(0xFF9333EA),
        'coverUrl': VideoModel.defaultCoverForSubject('History'),
        'tagline': isAm
            ? 'የኢትዮጵያ፣ የአፍሪካ እና የአለም ታሪክ'
            : 'Ethiopian, African & World History',
      },
      {
        'id': 'ICT',
        'enTitle': 'ICT',
        'amTitle': 'ኢንፎርሜሽን ቴክኖሎጂ (ICT)',
        'units': 5,
        'color': const Color(0xFF0284C7),
        'coverUrl': VideoModel.defaultCoverForSubject('ICT'),
        'tagline': isAm
            ? 'ኮምፒውተር፣ ዳታቤዝ፣ ፕሮግራሚንግ እና ኔትወርክ'
            : 'Computing, Databases, Coding & Networking',
      },
    ]);

    return list;
  }

  /// 16:9 Aspect Ratio Subject Cover Card with Prominent Continue Button
  Widget _buildSubjectCoverCard({
    required Map<String, dynamic> subject,
    required int grade,
    required bool isLight,
    required bool isAmharic,
    required Color textColor,
    required Color subColor,
  }) {
    final String subjectId = subject['id'] as String;
    final Color subjectColor = subject['color'] as Color;
    final String title = isAmharic ? subject['amTitle'] as String : subject['enTitle'] as String;
    final String tagline = subject['tagline'] as String;
    final int unitsCount = subject['units'] as int;
    final String coverUrl = subject['coverUrl'] as String;
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.22),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Sleek Subject Cover Banner: Height reduced 10% (16 / 8.1), Width increased 8% (margin 10)
          GestureDetector(
            onTap: () => _openSubjectUnits(subjectId, subjectColor, grade),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: 16 / 8.1, // Height reduced by 10%
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      coverUrl.isNotEmpty && coverUrl.startsWith('http')
                          ? Image.network(
                              coverUrl,
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _buildOfflineSubjectCoverArt(
                                title: title,
                                subjectColor: subjectColor,
                                grade: grade,
                                isAm: isAmharic,
                              ),
                              loadingBuilder: (context, child, progress) {
                                if (progress == null) return child;
                                return _buildLoadingCoverArt(
                                  title: title,
                                  subjectColor: subjectColor,
                                  grade: grade,
                                  isAm: isAmharic,
                                );
                              },
                            )
                          : _buildOfflineSubjectCoverArt(
                              title: title,
                              subjectColor: subjectColor,
                              grade: grade,
                              isAm: isAmharic,
                            ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: _buildFavoriteIconWidget('subject_${grade}_$subjectId'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 2. Clean Subject Details & Beautiful Continue Button
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: subjectColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isAmharic ? '$gradeኛ ክፍል' : 'Grade $grade',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: subjectColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isAmharic
                            ? '$unitsCount ምዕራፎች • የቪዲዮ ክፍሎች'
                            : '$unitsCount Units • Video Parts',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tagline,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: subColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _openSubjectUnits(subjectId, subjectColor, grade),
                      icon: Icon(
                        Icons.view_list_rounded,
                        size: 17,
                        color: textColor,
                      ),
                      label: Text(
                        isAmharic ? 'ምዕራፎች' : 'Units',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: isLight ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              subjectColor,
                              subjectColor.withValues(alpha: 0.82),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: subjectColor.withValues(alpha: 0.38),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _openSubjectLessons(subjectId, title, grade),
                            borderRadius: BorderRadius.circular(14),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.play_circle_fill_rounded,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text(
                                      isAmharic ? 'ቀጥል (ወደ ቪዲዮዎች)' : 'Continue',
                                      style: GoogleFonts.plusJakartaSans(
                                        color: Colors.white,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.2,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ],
                              ),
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
        ],
      ),
    );
  }

  Widget _buildLoadingCoverArt({
    required String title,
    required Color subjectColor,
    required int grade,
    required bool isAm,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            subjectColor.withValues(alpha: 0.85),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isAm ? 'ከቨር በመጫን ላይ...' : 'Loading Cover...',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOfflineSubjectCoverArt({
    required String title,
    required Color subjectColor,
    required int grade,
    required bool isAm,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            subjectColor,
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -15,
            bottom: -15,
            child: Icon(
              Icons.auto_stories_rounded,
              size: 140,
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isAm ? '$gradeኛ ክፍል' : 'GRADE $grade',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.verified_rounded, color: Colors.white, size: 12),
                          const SizedBox(width: 4),
                          Text(
                            isAm ? 'ስርዓተ-ትምህርት' : 'CURRICULUM',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isAm
                          ? 'የቪዲዮ ትምህርቶች እና ማብራሪያዎች'
                          : 'Comprehensive Video Curriculum & Matric Prep',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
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

  void _openSubjectLessons(String subjectId, String displayTitle, int grade) {
    _openSubjectUnits(subjectId, _getSubjectColor(subjectId), grade);
  }

  void _openSubjectUnits(String subjectId, Color subjectColor, int grade) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoUnitSelectionScreen(
          grade: grade,
          subject: subjectId,
          subjectColor: subjectColor,
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
        ),
      ),
    );
  }


  /// Individual Grade Section (Grade title, Subject chips, 2 side-by-side video boxes, Continue button)
  Widget _buildGradeVideoFeedSection({
    required int gradeNum,
    required bool isLight,
    required bool isAmharic,
    required Color textColor,
    required Color subColor,
  }) {
    Color primaryColor;
    Color secondaryColor;
    IconData gradeIcon;
    switch (gradeNum) {
      case 9:
        primaryColor = const Color(0xFF2563EB);
        secondaryColor = const Color(0xFF1D4ED8);
        gradeIcon = Icons.school_rounded;
        break;
      case 10:
        primaryColor = const Color(0xFF059669);
        secondaryColor = const Color(0xFF047857);
        gradeIcon = Icons.auto_stories_rounded;
        break;
      case 11:
        primaryColor = const Color(0xFFEA580C);
        secondaryColor = const Color(0xFFC2410C);
        gradeIcon = Icons.science_rounded;
        break;
      case 12:
        primaryColor = const Color(0xFF7C3AED);
        secondaryColor = const Color(0xFF6D28D9);
        gradeIcon = Icons.military_tech_rounded;
        break;
      default:
        primaryColor = const Color(0xFF0284C7);
        secondaryColor = const Color(0xFF0369A1);
        gradeIcon = Icons.school_rounded;
    }

    String currentSubject;
    switch (gradeNum) {
      case 9:
        currentSubject = _videoSubjectGrade9;
        break;
      case 10:
        currentSubject = _videoSubjectGrade10;
        break;
      case 11:
        currentSubject = _videoSubjectGrade11;
        break;
      case 12:
        currentSubject = _videoSubjectGrade12;
        break;
      default:
        currentSubject = 'All';
    }

    final List<Map<String, String>> subjects = [
      {'id': 'All', 'title': isAmharic ? 'ሁሉም' : 'All'},
      {'id': 'Mathematics', 'title': isAmharic ? 'ሂሳብ' : 'Maths'},
      {'id': 'Chemistry', 'title': isAmharic ? 'ኬሚስትሪ' : 'Chemistry'},
      {'id': 'Physics', 'title': isAmharic ? 'ፊዚክስ' : 'Physics'},
      {'id': 'Biology', 'title': isAmharic ? 'ስነ-ህይወት' : 'Biology'},
    ];

    if (gradeNum == 9 || gradeNum == 10) {
      subjects.add({'id': 'Civics', 'title': isAmharic ? 'የዜግነት' : 'Civics'});
      subjects.add({'id': 'English', 'title': isAmharic ? 'እንግሊዝኛ' : 'English'});
    } else {
      subjects.add({'id': 'Agriculture', 'title': isAmharic ? 'ግብርና' : 'Agri'});
      subjects.add({'id': 'Economics', 'title': isAmharic ? 'ኢኮኖሚክስ' : 'Econ'});
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isLight ? Colors.white : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: primaryColor.withValues(alpha: isLight ? 0.25 : 0.45),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: isLight ? 0.06 : 0.16),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Title Row: Grade Badge + Title + See All action
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryColor, secondaryColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withValues(alpha: 0.35),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(gradeIcon, color: Colors.white, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAmharic ? '$gradeNumኛ ክፍል (Grade $gradeNum)' : 'Grade $gradeNum',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    Text(
                      isAmharic
                          ? 'የትምህርት ቪዲዮዎች • በስልክ ሜሞሪ ማውረድ ይቻላል'
                          : 'Curriculum Video Lessons • Offline Available',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),

              // See All System (Links directly to Unit selection & video playback)
              InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => VideoUnitSelectionScreen(
                        grade: gradeNum,
                        subject: currentSubject,
                        subjectColor: primaryColor,
                        isDarkMode: !isLight,
                        languageCode: widget.languageCode,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isAmharic ? 'ሁሉንም እይ' : 'See All',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.arrow_forward_ios_rounded, size: 11, color: primaryColor),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // 2. Subject Filter Horizontal Chips (Maths, Chemistry, Physics...)
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: subjects.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final subj = subjects[index];
                final bool isSelected = currentSubject == subj['id'];
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      switch (gradeNum) {
                        case 9:
                          _videoSubjectGrade9 = subj['id']!;
                          break;
                        case 10:
                          _videoSubjectGrade10 = subj['id']!;
                          break;
                        case 11:
                          _videoSubjectGrade11 = subj['id']!;
                          break;
                        case 12:
                          _videoSubjectGrade12 = subj['id']!;
                          break;
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? primaryColor
                          : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A)),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? primaryColor
                            : (isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: primaryColor.withValues(alpha: 0.3),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        subj['title']!,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : (isLight ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // 3. Two Side-by-Side Video Boxes (App Tutorial Style)
          FutureBuilder<List<VideoModel>>(
            future: VideoService.fetchVideos(
              grade: gradeNum,
              subject: currentSubject == 'All' ? null : currentSubject,
            ),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return SizedBox(
                  height: 180,
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: primaryColor,
                    ),
                  ),
                );
              }

              final videos = snapshot.data ?? [];
              if (videos.isEmpty) {
                return Container(
                  height: 90,
                  decoration: BoxDecoration(
                    color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      isAmharic ? 'ለዚህ ትምህርት ቪዲዮ በቅርቡ ይጫናል' : 'Videos coming soon for this subject',
                      style: TextStyle(fontSize: 12, color: subColor),
                    ),
                  ),
                );
              }

              // Display 2 side-by-side videos
              final video1 = videos.first;
              final video2 = videos.length > 1 ? videos[1] : videos.first;

              return Row(
                children: [
                  Expanded(
                    child: _buildAppTutorialStyleVideoBox(
                      video: video1,
                      isLight: isLight,
                      isAmharic: isAmharic,
                      textColor: textColor,
                      subColor: subColor,
                      gradeColor: primaryColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildAppTutorialStyleVideoBox(
                      video: video2,
                      isLight: isLight,
                      isAmharic: isAmharic,
                      textColor: textColor,
                      subColor: subColor,
                      gradeColor: primaryColor,
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 12),

          // 4. Continue Button (Leads to full Unit selection & videos)
          InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VideoUnitSelectionScreen(
                    grade: gradeNum,
                    subject: currentSubject,
                    subjectColor: primaryColor,
                    isDarkMode: !isLight,
                    languageCode: widget.languageCode,
                  ),
                ),
              );
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [primaryColor, secondaryColor],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: primaryColor.withValues(alpha: 0.28),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.playlist_play_rounded, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isAmharic
                          ? 'ወደ $gradeNumኛ ክፍል ዩኒቶች እና ቪዲዮዎች ይቀጥሉ (Continue)'
                          : 'Continue to Grade $gradeNum Units & Videos',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 14),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// App Tutorial Style Side-by-Side Video Card with Database Thumbnail, Offline Download & Play
  Widget _buildAppTutorialStyleVideoBox({
    required VideoModel video,
    required bool isLight,
    required bool isAmharic,
    required Color textColor,
    required Color subColor,
    required Color gradeColor,
  }) {
    final bool isDownloaded = _homeDownloadedVideoIds.contains(video.id) || video.isOfflineDownloaded;
    final bool isDownloading = _homeDownloadingVideoIds.contains(video.id);

    return Container(
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDownloaded
              ? const Color(0xFF10B981).withValues(alpha: 0.7)
              : (isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
          width: isDownloaded ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.18),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Thumbnail Box with DB image / Cache / Shimmer
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
            child: SizedBox(
              height: 94,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildFeedCardThumbnail(video, isLight, isAmharic, subColor, gradeColor),

                  // Dark overlay
                  Container(
                    color: Colors.black.withValues(alpha: 0.3),
                  ),

                  // Center Play Action
                  Center(
                    child: InkWell(
                      onTap: () => _playHomeFeedVideo(video),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.95),
                          shape: BoxShape.circle,
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black38,
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),

                  // Top-Left: Subject & Unit Badge
                  Positioned(
                    top: 5,
                    left: 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        '${video.subject} • U${video.unitNumber}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),

                  // Top-Right: Duration
                  Positioned(
                    top: 5,
                    right: 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        video.durationText ?? '15m',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),

                  // Bottom-Right: Download Action
                  Positioned(
                    bottom: 5,
                    right: 5,
                    child: isDownloading
                        ? Container(
                            width: 24,
                            height: 24,
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.black87,
                              shape: BoxShape.circle,
                            ),
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF0284C7),
                            ),
                          )
                        : InkWell(
                            onTap: () => _downloadHomeFeedVideo(video),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: isDownloaded
                                    ? const Color(0xFF10B981)
                                    : Colors.black.withValues(alpha: 0.75),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isDownloaded
                                    ? Icons.check_circle_rounded
                                    : Icons.download_rounded,
                                color: Colors.white,
                                size: 13,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),

          // 2. Video Title & Part Details
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isAmharic ? 'ክፍል ${video.partNumber}' : 'Part ${video.partNumber}',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: gradeColor,
                      ),
                    ),
                    if (isDownloaded)
                      const Row(
                        children: [
                          Icon(Icons.offline_pin_rounded, size: 10, color: Color(0xFF10B981)),
                          SizedBox(width: 2),
                          Text(
                            'Offline',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedCardThumbnail(
    VideoModel video,
    bool isLight,
    bool isAmharic,
    Color subColor,
    Color gradeColor,
  ) {
    // Check local file if downloaded
    if (!kIsWeb && video.thumbnailUrl.isNotEmpty && (video.thumbnailUrl.startsWith('/') || video.thumbnailUrl.startsWith('file://'))) {
      final file = File(video.thumbnailUrl.replaceFirst('file://', ''));
      if (file.existsSync()) {
        return Image.file(file, fit: BoxFit.cover);
      }
    }

    if (video.thumbnailUrl.isNotEmpty && video.thumbnailUrl.startsWith('http')) {
      return Image.network(
        video.thumbnailUrl,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            color: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 1.8, color: gradeColor),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isAmharic ? 'ምስል በመጫን ላይ...' : 'Loading image...',
                    style: TextStyle(fontSize: 8, color: subColor),
                  ),
                ],
              ),
            ),
          );
        },
        errorBuilder: (_, __, ___) => _buildPlaceholderFeedThumbnail(video, gradeColor),
      );
    }

    return _buildPlaceholderFeedThumbnail(video, gradeColor);
  }

  Widget _buildPlaceholderFeedThumbnail(VideoModel video, Color gradeColor) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [gradeColor.withValues(alpha: 0.8), const Color(0xFF0F172A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.school_rounded, size: 22, color: Colors.white60),
            const SizedBox(height: 2),
            Text(
              video.subject,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _playHomeFeedVideo(VideoModel video) async {
    final bool isUnlocked = video.isUnlocked ||
        video.unitNumber <= 1 ||
        SubscriptionService.isGradeUnlockedSync(video.grade, subject: video.subject);

    if (!isUnlocked) {
      LockedUnitPaywallDialog.show(
        context,
        grade: video.grade,
        subject: video.subject,
        unitNumber: video.unitNumber,
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
      );
      return;
    }

    final sessionValid = await SessionGuard.validateBeforeAction(context);
    if (!sessionValid || !mounted) return;

    // Check local file
    if (!kIsWeb && video.localFilePath != null && video.localFilePath!.isNotEmpty) {
      final file = File(video.localFilePath!);
      if (file.existsSync()) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FullscreenVideoPlayerScreen(
              videoUrl: video.localFilePath!,
              title: video.title,
              isDarkMode: widget.isDarkMode,
              languageCode: widget.languageCode,
            ),
          ),
        );
        return;
      }
    }

    if ((video.videoUrl ?? '').isEmpty && video.youtubeVideoId.isEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => VideoComingSoonScreen(
            isDarkMode: !widget.isDarkMode,
            languageCode: widget.languageCode,
          ),
        ),
      );
      return;
    }

    YouTubeVideoPlayerDialog.show(
      context,
      video: video,
      isDarkMode: !widget.isDarkMode,
      languageCode: widget.languageCode,
    );
  }

  Future<void> _downloadHomeFeedVideo(VideoModel video) async {
    if (_homeDownloadingVideoIds.contains(video.id)) return;

    final bool isAm = widget.languageCode == 'am';

    setState(() {
      _homeDownloadingVideoIds.add(video.id);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isAm
                    ? 'ቪዲዮው በከፍተኛ ፍጥነት በመውረድ ላይ ነው...'
                    : 'Downloading video offline at high speed...',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 2),
        backgroundColor: const Color(0xFF0284C7),
      ),
    );

    try {
      await OfflineManager.downloadAndSaveVideo(video);

      if (mounted) {
        setState(() {
          _homeDownloadingVideoIds.remove(video.id);
          _homeDownloadedVideoIds.add(video.id);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isAm
                        ? 'ቪዲዮው በተሳካ ሁኔታ ወርዷል! ያለ ኢንተርኔት መመልከት ይችላሉ።'
                        : 'Video downloaded successfully for offline use!',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _homeDownloadingVideoIds.remove(video.id);
        });
      }
    }
  }

  /// Full-width wide Grade Card for video tab landing
  Widget _buildGradeVideoLandingCard({
    required int gradeNum,
    required bool isLight,
    required bool isAmharic,
  }) {
    Color primaryColor;
    Color secondaryColor;
    IconData icon;
    String title;
    String subtitle;
    List<String> subjectTags;

    switch (gradeNum) {
      case 9:
        primaryColor = const Color(0xFF2563EB);
        secondaryColor = const Color(0xFF1D4ED8);
        icon = Icons.school_rounded;
        title = isAmharic ? '9ኛ ክፍል (Grade 9)' : 'Grade 9 Curriculum';
        subtitle = isAmharic
            ? 'የ9ኛ ክፍል የቪዲዮ ትምህርቶች፣ ዩኒት ማብራሪያዎች እና የፈተና ጥያቄዎች'
            : 'Grade 9 unit walkthroughs, formula derivations, and practice solutions.';
        subjectTags = ['Mathematics', 'Physics', 'Chemistry', 'Biology', 'Civics', 'English'];
        break;
      case 10:
        primaryColor = const Color(0xFF059669);
        secondaryColor = const Color(0xFF047857);
        icon = Icons.auto_stories_rounded;
        title = isAmharic ? '10ኛ ክፍል (Grade 10)' : 'Grade 10 Curriculum';
        subtitle = isAmharic
            ? 'ለማትሪክ መሠረት የሚሆኑ ሙሉ የትምህርት ክፍሎች በቪዲዮ ማብራሪያ'
            : 'Foundational lessons and matric preparation with verified problem walkthroughs.';
        subjectTags = ['Mathematics', 'Physics', 'Chemistry', 'Biology', 'Civics', 'English'];
        break;
      case 11:
        primaryColor = const Color(0xFFD97706);
        secondaryColor = const Color(0xFFB45309);
        icon = Icons.science_rounded;
        title = isAmharic ? '11ኛ ክፍል (Grade 11)' : 'Grade 11 Curriculum';
        subtitle = isAmharic
            ? 'የተፈጥሮ እና ማህበራዊ ሳይንስ የዩኒት ማብራሪያዎች እና ማጠቃለያዎች'
            : 'Natural & Social Science advanced unit breakdowns and key concepts.';
        subjectTags = ['Mathematics', 'Physics', 'Chemistry', 'Biology', 'Agriculture', 'Civics'];
        break;
      case 12:
        primaryColor = const Color(0xFF7C3AED);
        secondaryColor = const Color(0xFF6D28D9);
        icon = Icons.military_tech_rounded;
        title = isAmharic ? '12ኛ ክፍል (Grade 12)' : 'Grade 12 Curriculum';
        subtitle = isAmharic
            ? 'የማትሪክ ፈተና ዝግጅት፣ የሞዴል ፈተናዎች ትንታኔ እና ሙሉ አሰራር'
            : 'National Matric Exam mastery, model tests analysis, and solved questions.';
        subjectTags = ['Mathematics', 'Physics', 'Chemistry', 'Biology', 'Agriculture', 'Economics'];
        break;
      default:
        primaryColor = const Color(0xFF2563EB);
        secondaryColor = const Color(0xFF1D4ED8);
        icon = Icons.school_rounded;
        title = 'Grade $gradeNum';
        subtitle = 'Curriculum video lessons';
        subjectTags = ['Mathematics', 'Physics', 'Chemistry'];
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isLight ? Colors.white : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: primaryColor.withValues(alpha: isLight ? 0.3 : 0.5),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: isLight ? 0.09 : 0.22),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          splashColor: const Color(0xFF00BFFF).withValues(alpha: 0.08),
          highlightColor: Colors.transparent,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => VideoSubjectSelectionScreen(
                  grade: gradeNum,
                  isDarkMode: !isLight,
                  languageCode: widget.languageCode,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Icon + Grade Title + Lesson Count
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [primaryColor, secondaryColor],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: primaryColor.withValues(alpha: 0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        icon,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: isLight ? const Color(0xFF0F172A) : Colors.white,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: primaryColor.withValues(alpha: isLight ? 0.12 : 0.25),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isAmharic ? '48+ ቪዲዮዎች' : '48+ Lessons',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: primaryColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Subject Badges Preview
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: subjectTags.map((subj) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                        ),
                      ),
                      child: Text(
                        subj,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isLight ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 14),

                // Bottom Call To Action
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primaryColor, secondaryColor],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        isAmharic
                            ? '$gradeNumኛ ክፍል ቪዲዮዎችን ይመልከቱ'
                            : 'Explore Grade $gradeNum Video Lessons',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 16),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVideosScreenTab(bool isLight) {
    final bool isAmharic = widget.languageCode == 'am';
    final Color textColor =
        isLight ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    final List<Map<String, String>> subjects = [
      {'id': 'All', 'title': isAmharic ? 'ሁሉም' : 'All'},
      {'id': 'Mathematics', 'title': isAmharic ? 'ሂሳብ' : 'Mathematics'},
      {'id': 'Physics', 'title': isAmharic ? 'ፊዚክስ' : 'Physics'},
      {'id': 'Chemistry', 'title': isAmharic ? 'ኬሚስትሪ' : 'Chemistry'},
      {'id': 'Biology', 'title': isAmharic ? 'ስነ-ህይወት' : 'Biology'},
    ];

    final int currentGrade = _selectedGradeForVideosTab ?? 9;

    if (currentGrade == 9 || currentGrade == 10) {
      subjects.add({'id': 'Civics', 'title': isAmharic ? 'የዜግነት ትምህርት' : 'Civics'});
    }
    if (currentGrade == 11 || currentGrade == 12) {
      subjects.add({'id': 'Agriculture', 'title': isAmharic ? 'ግብርና' : 'Agriculture'});
    }

    subjects.addAll([
      {'id': 'Geography', 'title': isAmharic ? 'ጂኦግራፊ' : 'Geography'},
      {'id': 'History', 'title': isAmharic ? 'ታሪክ' : 'History'},
      {'id': 'Economics', 'title': isAmharic ? 'ኢኮኖሚክስ' : 'Economics'},
      {'id': 'ICT', 'title': isAmharic ? 'ኢንፎርሜሽን ቴክኖሎጂ (ICT)' : 'ICT'},
    ]);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // CONDITIONAL CONTENT:
                  // IF NO GRADE SELECTED -> Prominent Grade Exploration lifted to top
                  if (_selectedGradeForVideosTab == null) ...[
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.video_library_rounded, size: 20, color: Color(0xFFEF4444)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAmharic ? 'ክፍልዎን ይምረጡ (የቪዲዮ ትምህርቶች)' : 'Explore Grades • Video Lessons',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: textColor,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAmharic
                                    ? 'የትምህርት ዓይነት እና የዩኒት ማብራሪያዎችን ለመመልከት ክፍልዎን ይምረጡ'
                                    : 'Choose your grade to explore subjects, units, and video walkthroughs.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: subColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _buildGradeVideoLandingCard(gradeNum: 9, isLight: isLight, isAmharic: isAmharic),
                    _buildGradeVideoLandingCard(gradeNum: 10, isLight: isLight, isAmharic: isAmharic),
                    _buildGradeVideoLandingCard(gradeNum: 11, isLight: isLight, isAmharic: isAmharic),
                    _buildGradeVideoLandingCard(gradeNum: 12, isLight: isLight, isAmharic: isAmharic),
                  ] else ...[
                    // IF GRADE IS SELECTED -> Show Grade Header + Quick switcher + Subject + Unit Selectors
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: isLight ? Colors.white : const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                        ),
                      ),
                      child: Row(
                        children: [
                          InkWell(
                            onTap: () {
                              setState(() {
                                _selectedGradeForVideosTab = null;
                              });
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0x1F0284C7),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.arrow_back_rounded, size: 15, color: Color(0xFF0284C7)),
                                  const SizedBox(width: 4),
                                  Text(
                                    isAmharic ? 'ወደ ክፍሎች' : 'All Grades',
                                    style: const TextStyle(
                                      color: Color(0xFF0284C7),
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0x1FEF4444),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.school_rounded, size: 14, color: Color(0xFFEF4444)),
                                const SizedBox(width: 5),
                                Text(
                                  isAmharic ? '$_selectedGradeForVideosTabኛ ክፍል' : 'Grade $_selectedGradeForVideosTab',
                                  style: const TextStyle(
                                    color: Color(0xFFEF4444),
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Quick switcher for grades
                    _buildUnifiedSegmentedGradeSelectorForVideos(isLight),

                    const SizedBox(height: 10),

                    // Subject Horizontal Filter Chips
                    SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemCount: subjects.length,
                        separatorBuilder: (context, index) => const SizedBox(width: 6),
                        itemBuilder: (context, index) {
                          final item = subjects[index];
                          final bool isSelected =
                              _selectedSubjectForVideosTab == item['id'];
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedSubjectForVideosTab = item['id']!;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFFEF4444)
                                    : (isLight ? Colors.white : const Color(0xFF1E293B)),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFFEF4444)
                                      : (isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
                                ),
                                boxShadow: isSelected
                                    ? const [
                                        BoxShadow(
                                          color: Color(0x40EF4444),
                                          blurRadius: 6,
                                          offset: Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Center(
                                child: Text(
                                  item['title']!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                    color: isSelected
                                        ? Colors.white
                                        : (isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8)),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Unit Filter Horizontal Pills
                    SizedBox(
                      height: 34,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        children: [
                          _buildUnitFilterChip(
                            unitNum: 0,
                            label: isAmharic ? 'ሁሉም ክፍሎች (All)' : 'All Units',
                            isSelected: _selectedUnitForVideosTab == 0,
                            isLight: isLight,
                          ),
                          ...List.generate(6, (index) {
                            final unitNum = index + 1;
                            return _buildUnitFilterChip(
                              unitNum: unitNum,
                              label: isAmharic ? 'ክፍል $unitNum (Unit $unitNum)' : 'Unit $unitNum',
                              isSelected: _selectedUnitForVideosTab == unitNum,
                              isLight: isLight,
                            );
                          }),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
          ),

          // Videos Stream / Future Builder with Unit Filtering (Only if grade selected)
          if (_selectedGradeForVideosTab != null)
            FutureBuilder<List<VideoModel>>(
              future: VideoService.fetchVideos(
                grade: _selectedGradeForVideosTab!,
                subject: _selectedSubjectForVideosTab == 'All'
                    ? null
                    : _selectedSubjectForVideosTab,
                unit: _selectedUnitForVideosTab == 0 ? null : _selectedUnitForVideosTab,
              ),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFFEF4444),
                    ),
                  ),
                );
              }

              final videos = snapshot.data ?? [];

              if (videos.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.play_lesson_rounded,
                              size: 40,
                              color: Color(0xFFEF4444),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            isAmharic
                                ? 'ለዚህ ክፍል እና Unit ቪዲዮ በቅርቡ ይጫናል'
                                : 'Video lessons for this unit coming soon!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isAmharic
                                ? 'በቴሌግራም አድሚኑን በማነጋገር የፈለጉትን ትምህርት መጠየቅ ይችላሉ።'
                                : 'You can request this specific lesson directly from our academic team on Telegram.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: subColor,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 18),
                          ElevatedButton.icon(
                            onPressed: () async {
                              final unitStr = _selectedUnitForVideosTab > 0 ? 'Unit $_selectedUnitForVideosTab' : '';
                              final msg = Uri.encodeComponent(
                                  'ሰላም ኢትዮ ኮንሰፕት ሴንተር አድሚን፣ Grade $_selectedGradeForVideosTab $_selectedSubjectForVideosTab $unitStr ቪዲዮ እንዲጫንልኝ እፈልጋለሁ።');
                              final uri = Uri.parse('https://t.me/smart_x_help?text=$msg');
                              if (await canLaunchUrl(uri)) {
                                await launchUrl(uri, mode: LaunchMode.externalApplication);
                              }
                            },
                            icon: const Icon(Icons.support_agent_rounded, size: 18),
                            label: Text(
                              isAmharic ? 'አድሚኑን ያግኙ (Contact Admin)' : 'Contact Admin',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0284C7),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              // When 'All' subjects is selected, render the 16:9 Subject Cover Page
              // (Pure 16:9 Subject Cover Banners from database cover_image_url, no inline video player)
              if (_selectedSubjectForVideosTab == 'All' && _selectedUnitForVideosTab == 0) {
                final Map<String, List<VideoModel>> groupedBySubject = {};
                for (final v in videos) {
                  groupedBySubject.putIfAbsent(v.subject, () => []).add(v);
                }
                final subjectKeys = groupedBySubject.keys.toList();

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final subjName = subjectKeys[index];
                        final subjVideos = groupedBySubject[subjName]!;
                        return _buildSubjectCoverBannerCard(
                          grade: _selectedGradeForVideosTab!,
                          subject: subjName,
                          subjectVideos: subjVideos,
                          isLight: isLight,
                          isAmharic: isAmharic,
                          textColor: textColor,
                          subColor: subColor,
                        );
                      },
                      childCount: subjectKeys.length,
                    ),
                  ),
                );
              }

              return SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final video = videos[index];
                      return _buildCompactVideoCard(
                        video: video,
                        isLight: isLight,
                        isAmharic: isAmharic,
                        textColor: textColor,
                        subColor: subColor,
                      );
                    },
                    childCount: videos.length,
                  ),
                ),
              );
            },
          ),

          const SliverToBoxAdapter(
            child: SizedBox(height: 36),
          ),
        ],
      ),
    );
  }

  Widget _buildUnitFilterChip({
    required int unitNum,
    required String label,
    required bool isSelected,
    required bool isLight,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedUnitForVideosTab = unitNum;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF0284C7)
                : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF0284C7)
                  : (isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected
                    ? Colors.white
                    : (isLight ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 16:9 Subject Cover Banner Card (Zero inner shadow, pure BoxFit.cover image from DB cover_image_url, Continue button -> Video Parts & YouTube Watch Page)
  Widget _buildSubjectCoverBannerCard({
    required int grade,
    required String subject,
    required List<VideoModel> subjectVideos,
    required bool isLight,
    required bool isAmharic,
    required Color textColor,
    required Color subColor,
  }) {
    final VideoModel firstVideo = subjectVideos.first;
    final String coverUrl = firstVideo.effectiveCoverUrl;
    final Set<int> uniqueUnits = subjectVideos.map((v) => v.unitNumber).toSet();
    final int downloadedCount = subjectVideos
        .where((v) => v.isOfflineDownloaded || OfflineManager.isDownloadedSync(v.id))
        .length;

    final Map<String, String> amSubjectMap = {
      'Mathematics': 'ሂሳብ',
      'Physics': 'ፊዚክስ',
      'Chemistry': 'ኬሚስትሪ',
      'Biology': 'ስነ-ህይወት',
      'Civics': 'የዜግነት ትምህርት',
      'English': 'እንግሊዝኛ',
      'Geography': 'ጂኦግራፊ',
      'History': 'ታሪክ',
      'Economics': 'ኢኮኖሚክስ',
      'Agriculture': 'ግብርና',
      'ICT': 'አይሲቲ (ICT)',
    };
    final String amTitle = amSubjectMap[subject] ?? subject;

    Color accentColor = const Color(0xFF2563EB);
    final sLower = subject.toLowerCase();
    if (sLower.contains('phys')) {
      accentColor = const Color(0xFFDC2626);
    } else if (sLower.contains('chem')) {
      accentColor = const Color(0xFFEA580C);
    } else if (sLower.contains('bio')) {
      accentColor = const Color(0xFF059669);
    } else if (sLower.contains('eng')) {
      accentColor = const Color(0xFF7C3AED);
    } else if (sLower.contains('econ')) {
      accentColor = const Color(0xFF0284C7);
    } else if (sLower.contains('geog')) {
      accentColor = const Color(0xFF0D9488);
    } else if (sLower.contains('hist')) {
      accentColor = const Color(0xFFD97706);
    }

    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    void openVideoPartsWatchPage() {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => VideoLessonScreen(
            grade: grade,
            subject: subject,
            unitNumber: 1,
            unitTitle: isAmharic ? 'ምዕራፍ 1 • $amTitle' : 'Unit 1 • $subject',
            isDarkMode: widget.isDarkMode,
            languageCode: widget.languageCode,
            initialVideo: firstVideo,
          ),
        ),
      ).then((_) {
        if (mounted) setState(() {});
      });
    }

    void openUnitsCoverPage() {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => VideoUnitSelectionScreen(
            grade: grade,
            subject: subject,
            subjectColor: accentColor,
            isDarkMode: widget.isDarkMode,
            languageCode: widget.languageCode,
          ),
        ),
      ).then((_) {
        if (mounted) setState(() {});
      });
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.05 : 0.22),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: openVideoPartsWatchPage,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Sleek Subject Banner: Height reduced 10% (16 / 8.1)
              AspectRatio(
                aspectRatio: 16 / 8.1,
                child: (!kIsWeb &&
                        firstVideo.localThumbnailPath != null &&
                        firstVideo.localThumbnailPath!.isNotEmpty &&
                        File(firstVideo.localThumbnailPath!).existsSync())
                    ? Image.file(
                        File(firstVideo.localThumbnailPath!),
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => (coverUrl.isNotEmpty && coverUrl.startsWith('http'))
                            ? Image.network(
                                coverUrl,
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  color: accentColor,
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.menu_book_rounded,
                                    color: Colors.white,
                                    size: 48,
                                  ),
                                ),
                              )
                            : Container(
                                color: accentColor,
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.menu_book_rounded,
                                  color: Colors.white,
                                  size: 48,
                                ),
                              ),
                      )
                    : (coverUrl.isNotEmpty && coverUrl.startsWith('http'))
                        ? Image.network(
                            coverUrl,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            errorBuilder: (_, __, ___) => Container(
                              color: accentColor,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.menu_book_rounded,
                                color: Colors.white,
                                size: 48,
                              ),
                            ),
                          )
                        : Container(
                            color: accentColor,
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.menu_book_rounded,
                              color: Colors.white,
                              size: 48,
                            ),
                          ),
              ),

              // 2. Clean Subject Cover Footer with Units & Prominent "Continue" Button
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isAmharic
                                ? 'ክፍል $grade • የትምህርት ሽፋን'
                                : 'GRADE $grade • SUBJECT COVER',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: accentColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isAmharic
                                ? '${uniqueUnits.length} ምዕራፎች • ${subjectVideos.length} የቪዲዮ ክፍሎች'
                                : '${uniqueUnits.length} Units • ${subjectVideos.length} Video Parts',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0284C7),
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (downloadedCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.offline_pin_rounded, size: 12, color: Color(0xFF10B981)),
                                const SizedBox(width: 3),
                                Text(
                                  '$downloadedCount Offline',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF10B981),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isAmharic ? '$amTitle ($subject)' : '$subject ($amTitle)',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isAmharic
                          ? 'ሙሉ የ$amTitle የቪዲዮ ክፍሎች (Part 1, Part 2...)፣ ማስታወሻዎች እና ከመስመር ውጭ ማውረጃ'
                          : 'Complete $subject video parts playlist, study notes & offline video downloads',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: subColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        // Browse Units Cover Page button
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: openUnitsCoverPage,
                            icon: Icon(Icons.view_module_rounded, size: 16, color: accentColor),
                            label: Text(
                              isAmharic ? 'ምዕራፎች (Units)' : 'Browse Units',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: borderColor),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Prominent "Continue" button -> opens YouTube Watch & Video Parts page
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: openVideoPartsWatchPage,
                            icon: const Icon(Icons.play_circle_fill_rounded, size: 17, color: Colors.white),
                            label: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  isAmharic ? 'ቀጥል (Continue)' : 'Continue',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.arrow_forward_rounded, size: 14, color: Colors.white),
                              ],
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accentColor,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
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
      ),
    );
  }

  /// Compact, refined in-app video card (Strictly stays inside Mobile Application)
  Widget _buildCompactVideoCard({
    required VideoModel video,
    required bool isLight,
    required bool isAmharic,
    required Color textColor,
    required Color subColor,
  }) {
    return _InteractiveVideoCard(
      video: video,
      isLight: isLight,
      isAmharic: isAmharic,
      textColor: textColor,
      subColor: subColor,
    );
  }

  Widget _oldBuildCompactVideoCard({
    required VideoModel video,
    required bool isLight,
    required bool isAmharic,
    required Color textColor,
    required Color subColor,
  }) {
    final bool isUnitFree = video.unitNumber <= 1;
    final bool isUnlocked = isUnitFree ||
        SubscriptionService.isUnitAccessibleSync(video.grade, video.unitNumber,
            subject: video.subject);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isLight ? Colors.white : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: !isUnlocked
              ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
              : (isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          splashColor: const Color(0xFF00BFFF).withValues(alpha: 0.08),
          highlightColor: Colors.transparent,
          onTap: () {
            if (!isUnlocked) {
              AccountUpgradeDialog.show(
                context,
                isDarkMode: widget.isDarkMode,
                languageCode: widget.languageCode,
                initialGrade: video.grade,
                onSuccess: () {
                  if (mounted) setState(() {});
                },
              );
            } else {
              YouTubeVideoPlayerDialog.show(
                context,
                video: video,
                isDarkMode: widget.isDarkMode,
                languageCode: widget.languageCode,
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Compact 16:9 Thumbnail
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 110,
                    height: 72,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        (video.thumbnailUrl.isNotEmpty && video.thumbnailUrl.startsWith('http'))
                            ? Image.network(
                                video.thumbnailUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  color: const Color(0xFF0F172A),
                                  child: Center(
                                    child: Icon(
                                      !isUnlocked ? Icons.lock_rounded : Icons.play_circle_fill_rounded,
                                      size: 28,
                                      color: !isUnlocked ? const Color(0xFFF59E0B) : const Color(0xFFEF4444),
                                    ),
                                  ),
                                ),
                              )
                            : Container(
                                color: const Color(0xFF0F172A),
                                child: Center(
                                  child: Icon(
                                    !isUnlocked ? Icons.lock_rounded : Icons.play_circle_fill_rounded,
                                    size: 28,
                                    color: !isUnlocked ? const Color(0xFFF59E0B) : const Color(0xFFEF4444),
                                  ),
                                ),
                              ),
                        Container(
                          color: Colors.black.withValues(alpha: 0.25),
                        ),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: !isUnlocked
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFFEF4444),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              !isUnlocked ? Icons.lock_rounded : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                        if (video.durationText != null)
                          Positioned(
                            bottom: 3,
                            right: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                video.durationText!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Video Meta details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0284C7).withValues(alpha: isLight ? 0.12 : 0.25),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'G-${video.grade} • ${video.subject}',
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0284C7),
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF8B5CF6).withValues(alpha: isLight ? 0.12 : 0.25),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Unit ${video.unitNumber}',
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF8B5CF6),
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: isLight ? 0.12 : 0.25),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              isAmharic ? 'ክፍልፋይ ${video.partNumber}' : 'Part ${video.partNumber}',
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF10B981),
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (!isUnlocked)
                            const Icon(Icons.lock_rounded, size: 13, color: Color(0xFFD97706))
                          else
                            const Icon(Icons.play_circle_filled_rounded, size: 14, color: Color(0xFF10B981)),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        video.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: !isUnlocked
                                  ? const Color(0xFFD97706).withValues(alpha: isLight ? 0.12 : 0.25)
                                  : const Color(0xFFEF4444).withValues(alpha: isLight ? 0.12 : 0.25),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: !isUnlocked
                                    ? const Color(0xFFD97706).withValues(alpha: 0.3)
                                    : const Color(0xFFEF4444).withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  !isUnlocked ? Icons.lock_outline_rounded : Icons.play_arrow_rounded,
                                  size: 13,
                                  color: !isUnlocked ? const Color(0xFFD97706) : const Color(0xFFEF4444),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  !isUnlocked
                                      ? (isAmharic ? 'የተቆለፈ • ክፈት' : 'Locked • Unlock')
                                      : (isAmharic ? 'ቪዲዮውን ይመልከቱ' : 'Watch Video'),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    color: !isUnlocked ? const Color(0xFFD97706) : const Color(0xFFEF4444),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 12,
                                  color: !isUnlocked ? const Color(0xFFD97706) : const Color(0xFFEF4444),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () async {
                              final msg = Uri.encodeComponent(
                                  'ሰላም ኢትዮ ኮንሰፕት ሴንተር አድሚን፣ ስለ Grade ${video.grade} ${video.subject} Unit ${video.unitNumber} (${video.title}) ጥያቄ አለኝ።');
                              final uri = Uri.parse('https://t.me/smart_x_help?text=$msg');
                              if (await canLaunchUrl(uri)) {
                                await launchUrl(uri, mode: LaunchMode.externalApplication);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.telegram_rounded, size: 12, color: Color(0xFF0284C7)),
                                  const SizedBox(width: 3),
                                  Text(
                                    isAmharic ? 'ጥያቄ' : 'Ask',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0284C7),
                                    ),
                                  ),
                                ],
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
        ),
      ),
    );
  }

  Widget _buildUnifiedSegmentedGradeSelectorForVideos(bool isLight) {
    final List<int> grades = [9, 10, 11, 12];

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFEFF3F8) : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(22.0),
        border: Border.all(
          color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          width: 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Row(
          children: grades.map((gradeNum) {
            final bool isSelected = _selectedGradeForVideosTab == gradeNum;
            final String title = widget.languageCode == 'en' ? 'G-$gradeNum' : 'ክ-$gradeNum';
            const Color activeColor = Color(0xFFEF4444);

            return Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedGradeForVideosTab = gradeNum;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: isSelected ? activeColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(18.0),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: activeColor.withValues(alpha: 0.3),
                              blurRadius: 10.0,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                      color: isSelected
                          ? Colors.white
                          : (isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8)),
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
            // Academic Library Header
            Padding(
              padding: const EdgeInsets.only(top: 4.0, bottom: 12.0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.28),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAmharic ? 'የትምህርት ላይብረሪ' : 'Academic Library',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: isLight ? const Color(0xFF0F172A) : Colors.white,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isAmharic
                              ? 'የስርዓተ-ትምህርት አጫጭር ማስታወሻዎች እና ፈተናዎች'
                              : 'Curriculum short notes & practice quizzes',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: subColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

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

  Widget _buildDrawerSkillsBox(bool isLight) {
    final bool isAm = widget.languageCode == 'am';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.pop(context);
            setState(() {
              _currentIndex = 1; // Video Lessons & Skills
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  isAm ? 'የክህሎትና ተግባራዊ ኮርሶች (Skills Hub) ተከፍቷል' : 'Skills & Practical Hub opened',
                ),
                backgroundColor: const Color(0xFF6366F1),
                duration: const Duration(seconds: 2),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.35),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            isAm ? 'ክህሎቶች (Skills)' : 'Skills Hub',
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'HOT',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAm ? 'ተግባራዊ እውቀትና ኮርሶች' : 'Practical Tech & Projects',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Colors.white70,
                  size: 14,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerGradeCard({
    required int grade,
    required Color accentColor,
    required IconData icon,
    required bool isLight,
  }) {
    final bool isSelected = _selectedGradeForLibraryTab == grade;
    final bool isAm = widget.languageCode == 'am';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedGradeForLibraryTab = grade;
            _selectedGradeForVideosTab = grade;
          });
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isAm ? '$gradeኛ ክፍል ተመርጧል' : 'Grade $grade selected',
              ),
              backgroundColor: accentColor,
              duration: const Duration(seconds: 1),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: isSelected
                ? accentColor.withValues(alpha: isLight ? 0.12 : 0.22)
                : (isLight ? Colors.white : const Color(0xFF1E293B)),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? accentColor
                  : (isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
              width: isSelected ? 2.0 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: accentColor.withValues(alpha: 0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.15),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6.5),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: isSelected ? 0.25 : 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      icon,
                      size: 17,
                      color: accentColor,
                    ),
                  ),
                  if (isSelected)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: accentColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '✓ Active',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                'Grade $grade',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: isSelected
                      ? accentColor
                      : (isLight ? const Color(0xFF0F172A) : Colors.white),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                '$gradeኛ ክፍል',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerQuickNavCard({
    required IconData icon,
    required Color color,
    required String title,
    required bool isLight,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
            decoration: BoxDecoration(
              color: isSelected
                  ? color.withValues(alpha: isLight ? 0.12 : 0.22)
                  : (isLight ? Colors.white : const Color(0xFF1E293B)),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected
                    ? color
                    : (isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
                width: isSelected ? 1.8 : 1.0,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(height: 4),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                    color: isSelected
                        ? color
                        : (isLight ? const Color(0xFF1E293B) : Colors.white),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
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

  Widget _buildDrawerTile({
    required IconData icon,
    required String title,
    String? subtitle,
    Color? iconColor,
    required bool isSelected,
    required bool isLight,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    final effectiveIconColor = iconColor ??
        (isSelected
            ? const Color(0xFF0284C7)
            : (isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8)));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12.0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
            decoration: BoxDecoration(
              color: isSelected
                  ? (isLight
                      ? const Color(0xFF0284C7).withValues(alpha: 0.1)
                      : const Color(0xFF0284C7).withValues(alpha: 0.2))
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12.0),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: effectiveIconColor.withValues(alpha: isLight ? 0.1 : 0.18),
                    borderRadius: BorderRadius.circular(10.0),
                  ),
                  child: Icon(
                    icon,
                    color: effectiveIconColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: isSelected
                              ? const Color(0xFF0284C7)
                              : (isLight ? const Color(0xFF0F172A) : Colors.white),
                          fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                          fontSize: 13.0,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 1.5),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                            fontSize: 11.0,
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

  Widget _buildDrawerExpansionTile({
    required IconData icon,
    required String title,
    required bool isLight,
    required List<Widget> children,
    bool initiallyExpanded = false,
    Widget? trailing,
    Color? iconColor,
  }) {
    final effectiveColor = iconColor ?? (isLight ? const Color(0xFF0284C7) : const Color(0xFF38BDF8));
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 1.0),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.0)),
          collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.0)),
          dense: true,
          visualDensity: const VisualDensity(horizontal: -4, vertical: -3),
          tilePadding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 2.0),
          leading: Icon(
            icon,
            color: effectiveColor,
            size: 20,
          ),
          title: Text(
            title,
            style: TextStyle(
              color: isLight ? const Color(0xFF0F172A) : Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 13.0,
            ),
          ),
          trailing: trailing,
          childrenPadding: const EdgeInsets.only(left: 10.0, right: 4.0, bottom: 6.0, top: 2.0),
          children: children,
        ),
      ),
    );
  }

  Widget _buildDrawerSubTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isLight,
    required VoidCallback onTap,
    Color? accentColor,
  }) {
    final color = accentColor ?? (isLight ? const Color(0xFF0284C7) : const Color(0xFF38BDF8));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9.0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 7.0),
            decoration: BoxDecoration(
              color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A).withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(9.0),
              border: Border.all(
                color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155).withValues(alpha: 0.5),
                width: 0.9,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(5.5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 14, color: color),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w800,
                          color: isLight ? const Color(0xFF1E293B) : Colors.white,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 1.5),
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.0,
                              color: isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 15,
                  color: isLight ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 0. Prominent "Hello Students!" Header & Search Bar - Full bleed to the top!
          _animateItem(
            index: 0,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18.0, 6.0, 18.0, 20.0),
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
            padding: const EdgeInsets.fromLTRB(16.0, 14.0, 16.0, 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search results if student is querying
                if (_homeSearchQuery.isNotEmpty) ...[
            Container(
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
                  // Matching quick shortcuts
                  ...[
                    {'title': 'Mathematics (ሂሳብ)', 'grade': 9, 'type': 'Maths'},
                    {'title': 'Physics (ፊዚክስ)', 'grade': 10, 'type': 'Physics'},
                    {'title': 'Chemistry (ኬሚስትሪ)', 'grade': 11, 'type': 'Chemistry'},
                    {'title': 'Biology (ስነ-ህይወት)', 'grade': 12, 'type': 'Biology'},
                    {'title': 'National Exam & Matric Bank (ማትሪክ)', 'grade': 12, 'type': 'Matric'},
                  ]
                      .where((item) =>
                          item['title'].toString().toLowerCase().contains(_homeSearchQuery) ||
                          item['type'].toString().toLowerCase().contains(_homeSearchQuery))
                      .map((item) => ListTile(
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
                              item['title'] as String,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                            subtitle: Text(
                              'Grade ${item['grade']} • Short notes & Quizzes',
                              style: TextStyle(fontSize: 11, color: subColor),
                            ),
                            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                            onTap: () {
                              _navigateToGradeScreen(item['grade'] as int);
                            },
                          )),
                ],
              ),
            ),
          ],

          // 1. App Feature Display (ImageSliderCarousel)
          _animateItem(
            index: 1,
            child: ImageSliderCarousel(
              isDarkMode: !isLight,
              languageCode: widget.languageCode,
            ),
          ),

          const SizedBox(height: 10.0),

          // 2. Dedicated "How to Start" (እንዴት ልጀምር?) Action Banner (Placed below Carousel & above Grade buttons with White style)
          _animateItem(
            index: 2,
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

          // 3. Section Title: Grade selection
          _animateItem(
            index: 3,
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
                index: 3,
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
                  progress: 0.65,
                  isUnlocked: SubscriptionService.isGradeUnlockedSync(9),
                  imageUrl: 'https://images.unsplash.com/photo-1580582932707-520aed937b7b?q=80&w=600&auto=format&fit=crop',
                ),
              ),
              // Grade 10
              _animateItem(
                index: 4,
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
                  progress: 0.40,
                  isUnlocked: SubscriptionService.isGradeUnlockedSync(10),
                  imageUrl: 'https://images.unsplash.com/photo-1509062522246-3755977927d7?q=80&w=600&auto=format&fit=crop',
                ),
              ),
              // Grade 11
              _animateItem(
                index: 5,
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
                  progress: 0.85,
                  isUnlocked: SubscriptionService.isGradeUnlockedSync(11),
                  imageUrl: 'https://images.unsplash.com/photo-1524178232363-1fb2b075b655?q=80&w=600&auto=format&fit=crop',
                ),
              ),
              // Grade 12
              _animateItem(
                index: 6,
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
                  progress: 0.20,
                  isUnlocked: SubscriptionService.isGradeUnlockedSync(12),
                  imageUrl: 'https://images.unsplash.com/photo-1523050854058-8df90110c9f1?q=80&w=600&auto=format&fit=crop',
                ),
              ),
            ],
          ),

          // 4. Pixel-Perfect New Courses & Video Section matching uploaded screenshot
          const SizedBox(height: 20.0),
          _animateItem(
            index: 7,
            child: _buildHomeScreenVideoSection(isLight, textColor, subColor),
          ),
        ],
      ),
    ),
  ],
),
);
}

  void _playVideo(VideoModel video) {
    HowToStartScreen.open(
      context,
      video: video,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      initialCategory: video.videoType,
    );
  }

  void _downloadTutorialVideo(VideoModel video) async {
    final bool isAm = widget.languageCode == 'am';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isAm
                    ? '"${video.title}" በማውረድ ላይ ነው...'
                    : 'Downloading "${video.title}"...',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF0284C7),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );

    try {
      final downloadedVideo = await DownloadService.downloadVideo(video: video);
      if (mounted) {
        setState(() {
          final idx = _homeFeaturedVideos.indexWhere((v) => v.id == video.id);
          if (idx != -1) {
            _homeFeaturedVideos[idx] = downloadedVideo;
          }
          final mIdx = _motivationVideos.indexWhere((v) => v.id == video.id);
          if (mIdx != -1) {
            _motivationVideos[mIdx] = downloadedVideo;
          }
          final hIdx = _howToStartVideos.indexWhere((v) => v.id == video.id);
          if (hIdx != -1) {
            _howToStartVideos[hIdx] = downloadedVideo;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAm
                        ? 'ቪዲዮው ከመስመር ውጭ በተሳካ ሁኔታ ወርዷል!'
                        : 'Video downloaded successfully for offline viewing!',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAm ? 'ማውረድ አልተሳካም' : 'Download failed'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  /// Pixel-Perfect New Courses & Video Section for Home Screen matching uploaded screenshot
  Widget _buildHomeScreenVideoSection(bool isLight, Color textColor, Color subColor) {
    final bool isAmharic = widget.languageCode == 'am';
    final List<Map<String, dynamic>> courses = _getHomeScreenCoursesData(isAmharic);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header Row: Title and "See All" button
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isAmharic ? 'አዳዲስ ኮርሶች' : 'New Courses',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: textColor,
                letterSpacing: -0.3,
              ),
            ),
            InkWell(
              onTap: () {
                setState(() {
                  _currentIndex = 1; // Switches directly to Videos Catalog Tab!
                });
              },
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  isAmharic ? 'ሁሉንም እይ' : 'See All',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E60D5),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Horizontal Course Cards Carousel (Height 232)
        SizedBox(
          height: 232,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: courses.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final course = courses[index];
              return _buildHomeScreenshotCourseCard(
                course: course,
                isLight: isLight,
                textColor: textColor,
                subColor: subColor,
                isAmharic: isAmharic,
              );
            },
          ),
        ),
      ],
    );
  }

  /// Data for the Home Screen New Courses carousel
  List<Map<String, dynamic>> _getHomeScreenCoursesData(bool isAmharic) {
    final List<Map<String, dynamic>> staticCourses = [
      {
        'id': 'home_new_1',
        'title': isAmharic
            ? '10 Month Entrance Prep! Grade 12 Physics'
            : '10 Month Entrance Prep! Grade 12 Physics',
        'badge': '10 MONTH ENTRANCE PREP!',
        'type': 'prep_green',
        'grade': 12,
        'subject': 'Physics',
        'likes': 250,
        'comments': 12,
        'watermark': 'PHYSICS',
        'isBlueSuit': false,
      },
      {
        'id': 'home_new_2',
        'title': isAmharic
            ? '2019 Entrance Prep - Mechanics & Energy'
            : '2019 Entrance Prep - Mechanics & Energy',
        'badge': '2019',
        'type': 'studio_blue',
        'grade': 12,
        'subject': 'Physics',
        'likes': 185,
        'comments': 8,
        'watermark': '2019',
        'isBlueSuit': true,
      },
      {
        'id': 'home_new_3',
        'title': isAmharic
            ? '10 Month Entrance Prep! Grade 12 Biology'
            : '10 Month Entrance Prep! Grade 12 Biology',
        'badge': '10 MONTH ENTRANCE PREP!',
        'type': 'prep_green',
        'grade': 12,
        'subject': 'Biology',
        'likes': 320,
        'comments': 24,
        'watermark': 'BIOLOGY',
        'isBlueSuit': false,
      },
      {
        'id': 'home_new_4',
        'title': isAmharic
            ? '2019 Entrance Chemistry Masterclass'
            : '2019 Entrance Chemistry Masterclass',
        'badge': '2019',
        'type': 'studio_blue',
        'grade': 12,
        'subject': 'Chemistry',
        'likes': 210,
        'comments': 15,
        'watermark': '2019',
        'isBlueSuit': true,
      },
    ];

    // If dynamic videos exist, include them as additional interactive cards
    if (_homeFeaturedVideos.isNotEmpty) {
      for (int i = 0; i < _homeFeaturedVideos.length.clamp(0, 3); i++) {
        final video = _homeFeaturedVideos[i];
        staticCourses.add({
          'id': 'dyn_video_${video.id}',
          'title': video.title,
          'badge': video.isMotivation ? 'MOTIVATION' : '10 MONTH PREP',
          'type': i.isEven ? 'prep_green' : 'studio_blue',
          'grade': video.grade,
          'subject': video.subject,
          'likes': 190 + (i * 35),
          'comments': 7 + (i * 4),
          'watermark': video.isMotivation ? 'MOTIVATION' : 'STUDY GUIDE',
          'isBlueSuit': i.isOdd,
          'videoModel': video,
        });
      }
    }

    return staticCourses;
  }

  /// Individual Course Card on the Home Screen matching the uploaded screenshot
  Widget _buildHomeScreenshotCourseCard({
    required Map<String, dynamic> course,
    required bool isLight,
    required Color textColor,
    required Color subColor,
    required bool isAmharic,
  }) {
    final String courseId = course['id'] as String;
    final String courseTitle = course['title'] as String;
    final String courseType = course['type'] as String? ?? 'prep_green';
    final int grade = course['grade'] as int? ?? 12;
    final String subject = course['subject'] as String? ?? 'Physics';
    final VideoModel? videoModel = course['videoModel'] as VideoModel?;

    final bool isLiked = _homeLikedCourseIds.contains(courseId);
    final int baseLikes = course['likes'] as int? ?? 0;
    final int likesCount = (_homeCourseLikesOverride[courseId] ?? baseLikes) + (isLiked ? 1 : 0);
    final int commentsCount = _homeCourseCommentsCount[courseId] ?? (course['comments'] as int? ?? 0);

    return InkWell(
      onTap: () {
        if (videoModel != null) {
          _playVideo(videoModel);
        } else {
          _openSubjectUnits(subject, _getSubjectColor(subject), grade);
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 180,
        height: 228,
        decoration: BoxDecoration(
          color: isLight ? Colors.white : const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.22),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. High-Fidelity Thumbnail Banner (Green Chalkboard or Studio Blue)
            SizedBox(
              height: 114,
              width: 180,
              child: _buildHomeCourseThumbnailBanner(
                course: course,
                courseType: courseType,
                isAmharic: isAmharic,
              ),
            ),

            // 2. Card Content (Title & Interactive Like/Comment Metrics)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title (2 lines max with clean line height)
                  SizedBox(
                    height: 38,
                    child: Text(
                      courseTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                        height: 1.25,
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Bottom Engagement Row (Heart & Chat)
                  Row(
                    children: [
                      // Like Button
                      InkWell(
                        onTap: () {
                          setState(() {
                            if (_homeLikedCourseIds.contains(courseId)) {
                              _homeLikedCourseIds.remove(courseId);
                            } else {
                              _homeLikedCourseIds.add(courseId);
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                              size: 16,
                              color: isLiked ? Colors.redAccent : const Color(0xFF64748B),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$likesCount',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Spacer(),

                      // Comment Button
                      InkWell(
                        onTap: () => _showHomeCourseCommentsSheet(course, isAmharic),
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 15,
                              color: Color(0xFF64748B),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$commentsCount',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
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

  /// Thumbnail Banner for Home Screen Course Cards (Database image with Slashed-Image Fallback)
  Widget _buildHomeCourseThumbnailBanner({
    required Map<String, dynamic> course,
    required String courseType,
    required bool isAmharic,
  }) {
    final String thumbUrl = course['thumbnail_url']?.toString() ??
        course['cover_image_url']?.toString() ??
        '';

    if (thumbUrl.isNotEmpty && (thumbUrl.startsWith('http://') || thumbUrl.startsWith('https://'))) {
      return Image.network(
        thumbUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildHomeGradeSubjectBox(course, isAmharic),
      );
    }

    return _buildHomeGradeSubjectBox(course, isAmharic);
  }

  /// Clean branded grade and subject box when database thumbnail is absent or loading
  Widget _buildHomeGradeSubjectBox(Map<String, dynamic> course, bool isAmharic) {
    final int grade = course['grade'] as int? ?? 12;
    final String subject = course['subject'] as String? ?? 'General';
    final Color subjectColor = _getSubjectColor(subject);

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            subjectColor,
            subjectColor.withValues(alpha: 0.75),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Stack(
        children: [
          Positioned(
            right: -6,
            bottom: -6,
            child: Icon(
              Icons.play_circle_fill_rounded,
              size: 54,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.white24, width: 0.8),
                ),
                child: Text(
                  'Grade $grade',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    isAmharic ? 'የቪዲዮ ትምህርት' : 'Video Course',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Comments Modal Bottom Sheet for Home Screen Course Cards
  void _showHomeCourseCommentsSheet(Map<String, dynamic> course, bool isAmharic) {
    final String courseId = course['id'] as String;
    final String title = course['title'] as String;
    final TextEditingController commentController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final List<String> userComments = _homeCourseUserComments[courseId] ?? [];
            final List<String> defaultComments = isAmharic
                ? [
                    'በጣም ግሩም የቪዲዮ ትምህርት ነው! ለፈተና ዝግጅት በጣም ጠቃሚ ነው።',
                    'የአስተማሪው አቀራረብ ግልጽ እና ማራኪ ነው!',
                    'ክፍል 12 ፈተናን በከፍተኛ ውጤት ለማለፍ ይመረጣል።',
                  ]
                : [
                    'Excellent lesson breakdown! Perfect for national exam prep.',
                    'Clear explanations and helpful step-by-step solutions.',
                    'Helped me understand the most difficult formulas easily.',
                  ];
            final allComments = [...defaultComments, ...userComments];

            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF1E293B)
                    : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFF94A3B8).withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAmharic ? 'የተማሪዎች አስተያየቶች' : 'Student Comments',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Divider(height: 24),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: allComments.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: const Color(0xFF1E60D5).withValues(alpha: 0.15),
                                child: Text(
                                  'S${index + 1}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1E60D5),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  allComments[index],
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: commentController,
                            decoration: InputDecoration(
                              hintText: isAmharic ? 'አስተያየትዎን ይጻፉ...' : 'Add a comment...',
                              hintStyle: const TextStyle(fontSize: 12),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.send_rounded, color: Color(0xFF1E60D5)),
                          onPressed: () {
                            final text = commentController.text.trim();
                            if (text.isNotEmpty) {
                              setState(() {
                                final currentComments = _homeCourseUserComments[courseId] ?? [];
                                _homeCourseUserComments[courseId] = [...currentComments, text];
                                final count = _homeCourseCommentsCount[courseId] ?? (course['comments'] as int? ?? 0);
                                _homeCourseCommentsCount[courseId] = count + 1;
                              });
                              setSheetState(() {
                                commentController.clear();
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFavoriteIconWidget(String videoId) {
    final bool isFav = OfflineManager.isVideoFavoriteSync(videoId);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          await OfflineManager.toggleFavoriteVideo(videoId);
          if (mounted) setState(() {});
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.3),
              width: 0.8,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            size: 16,
            color: isFav ? const Color(0xFFEF4444) : Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildOfflineCoverGradient(Color badgeColor, String title) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            badgeColor.withValues(alpha: 0.85),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -10,
            bottom: -10,
            child: Icon(
              Icons.psychology_rounded,
              size: 80,
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(9.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        widget.languageCode == 'am' ? 'ሞራል እና ተነሳሽነት' : 'MOTIVATION',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.wifi_off_rounded, size: 11, color: Colors.white70),
                        const SizedBox(width: 4),
                        Text(
                          widget.languageCode == 'am' ? 'ምስሉን መጫን አልተቻለም' : 'Field loading',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      title.isNotEmpty ? title : (widget.languageCode == 'am' ? 'የትምህርት ተነሳሽነት' : 'Study Motivation'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }









  // --- Beautiful Custom stacked vector illustrations matching image ---
  Widget _buildScrollIllustration() {
    return Stack(
      alignment: Alignment.center,
      children: [
        Transform.rotate(
          angle: -0.15,
          child: Container(
            height: 48,
            width: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFFFB74D), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(1, 2),
                )
              ]
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(3, (i) => Container(height: 1.8, width: 22, color: const Color(0xFFFFD54F))),
            ),
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.all(3.5),
            decoration: const BoxDecoration(
              color: Color(0xFFE53935),
              shape: BoxShape.circle,
            ),
            child: const Text("A+", style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  Widget _buildShieldIllustration() {
    return Stack(
      alignment: Alignment.center,
      children: [
        const Icon(
          Icons.shield_outlined,
          color: Color(0xFF2E7D32),
          size: 46,
        ),
        Positioned(
          child: Icon(
            Icons.nature_people_outlined,
            color: const Color(0xFF2E7D32).withValues(alpha: 0.4),
            size: 20,
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.all(3.5),
            decoration: const BoxDecoration(
              color: Color(0xFF2E7D32),
              shape: BoxShape.circle,
            ),
            child: const Text("A+", style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.bold)),
          ),
        )
      ],
    );
  }

  Widget _buildOrbitIllustration() {
    return Stack(
      alignment: Alignment.center,
      children: [
        const Icon(
          Icons.analytics_outlined,
          color: Color(0xFFEF6C00),
          size: 46,
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.all(3.5),
            decoration: const BoxDecoration(
              color: Color(0xFFEF6C00),
              shape: BoxShape.circle,
            ),
            child: const Text("A+", style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  Widget _buildGraduateIllustration() {
    return Stack(
      alignment: Alignment.center,
      children: [
        const Icon(
          Icons.public_outlined,
          color: Color(0xFF6A1B9A),
          size: 46,
        ),
        Positioned(
          top: 0,
          child: Icon(
            Icons.school_outlined,
            color: const Color(0xFF6A1B9A).withValues(alpha: 0.8),
            size: 18,
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.all(3.5),
            decoration: const BoxDecoration(
              color: Color(0xFF6A1B9A),
              shape: BoxShape.circle,
            ),
            child: const Text("A+", style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.bold)),
          ),
        ),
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

  Widget _buildOldOfflineScreen(bool isLight) {
    return FutureBuilder<Set<String>>(
      future: OfflineManager.getDownloadedUnitIds(),
      builder: (context, snapshot) {
        final downloadedIds = snapshot.data ?? {};
        
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 26.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Title
              Text(
                widget.languageCode == 'en' ? 'Offline Study Hub' : 'ከመስመር ውጭ የጥናት ማህደር',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: isLight ? const Color(0xFF0F172A) : Colors.white,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.languageCode == 'en'
                    ? 'Your downloaded practice quizzes are available 100% offline.'
                    : 'ያወረዷቸው ፈተናዎች ያለ በይነመረብ (Offline) እዚህ ይሰራሉ።',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 16),
              // Dedicated Downloads Hub banner button
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const DownloadsScreen(),
                    ),
                  );
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.picture_as_pdf_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.languageCode == 'en' ? 'PDF Downloads Hub' : 'የወረዱ ፒዲኤፍ ማህደር',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.languageCode == 'en'
                                  ? 'View all saved unit notes offline'
                                  : 'ያወረዷቸውን አጫጭር ማስታወሻዎች ይመልከቱ',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: Colors.white70,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              
              if (downloadedIds.isEmpty) ...[
                // Beautiful guide card on how to download if empty
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                  decoration: BoxDecoration(
                    color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(24.0),
                    border: Border.all(
                      color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E88E5).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.cloud_download_outlined,
                          size: 32,
                          color: Color(0xFF1E88E5),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        widget.languageCode == 'en' ? 'No downloads yet' : 'እስካሁን የወረደ ፋይል የለም',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: isLight ? const Color(0xFF0F172A) : Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.languageCode == 'en'
                            ? 'To access lessons offline, select any Grade on the Home Screen, browse your courses/subjects, open any Unit Explorer, and tap the "Download" button to save files instantly.'
                            : 'የትምህርት ክፍሎችን ያለ በይነመረብ ለማግኘት መነሻ ገጽ ላይ ክፍልዎን ይምረጡ፣ የሚፈልጉትን ትምህርት ከገቡ በኋላ "ያውርዱ" የሚለውን ቁልፍ ይጫኑ።',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          fontWeight: FontWeight.w600,
                          color: isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // List of downloaded units
                ...downloadedIds.map((id) {
                  final unitInfo = _lookupUnitInfo(id);
                  final String title = widget.languageCode == 'en' ? unitInfo['enUnit'] : unitInfo['amUnit'];
                  final String subject = unitInfo['subject'];
                  final IconData icon = unitInfo['icon'];
                  final Color color = unitInfo['color'];
                  return FutureBuilder<OfflineMetadata?>(
                    future: OfflineManager.getOfflineMetadata(id),
                    builder: (context, metaSnapshot) {
                      final meta = metaSnapshot.data;
                      final int grade = meta?.grade ?? 9;
                      final bool isNotes = meta?.type == 'note' || id.endsWith('_notes');
                      
                      final Map<String, String> amSubjects = {
                        'Mathematics': 'ሂሳብ',
                        'Biology': 'ስነ-ህይወት',
                        'Physics': 'ፊዚክስ',
                        'Chemistry': 'ኬሚስትሪ',
                        'Geography': 'ጂኦግራፊ',
                        'History': 'ታሪክ',
                        'Civics': 'ዜግነት',
                        'Agriculture': 'ግብርና',
                      };
                      final String localizedSubject = widget.languageCode == 'en' 
                          ? subject 
                          : (amSubjects[subject] ?? subject);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: isLight ? Colors.white : const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                            width: 1.1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    icon,
                                    color: color,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: color.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              widget.languageCode == 'en' ? 'Grade $grade' : 'ክፍል $grade',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w900,
                                                color: color,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            localizedSubject,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w900,
                                              color: isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8),
                                            ),
                                          ),
                                          const Spacer(),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF10B981).withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(Icons.check_circle_rounded, size: 10, color: Color(0xFF10B981)),
                                                const SizedBox(width: 4),
                                                Text(
                                                  widget.languageCode == 'en' ? 'Offline' : 'ከመስመር ውጭ',
                                                  style: const TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.w900,
                                                    color: Color(0xFF10B981),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        title,
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w900,
                                          color: isLight ? const Color(0xFF0F172A) : Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: TextButton.icon(
                                    onPressed: () async {
                                      final int unitNum = meta?.unit ?? int.tryParse(RegExp(r'u(\d+)').firstMatch(id)?.group(1) ?? '1') ?? 1;
                                      
                                      if (isNotes) {
                                        if (context.mounted) {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => PdfViewerScreen(
                                                pdfUrl: '',
                                                title: title,
                                                subject: subject,
                                                grade: grade,
                                                unitNumber: unitNum,
                                              ),
                                            ),
                                          );
                                        }
                                      } else {
                                        if (context.mounted) {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => QuizScreen(
                                                grade: grade,
                                                subject: subject,
                                                unit: unitNum,
                                                isOffline: true,
                                                offlineUnitId: id,
                                              ),
                                            ),
                                          );
                                        }
                                      }
                                    },
                                    icon: Icon(isNotes ? Icons.menu_book_rounded : Icons.play_arrow_rounded, size: 16),
                                    label: Text(
                                      isNotes 
                                          ? (widget.languageCode == 'en' ? 'Read Notes' : 'ማስታወሻ አንብብ')
                                          : (widget.languageCode == 'en' ? 'Take Quiz' : 'ፈተና ጀምር'),
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                                    ),
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      backgroundColor: color,
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  onPressed: () => _confirmDeleteDownload(id, title),
                                  icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFEF4444)),
                                  style: IconButton.styleFrom(
                                    backgroundColor: const Color(0xFFEF4444).withValues(alpha: 0.08),
                                    padding: const EdgeInsets.all(10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  );
                }),
              ],
            ],
          ),
        );
      },
    );
  }

  void _confirmDeleteDownload(String id, String unitTitle) {
    showDialog(
      context: context,
      builder: (context) {
        final isLight = !widget.isDarkMode;
        return AlertDialog(
          backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
          title: Text(
            widget.languageCode == 'en' ? 'Delete offline questions?' : 'ጥያቄዎችን ያጥፉ?',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
          content: Text(
            widget.languageCode == 'en'
                ? 'Are you sure you want to remove "$unitTitle" offline questions from your device?'
                : '"$unitTitle" ከመስመር ውጭ የተቀመጡ ጥያቄዎችን ማጥፋት ይፈልጋሉ?',
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                widget.languageCode == 'en' ? 'Cancel' : 'አይ',
                style: TextStyle(color: isLight ? const Color(0xFF475569) : Colors.white60, fontWeight: FontWeight.bold),
              ),
            ),
            TextButton(
              onPressed: () async {
                await OfflineManager.removeDownload(id);
                if (context.mounted) {
                  Navigator.pop(context);
                  setState(() {}); // refresh list
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        widget.languageCode == 'en'
                            ? 'Offline package removed'
                            : 'ከመስመር ውጭ የነበረው ማህደር ተሰርዟል',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      backgroundColor: const Color(0xFFEF4444),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: Text(
                widget.languageCode == 'en' ? 'Delete' : 'አጥፋ',
                style: const TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.w900),
              ),
            ),
          ],
        );
      },
    );
  }

  Map<String, dynamic> _lookupUnitInfo(String id) {
    final Map<String, Map<String, dynamic>> unitsDb = {
      'math_u1': {
        'enUnit': 'Unit 1: The Number System',
        'amUnit': 'ክፍል 1: የቁጥር ስርዓት',
        'subject': 'Mathematics',
        'icon': Icons.functions_rounded,
        'color': const Color(0xFF0084FF),
      },
      'bio_u1': {
        'enUnit': 'Unit 1: Introduction to Biology',
        'amUnit': 'ክፍል 1: ስለ ስነ-ህይወት መግቢያ',
        'subject': 'Biology',
        'icon': Icons.biotech_rounded,
        'color': const Color(0xFF2E7D32),
      },
    };

    if (unitsDb.containsKey(id)) {
      return unitsDb[id]!;
    }

    String subject = "General";
    IconData icon = Icons.offline_pin_rounded;
    Color color = const Color(0xFF8B5CF6);

    if (id.contains('math')) {
      subject = "Mathematics";
      icon = Icons.functions_rounded;
      color = const Color(0xFF0084FF);
    } else if (id.contains('bio')) {
      subject = "Biology";
      icon = Icons.biotech_rounded;
      color = const Color(0xFF2E7D32);
    } else if (id.contains('phys')) {
      subject = "Physics";
      icon = Icons.bolt_rounded;
      color = const Color(0xFFE53935);
    } else if (id.contains('chem')) {
      subject = "Chemistry";
      icon = Icons.science_rounded;
      color = const Color(0xFFD81B60);
    } else if (id.contains('geo')) {
      subject = "Geography";
      icon = Icons.public_rounded;
      color = const Color(0xFF0F766E);
    } else if (id.contains('hist')) {
      subject = "History";
      icon = Icons.account_balance_rounded;
      color = const Color(0xFFCA8A04);
    } else if (id.contains('civ')) {
      subject = "Civics";
      icon = Icons.gavel_rounded;
      color = const Color(0xFF475569);
    } else if (id.contains('agri')) {
      subject = "Agriculture";
      icon = Icons.agriculture_rounded;
      color = const Color(0xFF15803D);
    }

    String unitNum = "1";
    final match = RegExp(r'u(\d+)').firstMatch(id);
    if (match != null) {
      unitNum = match.group(1) ?? "1";
    }

    return {
      'enUnit': 'Unit $unitNum: Complete Package',
      'amUnit': 'ክፍል $unitNum: አጠቃላይ ፓኬጅ',
      'subject': subject,
      'icon': icon,
      'color': color,
    };
  }

  Widget _buildAccountScreenTab(bool isLight) {
    final bool isAmharic = widget.languageCode == 'am';
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    final Set<String> unlockedPkgs = SubscriptionService.getUnlockedPackagesSync();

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
            // Student Profile Header Card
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
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _userName.isNotEmpty ? _userName : (isAmharic ? 'ተማሪ' : 'Student'),
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                      color: textColor,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (unlockedPkgs.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFFF59E0B).withValues(alpha: 0.25),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1.5),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.verified_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          isAmharic ? 'የተረጋገጠ' : 'Verified',
                                          style: const TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _userPhoneNumber.isNotEmpty ? _userPhoneNumber : (isAmharic ? 'ስልክ አልተመዘገበም' : 'No phone linked'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: subColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // ----------------------------------------------------
            // Action Buttons: Register & Upgrade (Completely Separated Popups)
            // ----------------------------------------------------
            // 1. Dedicated "Register New Student" Card / Button (Popup)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: isLight ? Colors.white : const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(20.0),
                border: Border.all(
                  color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: isLight ? 0.12 : 0.22),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.person_add_alt_1_rounded, color: Color(0xFF10B981), size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAmharic ? 'አዲስ ተማሪ ምዝገባ' : 'Student Registration',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isAmharic
                                  ? 'በይለፍ ቃል (Password) የተጠበቀ አዲስ የተማሪ መለያ ይፍጠሩ'
                                  : 'Create a new account protected with password',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: subColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final res = await RegisterStudentDialog.show(
                          context,
                          isDarkMode: widget.isDarkMode,
                          languageCode: widget.languageCode,
                          initialGrade: _selectedGradeForLibraryTab,
                          onSuccess: () async {
                            await _loadProfileData();
                            setState(() {});
                          },
                        );
                        if (res == true) {
                          await _loadProfileData();
                          setState(() {});
                        }
                      },
                      icon: const Icon(Icons.app_registration_rounded, size: 19, color: Color(0xFF10B981)),
                      label: Text(
                        isAmharic ? 'አዲስ ተማሪ ይመዝገቡ (Register)' : 'Register New Student',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF10B981),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF10B981), width: 1.4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 2. Dedicated "Upgrade & Login" Hero Card (Popup)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18.0),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isLight
                      ? [const Color(0xFFE0F2FE), const Color(0xFFF0F9FF)]
                      : [const Color(0xFF0F2942), const Color(0xFF0B1E32)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20.0),
                border: Border.all(
                  color: const Color(0xFF0284C7).withValues(alpha: isLight ? 0.35 : 0.6),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0284C7).withValues(alpha: isLight ? 0.10 : 0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0284C7).withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              unlockedPkgs.isEmpty
                                  ? (isAmharic ? 'መለያ ይግቡ / ፈቃድ ያረጋግጡ' : 'Login / Verify Upgrade')
                                  : (isAmharic ? 'የተረጋገጠ የትምህርት ፈቃድ' : 'Verified Subscription'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: isLight ? const Color(0xFF0369A1) : const Color(0xFF7DD3FC),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              unlockedPkgs.isEmpty
                                  ? (isAmharic
                                      ? 'በስልክ ቁጥርዎና በይለፍ ቃልዎ በመግባት የተፈቀደልዎትን ይዘት ይክፈቱ።'
                                      : 'Sign in with Phone & Password to verify and unlock full access.')
                                  : (isAmharic
                                      ? 'የትምህርት ፓኬጆችዎ በነጠላ ደህንነቱ የተጠበቀ ክፍለ-ጊዜ ተከፍተዋል።'
                                      : 'Your learning packages are active with single-session security.'),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isLight ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final res = await AccountUpgradeDialog.show(
                          context,
                          isDarkMode: widget.isDarkMode,
                          languageCode: widget.languageCode,
                          onSuccess: () async {
                            await _loadProfileData();
                            setState(() {});
                          },
                        );
                        if (res == true) {
                          await _loadProfileData();
                          setState(() {});
                        }
                      },
                      icon: Icon(
                        unlockedPkgs.isEmpty ? Icons.lock_open_rounded : Icons.refresh_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                      label: Text(
                        unlockedPkgs.isEmpty
                            ? (isAmharic ? 'መለያ ይግቡ / ፈቃድ አረጋግጥ' : 'Login / Verify Upgrade')
                            : (isAmharic ? 'ፈቃድ አድስ / ተጨማሪ አሻሽል' : 'Re-verify / Upgrade More'),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_userPhoneNumber.isNotEmpty) ...[
              const SizedBox(height: 12),
              Center(
                child: TextButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
                        title: Text(
                          isAmharic ? 'ከመለያ መውጣት' : 'Sign Out',
                          style: TextStyle(color: textColor, fontWeight: FontWeight.w800),
                        ),
                        content: Text(
                          isAmharic
                              ? 'እርግጠኛ ነዎት ከመለያዎ መውጣት ይፈልጋሉ?'
                              : 'Are you sure you want to sign out of this account?',
                          style: TextStyle(color: subColor),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: Text(isAmharic ? 'ተመለስ' : 'Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(
                              isAmharic ? 'ውጣ' : 'Sign Out',
                              style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true) {
                      await CredentialAuthService.logout();
                      await _loadProfileData();
                      if (mounted) {
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(isAmharic ? 'ከመለያዎ ወጥተዋል' : 'Signed out successfully'),
                            backgroundColor: const Color(0xFF0284C7),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.logout_rounded, size: 16, color: Colors.redAccent),
                  label: Text(
                    isAmharic ? 'ከመለያ ውጣ (Sign Out)' : 'Sign Out',
                    style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Advanced Academic Analytics & Chart Analysis Engine (Separated Study Velocity, Subject Master, and Quiz Trade)
            AcademicProgressCharts(
              key: ValueKey('${unlockedPkgs.length}_${_userName}_$_selectedGradeForLibraryTab'),
              isDarkMode: widget.isDarkMode,
              languageCode: widget.languageCode,
              currentGrade: _selectedGradeForLibraryTab,
            ),

            const SizedBox(height: 36),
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
    final Color activeColor = const Color(0xFF38BDF8);
    final Color inactiveColor = Colors.white.withValues(alpha: 0.70);
    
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
              logScreen('OfflineScreen');
              break;
            case 4:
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
                horizontal: isSelected ? 16.0 : 8.0,
                vertical: 4.5,
              ),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? LinearGradient(
                        colors: [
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
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.25),
                          blurRadius: 8.0,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: AnimatedScale(
                scale: isSelected ? 1.10 : 1.0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                child: Icon(
                  isSelected ? iconActive : iconInactive,
                  color: isSelected ? activeColor : inactiveColor,
                  size: 22.0,
                ),
              ),
            ),
            const SizedBox(height: 2.5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: isSelected ? 11.0 : 10.0,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? activeColor : inactiveColor,
                letterSpacing: -0.15,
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


  void _showAboutAppModal(bool isLight) {
    final bool isAmharic = widget.languageCode == 'am';
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color cardBg = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A).withValues(alpha: 0.8);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.5,
          maxChildSize: 0.90,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag Handle
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: isLight ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),

                  // App Hero Header
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0D2353), Color(0xFF0284C7)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Center(
                            child: Icon(Icons.school_rounded, color: Colors.white, size: 26),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ethio Concept Center',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAmharic
                                    ? 'የ9-12ኛ ክፍል ዲጂታል መማሪያ'
                                    : 'High School e-Learning Platform',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isAmharic ? 'ስሪት v1.0.0 (የተረጋጋ)' : 'v1.0.0 Stable Build',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Quick Features Bento (2x2 Grid)
                  Row(
                    children: [
                      Expanded(
                        child: _buildAboutStatCard(
                          icon: Icons.school_rounded,
                          color: const Color(0xFF0284C7),
                          title: '9 - 12ኛ ክፍል',
                          subtitle: isAmharic ? 'አዲሱ ካሪኩለም' : 'New Curriculum',
                          isLight: isLight,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildAboutStatCard(
                          icon: Icons.offline_bolt_rounded,
                          color: const Color(0xFF10B981),
                          title: '100% Offline',
                          subtitle: isAmharic ? 'ያለ ኢንተርኔት' : 'Zero Network',
                          isLight: isLight,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildAboutStatCard(
                          icon: Icons.phonelink_lock_rounded,
                          color: const Color(0xFFEF4444),
                          title: isAmharic ? 'ነጠላ መሳሪያ' : 'Single Device',
                          subtitle: isAmharic ? '1 ስልክ ለ 1 ሰው' : '1 Phone Lock',
                          isLight: isLight,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildAboutStatCard(
                          icon: Icons.security_rounded,
                          color: const Color(0xFF8B5CF6),
                          title: 'SHA-256 RLS',
                          subtitle: isAmharic ? 'የተመሰጠረ ጥበቃ' : 'Encrypted Shield',
                          isLight: isLight,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Direct Contacts Row
                  Text(
                    isAmharic ? 'ቀጥታ ግንኙነት እና ድጋፍ' : 'Direct Support & Contacts',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      children: [
                        // Phone Call
                        InkWell(
                          onTap: () async {
                            await ContactService.callDeveloper(context, isAmharic: isAmharic);
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 4.0),
                            child: Row(
                              children: [
                                const Icon(Icons.phone_in_talk_rounded, color: Color(0xFF10B981), size: 18),
                                const SizedBox(width: 10),
                                Text(
                                  '+251 900 297 614',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                                const Spacer(),
                                Icon(Icons.arrow_forward_ios_rounded, size: 12, color: subColor),
                              ],
                            ),
                          ),
                        ),
                        Divider(color: borderColor, height: 12),
                        // Telegram
                        InkWell(
                          onTap: () async {
                            await ContactService.openTelegram(context);
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 4.0),
                            child: Row(
                              children: [
                                const Icon(Icons.send_rounded, color: Color(0xFF0088CC), size: 18),
                                const SizedBox(width: 10),
                                Text(
                                  '@habtamuyifiru / @SmartX_Discussion',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                                const Spacer(),
                                Icon(Icons.arrow_forward_ios_rounded, size: 12, color: subColor),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Close Button
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: Text(
                        isAmharic ? 'ተረድቻለሁ (ዝጋ)' : 'Close',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _launchPrivacyPolicyUrl() async {
    const String privacyUrl = 'https://ethioconceptcenter.com/privacy-policy';
    final Uri uri = Uri.parse(privacyUrl);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.languageCode == 'am'
              ? 'የግላዊነት ፖሊሲ ሊንክ: $privacyUrl'
              : 'Privacy Policy: $privacyUrl'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showPricePolicyModal(bool isLight) {
    final bool isAm = widget.languageCode == 'am';
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color cardBg = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF1E293B);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: isLight ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.receipt_long_rounded, color: Color(0xFFD97706), size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAm ? 'የክፍያና ማግበሪያ ፖሊሲ' : 'Price & Subscription Policy',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                              ),
                            ),
                            Text(
                              isAm ? 'የኢትዮ ኮንሰፕት ሴንተር ግልጽ ደንቦች' : 'Ethio Concept Center Terms',
                              style: TextStyle(fontSize: 12, color: subColor),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _buildPolicyCard(
                    icon: Icons.check_circle_rounded,
                    iconColor: const Color(0xFF10B981),
                    title: isAm ? '1. ክፍል 1 100% ነፃ መዳረሻ' : '1. Unit 1 is 100% Free',
                    desc: isAm
                        ? 'እያንዳንዱ ተማሪ የትምህርቱን ጥራት እንዲፈትሽ የሁሉም የትምህርት ዓይነቶች ክፍል 1 በነፃ ክፍት ነው።'
                        : 'Unit 1 for all subjects is entirely free without registration so students can verify educational quality.',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                  ),
                  const SizedBox(height: 10),
                  _buildPolicyCard(
                    icon: Icons.phonelink_lock_rounded,
                    iconColor: const Color(0xFF0284C7),
                    title: isAm ? '2. አንድ ጊዜ ክፍያ ለአንድ ስልክ (Lifetime Access)' : '2. One-Time Payment per Device',
                    desc: isAm
                        ? 'የተከፈለው ፓኬጅ ለተመዘገበበት ስልክ ቋሚ (Lifetime) መዳረሻ ይሰጣል። ምንም አይነት ወርሃዊ ተደጋጋሚ ክፍያ የለም።'
                        : 'Subscribed packages grant permanent lifetime access on the bound device with no recurring fees.',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                  ),
                  const SizedBox(height: 10),
                  _buildPolicyCard(
                    icon: Icons.verified_user_rounded,
                    iconColor: const Color(0xFF8B5CF6),
                    title: isAm ? '3. ክፍያ ማረጋገጫና ፈጣን ማግበር' : '3. Instant Activation & Support',
                    desc: isAm
                        ? 'በቴሌብር (Telebirr) ወይም በኢትዮጵያ ንግድ ባንክ (CBE) ክፍያ ከፈጸሙ በኋላ በቴሌግራም ደረሰኝ በመላክ በደቂቃዎች ውስጥ ማስከፈት ይችላሉ።'
                        : 'After paying via Telebirr or CBE, send your receipt on Telegram for instant activation.',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                  ),
                  const SizedBox(height: 10),
                  _buildPolicyCard(
                    icon: Icons.autorenew_rounded,
                    iconColor: const Color(0xFFF59E0B),
                    title: isAm ? '4. ስልክ ቢቀየር (Device Transfer)' : '4. Device Transfer Policy',
                    desc: isAm
                        ? 'ስልክዎ ቢሰረቅ ወይም ቢቀየር፣ በተመዘገቡበት ስልክ ቁጥር እና ስም ለአድሚን በማሳወቅ ወደ አዲሱ ስልክ በነፃ ማዘዋወር ይችላሉ።'
                        : 'If your device changes, contact admin with your registered phone number to transfer access smoothly.',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: Text(
                        isAm ? 'ተረድቻለሁ (ዝጋ)' : 'Close',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPolicyCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String desc,
    required Color cardBg,
    required Color borderColor,
    required Color textColor,
    required Color subColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            desc,
            style: TextStyle(
              fontSize: 12,
              color: subColor,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutStatCard({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required bool isLight,
  }) {
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.15),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: subColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillarCard({
    required IconData icon,
    required Color accentColor,
    required String title,
    required String highlight,
    required String desc,
    required bool isLight,
  }) {
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  highlight,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                    color: subColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showTermsAndConditionsModal(bool isLight) {
    final bool isAmharic = widget.languageCode == 'am';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isLight ? Colors.white : const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag Handle
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: isLight ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),

                  // Header Banner
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1E3A8A), Color(0xFF0284C7)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.gavel_rounded, color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAmharic ? 'የአገልግሎት ውሎች እና መመሪያ' : 'Terms of Service & Policy',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAmharic
                                    ? 'የኢትዮ ኮንሰፕት ሴንተር ህጋዊ የአጠቃቀም ደንቦች'
                                    : 'Official Usage Agreement & Student Policies',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  _buildTermsSectionCard(
                    number: '1',
                    title: isAmharic ? 'የአንድ ስልክ ቁጥር እና ነጠላ መሳሪያ ህግ' : 'Single Device & Account Policy',
                    content: isAmharic
                        ? 'እያንዳንዱ ተማሪ በአንድ ስልክ ቁጥር በአንድ ስልክ (መሳሪያ) ላይ ብቻ ነው መመዝገብ እና መጠቀም የሚፈቀደው። አንድን አካውንት ለሌላ ሰው ማጋራት በጥብቅ የተከለከለ ነው። ስልክ ከቀየሩ አድሚኑን በማነጋገር ማስተካከል ይችላሉ።'
                        : 'Each account is bound to a single physical device. Account sharing is strictly prohibited. If you switch devices, contact the Admin for authorized reassignment.',
                    isLight: isLight,
                  ),
                  const SizedBox(height: 10),

                  _buildTermsSectionCard(
                    number: '2',
                    title: isAmharic ? 'የትምህርት ይዘቶች እና የቅጂ መብት' : 'Educational Content & Copyright',
                    content: isAmharic
                        ? 'ሁሉም ማጠቃለያዎች፣ የቪዲዮ ትምህርቶች፣ ፈጣን ክለሳ ካርዶች እና የፈተና ጥያቄዎች ለግል ጥናት ብቻ የተዘጋጁ ናቸው። ይዘቶችን ያለፍቃድ መቅዳት፣ ማባዛት ወይም በንግድ መልክ ማሰራጨት የተከለከለ ነው።'
                        : 'All chapter summaries, video lessons, and flashcards are for personal educational study only. Unauthorized duplication, commercial redistribution, or reselling is illegal.',
                    isLight: isLight,
                  ),
                  const SizedBox(height: 10),

                  _buildTermsSectionCard(
                    number: '3',
                    title: isAmharic ? 'ከመስመር ውጭ (Offline) የማውረድ መብት' : 'Offline Download & Storage',
                    content: isAmharic
                        ? 'ተማሪዎች ይዘቶችን ወደ ስልካቸው አውርደው ያለ ኢንተርኔት በነፃነት ማጥናት ይችላሉ። የወረዱ ቪዲዮዎች በመተግበሪያው ውስጥ በደህንነት ይቀመጣሉ።'
                        : 'Students can download resources directly to device storage for high-speed offline studying with zero network consumption.',
                    isLight: isLight,
                  ),
                  const SizedBox(height: 10),

                  _buildTermsSectionCard(
                    number: '4',
                    title: isAmharic ? 'የይለፍ ቃል እና የመለያ ደህንነት' : 'Password & Session Integrity',
                    content: isAmharic
                        ? 'ተማሪው የይለፍ ቃሉን በሚስጥር የመጠበቅ ኃላፊነት አለበት። በተደጋጋሚ ያልተሳኩ የይለፍ ቃል ሙከራዎች መለያው ለደህንነት ሲባል ለጥቂት ደቂቃዎች እንዲታገድ ሊያደርጉ ይችላሉ።'
                        : 'Students must safeguard their passwords. Repeated brute force attempts will trigger automated anti-abuse security lockouts.',
                    isLight: isLight,
                  ),
                  const SizedBox(height: 10),

                  _buildTermsSectionCard(
                    number: '5',
                    title: isAmharic ? 'የአድሚን ድጋፍ እና ማስተካከያ' : 'Admin Resolution & Support',
                    content: isAmharic
                        ? 'በመለያዎ፣ በይዘቶች ወይም በክፍለ-ጊዜ ላይ ችግር ካጋጠመዎት በመተግበሪያው ውስጥ ባሉት የቴሌግራም ወይም የስልክ መስመሮች ፈጣን ድጋፍ ማግኘት ይችላሉ።'
                        : 'For account resolution, device resets, or package questions, our support team is directly accessible via Telegram and Phone.',
                    isLight: isLight,
                  ),

                  const SizedBox(height: 16),

                  // Privacy Policy Link Button
                  OutlinedButton.icon(
                    onPressed: () {
                      _launchPrivacyPolicyUrl();
                    },
                    icon: const Icon(Icons.open_in_new_rounded, size: 16, color: Color(0xFF0284C7)),
                    label: Text(
                      isAmharic ? 'የግላዊነት ፖሊሲ ድረ-ገጽ (Privacy Policy)' : 'Official Privacy Policy Web Page',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF0284C7)),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      side: const BorderSide(color: Color(0xFF0284C7), width: 1.2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Accept Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(
                        isAmharic ? 'ውሎቹን ተረድቻለሁ (እሺ)' : 'I Understand & Agree',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTermsSectionCard({
    required String number,
    required String title,
    required String content,
    required bool isLight,
  }) {
    final Color cardBg = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A).withValues(alpha: 0.6);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFF0284C7).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0284C7),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  content,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: subColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityItem({
    required String number,
    required String title,
    required String desc,
    required bool isLight,
    bool isLast = false,
  }) {
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF10B981),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.35,
                    color: subColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }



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
                ? 'Are you sure you want to log out of your Ethio Concept Center student profile? Your local study stats will remain saved.'
                : 'ከኢትዮ ኮንሴፕት ሴንተር መለያዎ መውጣት እርግጠኛ ነዎት? የዚህ መሣሪያ የጥናት ሂደትዎ አይጠፋም።',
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
                await OfflineManager.clearAll();
                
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
  final String? imageUrl;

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
    this.imageUrl,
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
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (widget.imageUrl != null &&
                            widget.imageUrl!.isNotEmpty &&
                            widget.imageUrl!.startsWith('http'))
                          Image.network(
                            widget.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox(),
                          ),
                        Container(
                          color: (widget.imageUrl != null &&
                                  widget.imageUrl!.isNotEmpty &&
                                  widget.imageUrl!.startsWith('http'))
                              ? widget.primaryColor.withValues(alpha: 0.65)
                              : Colors.transparent,
                          child: Center(
                            child: Icon(
                              widget.icon,
                              color: Colors.white,
                              size: 22.0,
                            ),
                          ),
                        ),
                      ],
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

class HelpSupportScreen extends StatelessWidget {
  final bool isDarkMode;
  final String languageCode;

  const HelpSupportScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  Widget build(BuildContext context) {
    final bool isLight = !isDarkMode;
    final Color bgColor = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardColor = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subtextColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(
          languageCode == 'en' ? 'Help & Developer Info' : 'እርዳታ እና አልሚ መረጃ',
          style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 18),
        ),
        backgroundColor: const Color(0xFF0284C7),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section Header: Developer Information
            Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  languageCode == 'en' ? 'DEVELOPER CONTACT' : 'የአልሚው አድራሻ',
                  style: const TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0284C7),
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10.0),
            
            // Developer Info Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18.0),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18.0),
                border: Border.all(color: borderColor, width: 1.0),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.2),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10.0),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.code_rounded,
                          color: Color(0xFF0284C7),
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12.0),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Habtamu Yifiru',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 2.0),
                            Text(
                              languageCode == 'en' ? 'Lead Software Developer' : 'ዋና ሶፍትዌር አልሚ (Hab-IT)',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: subtextColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16.0),
                  Divider(color: borderColor, height: 1.0),
                  const SizedBox(height: 14.0),
                  
                  // Phone Call / SMS (+251900297614)
                  InkWell(
                    onTap: () async {
                      final uri = Uri.parse('tel:+251900297614');
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri);
                      }
                    },
                    borderRadius: BorderRadius.circular(12.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12.0),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.25),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.phone_rounded,
                            color: Color(0xFF10B981),
                            size: 20,
                          ),
                          const SizedBox(width: 10.0),
                          Text(
                            languageCode == 'en' ? 'Phone / Call' : 'ስልክ ቁጥር',
                            style: const TextStyle(
                              color: Color(0xFF10B981),
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '+251900297614',
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  
                  // Email Support Button
                  InkWell(
                    onTap: () async {
                      final uri = Uri.parse('mailto:habtamu.yifiru.official@gmail.com?subject=Smart%20X%20Ethiopian%20Inquiry');
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri);
                      }
                    },
                    borderRadius: BorderRadius.circular(12.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEA4335).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12.0),
                        border: Border.all(
                          color: const Color(0xFFEA4335).withValues(alpha: 0.25),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.mail_outline_rounded,
                            color: Color(0xFFEA4335),
                            size: 20,
                          ),
                          const SizedBox(width: 10.0),
                          Text(
                            languageCode == 'en' ? 'Email Support' : 'በኢሜይል ያግኙ',
                            style: const TextStyle(
                              color: Color(0xFFEA4335),
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'Gmail',
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14.0),

                  // View HAB IT Solutions Dedicated Page Button
                  InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DeveloperProfileScreen(
                            isDarkMode: !isLight,
                            languageCode: languageCode,
                          ),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(12.0),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0284C7), Color(0xFF2563EB)],
                        ),
                        borderRadius: BorderRadius.circular(12.0),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0284C7).withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.business_center_rounded, color: Colors.white, size: 18),
                          const SizedBox(width: 8.0),
                          Text(
                            languageCode == 'en'
                                ? 'View HAB IT Solutions Profile'
                                : 'ስለ HAB IT Solutions ሙሉ መረጃ',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.0,
                            ),
                          ),
                          const SizedBox(width: 6.0),
                          const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22.0),

            // Section Header: Official Discussion Community
            Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0088CC),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  languageCode == 'en' ? 'OFFICIAL COMMUNITY' : 'ይፋዊ የቴሌግራም ቻናል',
                  style: const TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0088CC),
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10.0),
            
            // Community Card (@SmartX_Discussion)
            InkWell(
              onTap: () async {
                final uri = Uri.parse('https://t.me/SmartX_Discussion');
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              borderRadius: BorderRadius.circular(18.0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18.0),
                decoration: BoxDecoration(
                  color: isLight ? const Color(0xFFF0F9FF) : const Color(0xFF0F2942),
                  borderRadius: BorderRadius.circular(18.0),
                  border: Border.all(
                    color: const Color(0xFF0088CC).withValues(alpha: 0.35),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12.0),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0088CC),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.telegram_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14.0),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ethio Concept Center Community',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 2.0),
                          Text(
                            languageCode == 'am' ? 'የውይይትና የድጋፍ መድረክ (Contact Admin)' : 'Discussion & Admin Support',
                            style: const TextStyle(
                              fontSize: 12.0,
                              color: Color(0xFF0088CC),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Color(0xFF0088CC),
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InteractiveVideoCard extends StatefulWidget {
  final VideoModel video;
  final bool isLight;
  final bool isAmharic;
  final Color textColor;
  final Color subColor;

  const _InteractiveVideoCard({
    required this.video,
    required this.isLight,
    required this.isAmharic,
    required this.textColor,
    required this.subColor,
  });

  @override
  State<_InteractiveVideoCard> createState() => _InteractiveVideoCardState();
}

class _InteractiveVideoCardState extends State<_InteractiveVideoCard> {
  bool _isShortNotesExpanded = false;
  bool _isExamExpanded = false;
  bool _isLoadingData = false;

  String? _pdfUrl;
  List<QuestionModel> _questions = [];
  bool _hasLoadedData = false;

  int? _selectedAnswerIndex;
  bool _hasAnsweredPreview = false;

  Future<void> _fetchIntegratedData() async {
    if (_hasLoadedData) return;
    setState(() {
      _isLoadingData = true;
    });
    try {
      final pdf = await ShortNoteService.getPdfUrl(
        grade: widget.video.grade,
        subject: widget.video.subject,
        unitNumber: widget.video.unitNumber,
      );
      final qList = await QuizService.fetchPracticeQuestions(
        grade: widget.video.grade,
        subject: widget.video.subject,
        unit: widget.video.unitNumber,
      );
      setState(() {
        _pdfUrl = pdf;
        _questions = qList;
        _hasLoadedData = true;
        _isLoadingData = false;
      });
    } catch (_) {
      setState(() {
        _isLoadingData = false;
      });
    }
  }

  void _toggleShortNotes() {
    setState(() {
      _isShortNotesExpanded = !_isShortNotesExpanded;
      if (_isShortNotesExpanded) {
        _isExamExpanded = false;
        _fetchIntegratedData();
      }
    });
  }

  void _toggleExam() {
    setState(() {
      _isExamExpanded = !_isExamExpanded;
      if (_isExamExpanded) {
        _isShortNotesExpanded = false;
        _fetchIntegratedData();
      }
    });
  }

  bool _isVideoDownloaded = false;
  bool _isVideoDownloading = false;
  double _videoDownloadProgress = 0.0;
  VideoModel? _localVideo;

  @override
  void initState() {
    super.initState();
    _localVideo = widget.video;
    _isVideoDownloaded = widget.video.isOfflineDownloaded ||
        OfflineManager.isDownloadedSync(widget.video.id);
  }

  void _playVideo() {
    VideoLessonScreen.openVideo(
      context,
      video: _localVideo ?? widget.video,
      isDarkMode: !widget.isLight,
      languageCode: widget.isAmharic ? 'am' : 'en',
    ).then((_) {
      if (mounted) {
        setState(() {
          _isVideoDownloaded = (_localVideo ?? widget.video).isOfflineDownloaded ||
              OfflineManager.isDownloadedSync(widget.video.id);
        });
      }
    });
  }

  Future<void> _downloadVideoLesson(bool isUnlocked) async {
    if (!isUnlocked) {
      AccountUpgradeDialog.show(
        context,
        isDarkMode: !widget.isLight,
        languageCode: widget.isAmharic ? 'am' : 'en',
        initialGrade: widget.video.grade,
      );
      return;
    }

    if (_isVideoDownloading) return;

    if (_isVideoDownloaded) {
      _playVideo();
      return;
    }

    setState(() {
      _isVideoDownloading = true;
      _videoDownloadProgress = 0.05;
    });

    try {
      final saved = await DownloadService.downloadVideo(
        video: _localVideo ?? widget.video,
        onProgress: (p, _, __) {
          if (mounted) {
            setState(() => _videoDownloadProgress = p);
          }
        },
      );
      if (mounted) {
        setState(() {
          _localVideo = saved;
          _isVideoDownloading = false;
          _isVideoDownloaded = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isAmharic
                  ? 'ቪዲዮው ከመስመር ውጭ በተሳካ ሁኔታ ወርዷል!'
                  : 'Video lesson saved for offline viewing!',
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isVideoDownloading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isAmharic ? 'ማውረድ አልተሳካም: $e' : 'Download failed: $e',
            ),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isUnlocked = widget.video.unitNumber <= 1 ||
        SubscriptionService.isUnitAccessibleSync(
          widget.video.grade,
          widget.video.unitNumber,
          subject: widget.video.subject,
        );

    final cardBg = widget.isLight ? Colors.white : const Color(0xFF1E293B);
    final borderColor = widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    final VideoModel activeVid = _localVideo ?? widget.video;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: !isUnlocked
              ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
              : borderColor,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: widget.isLight ? 0.04 : 0.2),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. PURE 16:9 FULL COVER THUMBNAIL (ZERO INNER SHADOW / ZERO OVERLAY)
          GestureDetector(
            onTap: () {
              if (!isUnlocked) {
                AccountUpgradeDialog.show(
                  context,
                  isDarkMode: !widget.isLight,
                  languageCode: widget.isAmharic ? 'am' : 'en',
                  initialGrade: widget.video.grade,
                );
              } else {
                _playVideo();
              }
            },
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: (!kIsWeb &&
                      activeVid.localThumbnailPath != null &&
                      activeVid.localThumbnailPath!.isNotEmpty &&
                      File(activeVid.localThumbnailPath!).existsSync())
                  ? Image.file(
                      File(activeVid.localThumbnailPath!),
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => (activeVid.effectiveCoverUrl.isNotEmpty && activeVid.effectiveCoverUrl.startsWith('http'))
                          ? Image.network(
                              activeVid.effectiveCoverUrl,
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                color: const Color(0xFF0F172A),
                                child: Center(
                                  child: Icon(
                                    !isUnlocked ? Icons.lock_rounded : Icons.video_library_rounded,
                                    size: 40,
                                    color: !isUnlocked ? const Color(0xFFF59E0B) : Colors.white24,
                                  ),
                                ),
                              ),
                            )
                          : Container(
                              color: const Color(0xFF0F172A),
                              child: Center(
                                child: Icon(
                                  !isUnlocked ? Icons.lock_rounded : Icons.video_library_rounded,
                                  size: 40,
                                  color: !isUnlocked ? const Color(0xFFF59E0B) : Colors.white24,
                                ),
                              ),
                            ),
                    )
                  : (activeVid.effectiveCoverUrl.isNotEmpty && activeVid.effectiveCoverUrl.startsWith('http'))
                      ? Image.network(
                          activeVid.effectiveCoverUrl,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) => Container(
                            color: const Color(0xFF0F172A),
                            child: Center(
                              child: Icon(
                                !isUnlocked ? Icons.lock_rounded : Icons.video_library_rounded,
                                size: 40,
                                color: !isUnlocked ? const Color(0xFFF59E0B) : Colors.white24,
                              ),
                            ),
                          ),
                        )
                      : Container(
                          color: const Color(0xFF0F172A),
                          child: Center(
                            child: Icon(
                              !isUnlocked ? Icons.lock_rounded : Icons.video_library_rounded,
                              size: 40,
                              color: !isUnlocked ? const Color(0xFFF59E0B) : Colors.white24,
                            ),
                          ),
                        ),
            ),
          ),

          // 2. Title, Metadata Badges, Offline Download & Continue Button
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Grade ${widget.video.grade} • ${widget.video.subject}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Unit ${widget.video.unitNumber} • Part ${widget.video.partNumber}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: widget.isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        widget.video.durationText ?? '15 mins',
                        style: TextStyle(
                          color: widget.subColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  widget.video.title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: widget.textColor,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  (widget.video.description != null && widget.video.description!.isNotEmpty)
                      ? widget.video.description!
                      : (widget.isAmharic
                          ? 'ይህ ቪዲዮ የ${widget.video.subject} ምዕራፍ ${widget.video.unitNumber} ዋና ዋና ፅንሰ-ሀሳቦችን እና ፈተና ተኮር ትንታኔዎችን የያዘ ነው።'
                          : 'Comprehensive lecture breaking down core syllabus formulas and concepts for this unit.'),
                  style: TextStyle(
                    fontSize: 12,
                    color: widget.subColor,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),

                // Video Download + Continue Action Row
                Row(
                  children: [
                    // Real-time Offline Download Button
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _downloadVideoLesson(isUnlocked),
                        icon: _isVideoDownloading
                            ? SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  value: _videoDownloadProgress > 0.05 ? _videoDownloadProgress : null,
                                  color: const Color(0xFF0284C7),
                                ),
                              )
                            : Icon(
                                _isVideoDownloaded ? Icons.check_circle_rounded : Icons.download_rounded,
                                size: 16,
                                color: _isVideoDownloaded
                                    ? const Color(0xFF10B981)
                                    : (widget.isLight ? const Color(0xFF0D2353) : Colors.white),
                              ),
                        label: Text(
                          _isVideoDownloading
                              ? '${(_videoDownloadProgress * 100).toInt()}%'
                              : (_isVideoDownloaded
                                  ? (widget.isAmharic ? 'ወርዷል (Offline)' : 'Saved Offline')
                                  : (widget.isAmharic ? 'አውርድ (Offline)' : 'Download')),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _isVideoDownloaded
                                ? const Color(0xFF10B981)
                                : (widget.isLight ? const Color(0xFF0D2353) : Colors.white),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: _isVideoDownloaded ? const Color(0xFF10B981) : borderColor,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Prominent "Continue" Button -> opens YouTube Watch & Video Parts Page
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          if (!isUnlocked) {
                            AccountUpgradeDialog.show(
                              context,
                              isDarkMode: !widget.isLight,
                              languageCode: widget.isAmharic ? 'am' : 'en',
                              initialGrade: widget.video.grade,
                            );
                          } else {
                            _playVideo();
                          }
                        },
                        icon: Icon(
                          !isUnlocked ? Icons.lock_rounded : Icons.play_circle_fill_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              !isUnlocked
                                  ? (widget.isAmharic ? 'ይክፈቱ' : 'Unlock')
                                  : (widget.isAmharic ? 'ቀጥል (Continue)' : 'Continue'),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_forward_rounded, size: 13, color: Colors.white),
                          ],
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: !isUnlocked
                              ? const Color(0xFFD97706)
                              : const Color(0xFFEF4444),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1),
                ),

                // Interactive Expandable Tabs
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: _toggleShortNotes,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _isShortNotesExpanded
                                ? const Color(0xFFEF4444).withValues(alpha: 0.1)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _isShortNotesExpanded
                                  ? const Color(0xFFEF4444)
                                  : borderColor,
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.menu_book_rounded,
                                size: 14,
                                color: _isShortNotesExpanded ? const Color(0xFFEF4444) : widget.subColor,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                widget.isAmharic ? 'ማስታወሻ (Notes)' : 'Short Note',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: _isShortNotesExpanded ? const Color(0xFFEF4444) : widget.textColor,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                _isShortNotesExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                size: 14,
                                color: _isShortNotesExpanded ? const Color(0xFFEF4444) : widget.subColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: _toggleExam,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _isExamExpanded
                                ? const Color(0xFF0284C7).withValues(alpha: 0.1)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _isExamExpanded
                                  ? const Color(0xFF0284C7)
                                  : borderColor,
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.quiz_rounded,
                                size: 14,
                                color: _isExamExpanded ? const Color(0xFF0284C7) : widget.subColor,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                widget.isAmharic ? 'ፈተና (Exam)' : 'Practice Exam',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: _isExamExpanded ? const Color(0xFF0284C7) : widget.textColor,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                _isExamExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                size: 14,
                                color: _isExamExpanded ? const Color(0xFF0284C7) : widget.subColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Expanded Section Body
                if (_isLoadingData)
                  Container(
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    alignment: Alignment.center,
                    child: const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFFEF4444)),
                    ),
                  )
                else ...[
                  if (_isShortNotesExpanded) ...[
                    Container(
                      margin: const EdgeInsets.only(top: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: widget.isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A).withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.25)),
                      ),
                      child: _pdfUrl != null && _pdfUrl!.isNotEmpty
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: const BoxDecoration(
                                        color: Color(0x1FEF4444),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFEF4444), size: 18),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Unit ${widget.video.unitNumber} Short Note',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12.5,
                                              color: widget.textColor,
                                            ),
                                          ),
                                          Text(
                                            widget.isAmharic ? 'ለፈተና ዝግጅት የሚረዳ አጭር ማጠቃለያ ማስታወሻ' : 'Core syllabus summary for quick review',
                                            style: TextStyle(fontSize: 10.5, color: widget.subColor),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: () {
                                          if (!isUnlocked) {
                                            AccountUpgradeDialog.show(
                                              context,
                                              isDarkMode: !widget.isLight,
                                              languageCode: widget.isAmharic ? 'am' : 'en',
                                              initialGrade: widget.video.grade,
                                            );
                                            return;
                                          }
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => PdfViewerScreen(
                                                pdfUrl: _pdfUrl!,
                                                title: '${widget.video.subject} - Unit ${widget.video.unitNumber}',
                                                subject: widget.video.subject,
                                                grade: widget.video.grade,
                                                unitNumber: widget.video.unitNumber,
                                              ),
                                            ),
                                          );
                                        },
                                        icon: const Icon(Icons.chrome_reader_mode_rounded, size: 14),
                                        label: Text(
                                          widget.isAmharic ? 'ማስታወሻውን አንብብ' : 'Read Short Note',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFFEF4444),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(vertical: 8),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          elevation: 0,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      onPressed: () async {
                                        if (!isUnlocked) {
                                          AccountUpgradeDialog.show(
                                            context,
                                            isDarkMode: !widget.isLight,
                                            languageCode: widget.isAmharic ? 'am' : 'en',
                                            initialGrade: widget.video.grade,
                                          );
                                          return;
                                        }
                                        try {
                                          await OfflineManager.saveOfflinePdf(
                                            unitId: '${widget.video.subject.toLowerCase()}_g${widget.video.grade}_u${widget.video.unitNumber}',
                                            pdfUrl: _pdfUrl!,
                                            grade: widget.video.grade,
                                            unit: widget.video.unitNumber,
                                            subject: widget.video.subject,
                                            title: '${widget.video.subject} - Unit ${widget.video.unitNumber}',
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  widget.isAmharic
                                                      ? 'ፒዲኤፍ ማስታወሻው ኦፍላይን ወርዷል!'
                                                      : 'PDF note downloaded for offline access!',
                                                ),
                                                backgroundColor: const Color(0xFF10B981),
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          }
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Notice: $e'),
                                                backgroundColor: Colors.amber,
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      icon: const Icon(Icons.download_rounded, size: 14),
                                      label: Text(
                                        widget.isAmharic ? 'አውርድ' : 'Download',
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.teal,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        elevation: 0,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  widget.isAmharic
                                      ? 'ለዚህ ምዕራፍ ማስታወሻ (PDF) ገና አልተጫነም'
                                      : 'No short note PDF uploaded for this unit yet.',
                                  style: TextStyle(fontSize: 12, color: widget.subColor, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                    ),
                  ],
                  if (_isExamExpanded) ...[
                    Container(
                      margin: const EdgeInsets.only(top: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: widget.isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A).withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.25)),
                      ),
                      child: _questions.isNotEmpty
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: const BoxDecoration(
                                        color: Color(0x1F0284C7),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.quiz_rounded, color: Color(0xFF0284C7), size: 18),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            widget.isAmharic
                                                ? 'ምዕራፍ ${widget.video.unitNumber} - ${_questions.length} ጥያቄዎች አሉ'
                                                : 'Unit ${widget.video.unitNumber} Exam • ${_questions.length} Qs Available',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12.5,
                                              color: widget.textColor,
                                            ),
                                          ),
                                          Text(
                                            widget.isAmharic ? 'የፈተና ጊዜን እና መልሶችን የያዘ የልምምድ ፈተና' : 'Full interactive exam with instant grading',
                                            style: TextStyle(fontSize: 10.5, color: widget.subColor),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: widget.isLight ? Colors.white : const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          widget.isAmharic ? 'የፈተና ጥያቄ ቅምሻ' : 'EXAM SAMPLE PREVIEW',
                                          style: GoogleFonts.poppins(
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.orange.shade800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _questions[0].questionText,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: widget.textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ...List.generate(
                                        _questions[0].options.take(2).length,
                                        (optIndex) {
                                          final opt = _questions[0].options[optIndex];
                                          final bool isSelected = _selectedAnswerIndex == optIndex;
                                          final bool isCorrect = opt.isCorrect;

                                          Color optBorderColor = borderColor;
                                          Color optBgColor = Colors.transparent;

                                          if (_hasAnsweredPreview) {
                                            if (isCorrect) {
                                              optBorderColor = const Color(0xFF10B981);
                                              optBgColor = const Color(0xFF10B981).withValues(alpha: 0.12);
                                            } else if (isSelected) {
                                              optBorderColor = const Color(0xFFEF4444);
                                              optBgColor = const Color(0xFFEF4444).withValues(alpha: 0.12);
                                            }
                                          } else if (isSelected) {
                                            optBorderColor = const Color(0xFF0284C7);
                                            optBgColor = const Color(0xFF0284C7).withValues(alpha: 0.08);
                                          }

                                          return GestureDetector(
                                            onTap: () {
                                              if (_hasAnsweredPreview) return;
                                              setState(() {
                                                _selectedAnswerIndex = optIndex;
                                                _hasAnsweredPreview = true;
                                              });
                                            },
                                            child: Container(
                                              margin: const EdgeInsets.only(bottom: 4),
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                              decoration: BoxDecoration(
                                                color: optBgColor,
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: optBorderColor),
                                              ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 14,
                                                    height: 14,
                                                    decoration: BoxDecoration(
                                                      color: isSelected ? optBorderColor : Colors.transparent,
                                                      shape: BoxShape.circle,
                                                      border: Border.all(color: optBorderColor),
                                                    ),
                                                    child: isSelected
                                                        ? Icon(
                                                            isCorrect ? Icons.check : Icons.close,
                                                            size: 10,
                                                            color: Colors.white,
                                                          )
                                                        : null,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                    child: Text(
                                                      opt.text,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(fontSize: 11, color: widget.textColor),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      if (!isUnlocked) {
                                        AccountUpgradeDialog.show(
                                          context,
                                          isDarkMode: !widget.isLight,
                                          languageCode: widget.isAmharic ? 'am' : 'en',
                                          initialGrade: widget.video.grade,
                                        );
                                        return;
                                      }
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => QuizScreen(
                                            grade: widget.video.grade,
                                            subject: widget.video.subject,
                                            unit: widget.video.unitNumber,
                                            mode: QuizMode.practice,
                                          ),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.play_circle_fill_rounded, size: 14),
                                    label: Text(
                                      widget.isAmharic ? 'የልምምድ ፈተናውን ጀምር' : 'Start Practice Exam',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF0284C7),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 9),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      elevation: 0,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  widget.isAmharic
                                      ? 'ለዚህ ምዕራፍ የልምምድ ፈተናዎች ገና አልተጫኑም'
                                      : 'No practice exam questions uploaded for this unit yet.',
                                  style: TextStyle(fontSize: 12, color: widget.subColor, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
