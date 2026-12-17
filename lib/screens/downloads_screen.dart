import '../services/quiz_service.dart';
import '../services/screen_security_service.dart';
import '../services/session_guard.dart';
import '../services/subscription_service.dart';
import '../widgets/locked_unit_paywall_dialog.dart';
import 'entrance_exam/entrance_exam_screen.dart';
import 'how_to_start_screen.dart';
import 'pdf_viewer_screen.dart';
import 'quiz_screen.dart';
import 'video_lesson_screen.dart';

class DownloadsHubScreen extends StatefulWidget {
  final int? initialGrade;
  final String? initialSubject;
  final int initialTabIndex; // 0 for Quiz, 1 for PDFs, 2 for Videos
  final bool isEmbedded;
  final VoidCallback? onBrowseCurriculum;

  const DownloadsHubScreen({
    super.key,
    this.initialGrade,
    this.initialSubject,
    this.initialTabIndex = 0,
    this.isEmbedded = false,
    this.onBrowseCurriculum,
  });

  @override
  State<DownloadsHubScreen> createState() => _DownloadsHubScreenState();
}

typedef DownloadsScreen = DownloadsHubScreen;

class _DownloadsHubScreenState extends State<DownloadsHubScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<OfflinePdfModel> _allPdfs = [];
  List<OfflinePdfModel> _filteredPdfs = [];

  List<OfflineQuestionPackage> _allQuestionPkgs = [];
  List<OfflineQuestionPackage> _filteredQuestionPkgs = [];

  List<OfflineExamSubjectStatus> _allEntranceExams = [];
  List<OfflineExamSubjectStatus> _filteredEntranceExams = [];

  List<VideoModel> _allVideos = [];
  List<VideoModel> _filteredVideos = [];

  bool _isLoading = true;
  String _searchQuery = '';
  int? _selectedGradeFilter;
  String? _selectedSubjectFilter;
  String _selectedQuestionMode = 'all';

  @override
  void initState() {
    super.initState();
    ScreenSecurityService.enable();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _tabController.addListener(() {
      if (mounted) {
        setState(() {
          _selectedGradeFilter = null;
          _selectedSubjectFilter = null;
          _applyFilters();
        });
      }
    });
    _selectedGradeFilter = widget.initialGrade;
    _selectedSubjectFilter = widget.initialSubject;
    _loadAllDownloads();
    OfflineManager.addListener(_onOfflineChanged);
    SubscriptionService.addListener(_onSubscriptionChanged);
  }

  @override
  void dispose() {
    ScreenSecurityService.disable();
    _tabController.dispose();
    OfflineManager.removeListener(_onOfflineChanged);
    SubscriptionService.removeListener(_onSubscriptionChanged);
    super.dispose();
  }
  
  
   String _searchQuery = '';
  int? _selectedGradeFilter;
  String _selectedQuestionMode = 'all'; // 'all', 'practice', 'exam'

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _selectedGradeFilter = widget.initialGrade;
    _loadAllDownloads();
    OfflineManager.addListener(_onOfflineChanged);
    SubscriptionService.addListener(_onSubscriptionChanged);
  }

  @override
  void dispose() {
    _tabController.dispose();
    OfflineManager.removeListener(_onOfflineChanged);
    SubscriptionService.removeListener(_onSubscriptionChanged);
    super.dispose();
  }

  void _onOfflineChanged() {
    if (mounted) {
      _loadAllDownloads();
    }
  }

  void _onSubscriptionChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _loadAllDownloads() async {
    setState(() => _isLoading = true);

    await SubscriptionService.init();
    final pdfs = await OfflineManager.getAllOfflinePdfs();
    final pkgs = await OfflineManager.getAllQuestionPackages();
    final entranceExams =
        await EntranceExamDb.getDownloadedOfflineExamStatuses();
    final videos = await OfflineManager.getOfflineVideos();

    if (mounted) {
      setState(() {
        _allPdfs = pdfs;
        _allQuestionPkgs = pkgs;
        _allEntranceExams = entranceExams;
        _allVideos = videos;
        _applyFilters();
        _isLoading = false;
      });
    }
  }

  void _applyFilters() {
    final query = _searchQuery.toLowerCase().trim();

    List<OfflinePdfModel> pdfResults = List.from(_allPdfs);
    if (_selectedGradeFilter != null) {
      pdfResults =
          pdfResults.where((item) => item.grade == _selectedGradeFilter).toList();
    }
    if (query.isNotEmpty) {
      pdfResults = pdfResults.where((item) {
        final tMatch = item.title.toLowerCase().contains(query);
        final sMatch = item.subject.toLowerCase().contains(query);
        final uMatch = 'unit ${item.unit}'.contains(query);
        return tMatch || sMatch || uMatch;
      }).toList();
    }

    List<OfflineQuestionPackage> pkgResults = List.from(_allQuestionPkgs);
    if (_selectedGradeFilter != null) {
      pkgResults =
          pkgResults.where((item) => item.grade == _selectedGradeFilter).toList();
    }
    if (_selectedQuestionMode == 'practice') {
      pkgResults = pkgResults
          .where((item) =>
              (item.mcqCount +
                  item.trueFalseCount +
                  item.blankCount +
                  item.matchingCount) >
              0)
          .toList();
    } else if (_selectedQuestionMode == 'exam') {
      pkgResults = pkgResults.where((item) => item.examCount > 0).toList();
    }
    if (query.isNotEmpty) {
      pkgResults = pkgResults.where((item) {
        final tMatch = item.title.toLowerCase().contains(query);
        final sMatch = item.subject.toLowerCase().contains(query);
        final uMatch = 'unit ${item.unit}'.contains(query);
        return tMatch || sMatch || uMatch;
      }).toList();
    }

    List<OfflineExamSubjectStatus> entranceResults =
        _selectedQuestionMode == 'practice'
            ? <OfflineExamSubjectStatus>[]
            : List.from(_allEntranceExams);
    if (_selectedGradeFilter != null && _selectedGradeFilter != 12) {
      entranceResults = <OfflineExamSubjectStatus>[];
    }
    if (query.isNotEmpty) {
      entranceResults = entranceResults.where((item) {
        final sMatch = item.subject.toLowerCase().contains(query);
        final stMatch = item.stream.toLowerCase().contains(query);
        return sMatch ||
            stMatch ||
            'grade 12'.contains(query) ||
            'entrance'.contains(query);
      }).toList();
    }

    List<VideoModel> videoResults = List.from(_allVideos);
    if (_selectedGradeFilter != null) {
      if (_selectedGradeFilter == 0) {
        videoResults = videoResults
            .where((item) =>
                item.grade == 0 || item.isHowToStart || item.isMotivation)
            .toList();
      } else {
        videoResults = videoResults
            .where((item) =>
                item.grade == _selectedGradeFilter &&
                !item.isHowToStart &&
                !item.isMotivation &&
                item.grade != 0)
            .toList();
      }
    }
    if (query.isNotEmpty) {
      videoResults = videoResults.where((item) {
        final tMatch = item.title.toLowerCase().contains(query);
        final sMatch = item.subject.toLowerCase().contains(query);
        final uMatch = 'unit ${item.unitNumber}'.contains(query);
        return tMatch || sMatch || uMatch;
      }).toList();
    }

    setState(() {
      _filteredPdfs = pdfResults;
      _filteredQuestionPkgs = pkgResults;
      _filteredEntranceExams = entranceResults;
      _filteredVideos = videoResults;
    });
  }

  bool _isPdfExpired(OfflinePdfModel item) {
    if (item.unit <= 1) return false;
    return !SubscriptionService.isPdfUnitAccessibleSync(
      item.grade,
      item.unit,
      subject: item.subject,
    );
  }

  bool _isQuestionPkgExpired(OfflineQuestionPackage pkg) {
    if (pkg.unit <= 1) return false;
    return !SubscriptionService.isQuizUnitAccessibleSync(
      pkg.grade,
      pkg.unit,
      subject: pkg.subject,
    );
  }

  bool _isVideoExpired(VideoModel video) {
    if (video.grade <= 0 ||
        video.isHowToStart ||
        video.isMotivation ||
        video.unitNumber <= 1) {
      return false;
    }
    return !SubscriptionService.isVideoUnitAccessibleSync(
      video.grade,
      video.unitNumber,
      subject: video.subject,
    );
  }
  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 KB';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Color _getSubjectColor(String subject) {
    final s = subject.toLowerCase();
    if (s.contains('math')) return const Color(0xFF2563EB);
    if (s.contains('bio')) return const Color(0xFF10B981);
    if (s.contains('phys')) return const Color(0xFFEF4444);
    if (s.contains('chem')) return const Color(0xFF8B5CF6);
    if (s.contains('civ')) return const Color(0xFF64748B);
    if (s.contains('geog') || s.contains('geo')) return const Color(0xFF0D9488);
    if (s.contains('hist')) return const Color(0xFFD97706);
    if (s.contains('agri')) return const Color(0xFF16A34A);
    if (s.contains('econ')) return const Color(0xFF0284C7);
    return const Color(0xFF2563EB);
  }

  IconData _getSubjectIcon(String subject) {
    final s = subject.toLowerCase();
    if (s.contains('math')) return Icons.functions_rounded;
    if (s.contains('bio')) return Icons.biotech_rounded;
    if (s.contains('phys')) return Icons.bolt_rounded;
    if (s.contains('chem')) return Icons.science_rounded;
    if (s.contains('civ')) return Icons.gavel_rounded;
    if (s.contains('geog') || s.contains('geo')) return Icons.public_rounded;
    if (s.contains('hist')) return Icons.account_balance_rounded;
    if (s.contains('agri')) return Icons.agriculture_rounded;
    if (s.contains('econ')) return Icons.trending_up_rounded;
    return Icons.menu_book_rounded;
  }

  Future<bool> _verifySessionIfAuthenticated() async {
    if (await CredentialAuthService.isAuthenticated()) {
      if (!mounted) return false;
      return await SessionGuard.verifySessionBeforeAccess(context: context);
    }
    return true;
  }

  void _openPdf(OfflinePdfModel item) async {
    final sessionValid = await _verifySessionIfAuthenticated();
    if (!sessionValid || !mounted) return;

    final hasAccess = await SubscriptionService.isPdfUnitAccessible(
      item.grade,
      item.unit,
      subject: item.subject,
    );
    if (!hasAccess && mounted) {
      final appConfig = AppStateProvider.of(context);
      await LockedUnitPaywallDialog.show(
        context,
        grade: item.grade,
        subject: item.subject,
        unitNumber: item.unit,
        customTitle: 'Grade ${item.grade} ${item.subject} - Unit ${item.unit}',
        customSubtitle: appConfig.languageCode == 'am'
            ? 'የዚህ ማስታወሻ የአገልግሎት ጊዜ አብቅቷል። ዳግም ሳያወርዱ ለሰዓታት ወይም ለቀናት ለመክፈት ፓኬጅ ይግዙ።'
            : 'Your access expired. Your file is saved safely — renew to unlock immediately without re-downloading.',
        isDarkMode: appConfig.isDarkMode,
        languageCode: appConfig.languageCode,
        onUnlocked: _loadAllDownloads,
      );
      return;
    }

    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => PdfViewerScreen(
          pdfUrl: item.pdfUrl,
          title: item.title,
          subject: item.subject,
          grade: item.grade,
          unitNumber: item.unit,
          localFilePath: item.localPath.isNotEmpty ? item.localPath : null,
        ),
      ),
    );
  }

  void _startOfflineQuiz(OfflineQuestionPackage pkg,
      {required QuizMode mode, String initialType = 'all'}) async {
    final sessionValid = await _verifySessionIfAuthenticated();
    if (!sessionValid || !mounted) return;

    final hasAccess = await SubscriptionService.isQuizUnitAccessible(
      pkg.grade,
      pkg.unit,
      subject: pkg.subject,
    );
    if (!hasAccess && mounted) {
      final appConfig = AppStateProvider.of(context);
      await LockedUnitPaywallDialog.show(
        context,
        grade: pkg.grade,
        subject: pkg.subject,
        unitNumber: pkg.unit,
        customTitle: 'Grade ${pkg.grade} ${pkg.subject} - Unit ${pkg.unit}',
        customSubtitle: appConfig.languageCode == 'am'
            ? 'የዚህ ጥያቄ ስብስብ የአገልግሎት ጊዜ አብቅቷል። ዳግም ሳያወርዱ ለሰዓታት ወይም ለቀናት ለመክፈት ፓኬጅ ይግዙ።'
            : 'Your access expired. Your saved questions are safe — renew to unlock without re-downloading.',
        isDarkMode: appConfig.isDarkMode,
        languageCode: appConfig.languageCode,
        onUnlocked: _loadAllDownloads,
      );
      return;
    }

    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => QuizScreen(
          grade: pkg.grade,
          subject: pkg.subject,
          unit: pkg.unit,
          isOffline: true,
          offlineUnitId: pkg.unitId,
          mode: mode,
          initialQuestionType: initialType,
        ),
      ),
    );
  }

  Future<void> _startOfflineEntranceExam(OfflineExamSubjectStatus status) async {
    final sessionValid = await _verifySessionIfAuthenticated();
    if (!sessionValid || !mounted) return;
    final appConfig = AppStateProvider.of(context);
    final stream = status.stream.toLowerCase() == 'social'
        ? EntranceStream.social
        : EntranceStream.natural;
    final subjects = EntranceSubjectMeta.subjectsForStream(stream);
    final meta = subjects.firstWhere(
      (m) => m.name.toLowerCase() == status.subject.toLowerCase(),
      orElse: () => EntranceSubjectMeta(
        name: status.subject,
        amharicName: status.subject,
        subtitle: 'Grade 12 ${stream.key} Entrance Exam',
        icon: _getSubjectIcon(status.subject),
        accentColor: _getSubjectColor(status.subject),
        queryStems: [status.subject.toLowerCase()],
        stream: stream,
      ),
    );
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EntranceExamScreen(
          stream: stream,
          subjectMeta: meta,
          isDarkMode: appConfig.isDarkMode,
          languageCode: appConfig.languageCode,
          preferOffline: true,
        ),
      ),
    );
    if (mounted) _loadAllDownloads();
  }

  Future<void> _deleteOfflineEntranceExam(
      OfflineExamSubjectStatus status) async {
    await EntranceExamDb.deleteOfflineSubject(
      status.subject,
      stream: status.stream,
    );
    OfflineManager.notifyChanged();
    await _loadAllDownloads();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text('${status.subject} (${status.stream}) offline exam removed'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDeletePdf(OfflinePdfModel item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Delete Downloaded Note?',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Do you want to delete "${item.title}" (${_formatBytes(item.fileSize)}) from your local storage? You can re-download it anytime with an internet connection.',
          style: GoogleFonts.plusJakartaSans(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: GoogleFonts.plusJakartaSans(
                  color: Colors.grey.shade600, fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(
              'Delete',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await OfflineManager.deleteOfflinePdf(item.unitId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${item.title} deleted successfully'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteQuestionPackage(OfflineQuestionPackage pkg) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Delete Question Package?',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Do you want to delete "${pkg.title}" (${pkg.totalQuestions} questions) from your offline database? You will need an internet connection to practice this unit again.',
          style: GoogleFonts.plusJakartaSans(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: GoogleFonts.plusJakartaSans(
                  color: Colors.grey.shade600, fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(
              'Delete',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await OfflineManager.deleteQuestionPackage(pkg.unitId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${pkg.title} deleted successfully'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _confirmClearAllDownloads() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.delete_forever_rounded,
                color: Color(0xFFEF4444), size: 28),
            const SizedBox(width: 10),
            Text(
              'Clear All Downloads?',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        content: Text(
          'This will permanently remove all ${_allPdfs.length} PDF Notes, ${_allQuestionPkgs.length} Question Packages, ${_allEntranceExams.length} Entrance Exams, and ${_allVideos.length} Videos from your device storage.',
          style: GoogleFonts.plusJakartaSans(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Keep Files',
              style: GoogleFonts.plusJakartaSans(
                  color: Colors.grey.shade600, fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(
              'Clear All',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await OfflineManager.deleteAllDownloads();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All downloaded files cleared successfully'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
  
  
  
 @override
  Widget build(BuildContext context) {
    final appConfig = AppStateProvider.of(context);
    final isDark = appConfig.isDarkMode;
    final isAm = appConfig.languageCode == 'am';

    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: widget.isEmbedded
          ? null
          : AppBar(
              elevation: 0,
              backgroundColor: cardBg,
              iconTheme: IconThemeData(color: textColor),
              title: Text(
                isAm ? 'ከመስመር ውጭ (Offline)' : 'Offline Downloads',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              actions: [
                if (_allPdfs.isNotEmpty ||
                    _allQuestionPkgs.isNotEmpty ||
                    _allVideos.isNotEmpty)
                  IconButton(
                    tooltip: isAm ? 'ሁሉንም አጥፋ' : 'Clear All',
                    icon: const Icon(Icons.delete_sweep_rounded,
                        color: Color(0xFFEF4444)),
                    onPressed: _confirmClearAllDownloads,
                  ),
                IconButton(
                  tooltip: isAm ? 'አድስ' : 'Refresh',
                  icon: Icon(Icons.refresh_rounded, color: textColor),
                  onPressed: _loadAllDownloads,
                ),
              ],
            ),
      body: SafeArea(
        child: Column(
          children: [
            // Breadcrumb Navigation Header (All Grades > Grade X > Subject)
            if (_selectedGradeFilter != null)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () {
                        setState(() {
                          if (_selectedSubjectFilter != null) {
                            _selectedSubjectFilter = null;
                          } else {
                            _selectedGradeFilter = null;
                          }
                          _applyFilters();
                        });
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.arrow_back_ios_new_rounded,
                                size: 13, color: Color(0xFF0284C7)),
                            const SizedBox(width: 4),
                            Text(
                              isAm ? 'ተመለስ' : 'Back',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0284C7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _selectedSubjectFilter != null
                            ? '${_selectedGradeFilter == 0 ? (isAm ? "መመሪያዎች" : "Tutorials") : "Grade $_selectedGradeFilter"} • $_selectedSubjectFilter'
                            : (_selectedGradeFilter == 0
                                ? (isAm ? 'መመሪያዎች (Tutorials)' : 'Tutorials')
                                : 'Grade $_selectedGradeFilter'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

            // Main Drill-Down Content
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Color(0xFF0284C7)),
                      ),
                    )
                  : _buildDrillDownTabContent(
                      isDark, isAm, cardBg, textColor, subColor, borderColor),
            ),

            // Bottom Pinned Tabs: QUIZ | PDF | VIDEO (Easy Thumb Access)
            _buildBottomTabsBar(
                isDark, isAm, cardBg, textColor, subColor, borderColor),
          ],
        ),
      ),
    );
  }

  Widget _buildDrillDownTabContent(
    bool isDark,
    bool isAm,
    Color cardBg,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    final tabIdx = _tabController.index;

    // 1. Level 0: Grade Folder Cards (Only Grades that actually have downloads)
    if (_selectedGradeFilter == null) {
      final Map<int, int> gradeCounts = {};
      if (tabIdx == 0) {
        for (final q in _allQuestionPkgs) {
          gradeCounts[q.grade] = (gradeCounts[q.grade] ?? 0) + 1;
        }
        if (_allEntranceExams.isNotEmpty) {
          gradeCounts[12] = (gradeCounts[12] ?? 0) + _allEntranceExams.length;
        }
      } else if (tabIdx == 1) {
        for (final p in _allPdfs) {
          gradeCounts[p.grade] = (gradeCounts[p.grade] ?? 0) + 1;
        }
      } else {
        for (final v in _allVideos) {
          final g = (v.isHowToStart || v.isMotivation || v.grade == 0)
              ? 0
              : v.grade;
          gradeCounts[g] = (gradeCounts[g] ?? 0) + 1;
        }
      }

      if (gradeCounts.isEmpty) {
        return _buildEmptyState(
          icon: tabIdx == 0
              ? Icons.quiz_outlined
              : (tabIdx == 1
                  ? Icons.picture_as_pdf_outlined
                  : Icons.smart_display_outlined),
          title: tabIdx == 0
              ? (isAm ? 'የወረደ ጥያቄ የለም' : 'No Downloaded Question Sets')
              : (tabIdx == 1
                  ? (isAm ? 'የወረደ ማስታወሻ የለም' : 'No Downloaded PDF Notes')
                  : (isAm ? 'የወረደ ቪዲዮ የለም' : 'No Downloaded Videos')),
          description: isAm
              ? 'ያለ ኢንተርኔት ለማጥናት ከላይብረሪ ወይም ከቪዲዮ ገጽ ላይ ያውርዱ።'
              : 'Download notes, quizzes, or videos to study 100% offline.',
          textColor: textColor,
          subColor: subColor,
        );
      }

      final sortedGrades = gradeCounts.keys.toList()..sort();
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        itemCount: sortedGrades.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, idx) {
          final g = sortedGrades[idx];
          final count = gradeCounts[g] ?? 0;
          final label = g == 0
              ? (isAm ? 'መመሪያዎች እና Motivation' : 'Tutorials & Motivation')
              : (isAm ? '$gኛ ክፍል (Grade $g)' : 'Grade $g');

          return Material(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              onTap: () {
                setState(() {
                  _selectedGradeFilter = g;
                  _selectedSubjectFilter = null;
                  _applyFilters();
                });
              },
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: g == 0
                            ? const Icon(Icons.play_lesson_rounded,
                                color: Color(0xFF0284C7))
                            : Text(
                                '$g',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF0284C7),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isAm
                                ? '$count የወረዱ ፋይሎች'
                                : '$count downloaded item(s)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: subColor),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    // 2. Level 1: Subject Folders within Selected Grade
    if (_selectedSubjectFilter == null) {
      final Map<String, int> subjectCounts = {};
      if (tabIdx == 0) {
        for (final q in _filteredQuestionPkgs) {
          subjectCounts[q.subject] = (subjectCounts[q.subject] ?? 0) + 1;
        }
        for (final ex in _filteredEntranceExams) {
          final key = '${ex.subject} (Entrance)';
          subjectCounts[key] = (subjectCounts[key] ?? 0) + 1;
        }
      } else if (tabIdx == 1) {
        for (final p in _filteredPdfs) {
          subjectCounts[p.subject] = (subjectCounts[p.subject] ?? 0) + 1;
        }
      } else {
        for (final v in _filteredVideos) {
          subjectCounts[v.subject] = (subjectCounts[v.subject] ?? 0) + 1;
        }
      }

      final sortedSubjects = subjectCounts.keys.toList()..sort();
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        itemCount: sortedSubjects.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, idx) {
          final subj = sortedSubjects[idx];
          final count = subjectCounts[subj] ?? 0;
          final color = _getSubjectColor(subj);

          return Material(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              onTap: () {
                setState(() {
                  _selectedSubjectFilter = subj;
                });
              },
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(_getSubjectIcon(subj), color: color, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subj,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          Text(
                            isAm
                                ? '$count ምዕራፎች (Units)'
                                : '$count saved unit(s)',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: subColor),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    // 3. Level 2: Exact Units / Items inside Selected Subject
    final subjFilter = _selectedSubjectFilter!;
    if (tabIdx == 0) {
      final isEntranceSubj = subjFilter.endsWith(' (Entrance)');
      final cleanSubj = subjFilter.replaceAll(' (Entrance)', '');
      final entranceList = isEntranceSubj
          ? _filteredEntranceExams
              .where((e) => e.subject == cleanSubj)
              .toList()
          : <OfflineExamSubjectStatus>[];
      final pkgList = !isEntranceSubj
          ? _filteredQuestionPkgs
              .where((q) => q.subject == cleanSubj)
              .toList()
          : <OfflineQuestionPackage>[];

      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        itemCount: entranceList.length + pkgList.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (ctx, i) {
          if (i < entranceList.length) {
            return _buildEntranceExamOfflineCard(
              entranceList[i],
              cardBg,
              textColor,
              subColor,
              borderColor,
            );
          }
          return _buildQuestionPackageCard(
            pkgList[i - entranceList.length],
            cardBg,
            textColor,
            subColor,
            borderColor,
          );
        },
      );
    } else if (tabIdx == 1) {
      final pdfList = _filteredPdfs
          .where((p) => p.subject == subjFilter)
          .toList();
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        itemCount: pdfList.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (ctx, i) => _buildPdfCard(
          pdfList[i],
          cardBg,
          textColor,
          subColor,
          borderColor,
        ),
      );
    } else {
      final videoList = _filteredVideos
          .where((v) => v.subject == subjFilter)
          .toList();
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        itemCount: videoList.length,
        separatorBuilder: (_, __) => const SizedBox(height: 14),
        itemBuilder: (ctx, i) => _buildOfflineVideoCard(
          videoList[i],
          isDark,
          isAm,
          cardBg,
          textColor,
          subColor,
          borderColor,
        ),
      );
    }
  }

Widget _buildBottomTabsBar(
    bool isDark,
    bool isAm,
    Color cardBg,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    final activeIndex = _tabController.index;
    final tabs = [
      {
        'title': 'QUIZ',
        'count': _allQuestionPkgs.length + _allEntranceExams.length,
        'icon': Icons.offline_bolt_rounded,
      },
      {
        'title': 'PDF',
        'count': _allPdfs.length,
        'icon': Icons.picture_as_pdf_rounded,
      },
      {
        'title': 'VIDEO',
        'count': _allVideos.length,
        'icon': Icons.smart_display_rounded,
      },
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 72, 10),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final tab = tabs[index];
          final bool isSelected = activeIndex == index;
          const Color tabColor = Color(0xFF0284C7);

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: InkWell(
                onTap: () {
                  _tabController.animateTo(index);
                  setState(() {
                    _selectedGradeFilter = null;
                    _selectedSubjectFilter = null;
                  });
                },
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? tabColor.withValues(alpha: isDark ? 0.25 : 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? tabColor : borderColor,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        tab['icon'] as IconData,
                        size: 15,
                        color: isSelected ? tabColor : subColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        tab['title'] as String,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          fontWeight:
                              isSelected ? FontWeight.w900 : FontWeight.w700,
                          color: isSelected ? tabColor : textColor,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '(${tab['count']})',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: isSelected ? tabColor : subColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }  
  
  
  
  
  
  
  
  
  Widget _buildExpiredBadge(bool isAm) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_clock_rounded,
              size: 11, color: Color(0xFFD97706)),
          const SizedBox(width: 4),
          Text(
            isAm ? 'ጊዜው አልቋል (Locked)' : 'Expired (Locked)',
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              color: Color(0xFFD97706),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOfflineVideoCard(
    VideoModel video,
    bool isDark,
    bool isAm,
    Color cardBg,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    final Color themeColor = _getSubjectColor(video.subject);
    final String coverUrl = video.effectiveCoverUrl;
    final bool isExpired = _isVideoExpired(video);

    void openVideoWatchPage() async {
      final sessionValid = await _verifySessionIfAuthenticated();
      if (!sessionValid || !mounted) return;

      if (isExpired) {
        final hasAccess = await SubscriptionService.isVideoUnitAccessible(
          video.grade,
          video.unitNumber,
          subject: video.subject,
        );
        if (!hasAccess && mounted) {
          await LockedUnitPaywallDialog.show(
            context,
            grade: video.grade,
            subject: video.subject,
            unitNumber: video.unitNumber,
            video: video,
            customTitle:
                'Grade ${video.grade} ${video.subject} - Unit ${video.unitNumber}',
            customSubtitle: isAm
                ? 'የዚህ ቪዲዮ የአገልግሎት ጊዜ አብቅቷል። የወረደው ፋይል አልጠፋም — ፓኬጅዎን ሲያድሱ ወዲያውኑ ይከፈታል።'
                : 'Your video access expired. Your saved file is safe — renew to play immediately without re-downloading.',
            isDarkMode: isDark,
            languageCode: isAm ? 'am' : 'en',
            onUnlocked: _loadAllDownloads,
          );
          return;
        }
      }

      if (!mounted) return;
      if (video.isHowToStart || video.isMotivation) {
        HowToStartScreen.open(
          context,
          video: video,
          isDarkMode: isDark,
          languageCode: isAm ? 'am' : 'en',
          initialCategory: video.videoType,
        );
      } else {
        VideoLessonScreen.openVideo(
          context,
          video: video,
          isDarkMode: isDark,
          languageCode: isAm ? 'am' : 'en',
        );
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isExpired
              ? const Color(0xFFF59E0B).withValues(alpha: 0.5)
              : borderColor,
          width: isExpired ? 1.3 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: openVideoWatchPage,
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 120,
                    height: 88,
                    color: isDark
                        ? const Color(0xFF1E293B)
                        : const Color(0xFFF1F5F9),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        (!kIsWeb &&
                                video.localThumbnailPath != null &&
                                video.localThumbnailPath!.isNotEmpty &&
                                File(video.localThumbnailPath!).existsSync())
                            ? Image.file(
                                File(video.localThumbnailPath!),
                                width: 120,
                                height: 88,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    _buildOfflineVideoCoverBanner(
                                        video, themeColor, isAm, isDark),
                              )
                            : (coverUrl.isNotEmpty &&
                                    coverUrl.startsWith('http'))
                                ? Image.network(
                                    coverUrl,
                                    headers: HuggingFaceService.headersForUrl(
                                        coverUrl),
                                    width: 120,
                                    height: 88,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        _buildOfflineVideoCoverBanner(
                                            video, themeColor, isAm, isDark),
                                    loadingBuilder: (context, child, progress) {
                                      if (progress == null) return child;
                                      return _buildOfflineVideoCoverBanner(
                                          video, themeColor, isAm, isDark);
                                    },
                                  )
                                : _buildOfflineVideoCoverBanner(
                                    video, themeColor, isAm, isDark),
                        Center(
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.88),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.25),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                            child: Icon(
                              isExpired
                                  ? Icons.lock_rounded
                                  : Icons.play_arrow_rounded,
                              size: 19,
                              color: isExpired
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFF2563EB),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              (video.durationText != null &&
                                      video.durationText!.isNotEmpty)
                                  ? video.durationText!
                                  : '15:00',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              video.grade > 0
                                  ? 'Grade ${video.grade}'
                                  : video.subject,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF2563EB),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Unit ${video.unitNumber} • Part ${video.partNumber}',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF059669),
                              ),
                            ),
                          ),
                          if (isExpired)
                            _buildExpiredBadge(isAm)
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white12
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.wifi_off_rounded,
                                    size: 11,
                                    color: isDark
                                        ? const Color(0xFF94A3B8)
                                        : const Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    isAm ? 'ኦፍላይን' : 'Offline',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? const Color(0xFF94A3B8)
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        video.title.isNotEmpty
                            ? video.title
                            : 'Unit ${video.unitNumber}: ${video.subject}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        (video.fileSize != null && video.fileSize! > 0)
                            ? _formatBytes(video.fileSize!)
                            : 'Offline Saved',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: subColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          InkWell(
                            onTap: () async {
                              await OfflineManager.removeOfflineVideo(video.id);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isAm
                                          ? 'ቪዲዮው ከመስመር ውጭ ተሰርዟል'
                                          : 'Removed from offline storage',
                                    ),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1E293B)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFFEF4444)
                                      .withValues(alpha: 0.35),
                                  width: 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 15,
                                    color: Color(0xFFEF4444),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isAm ? 'ሰርዝ' : 'Delete',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFEF4444),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: InkWell(
                              onTap: openVideoWatchPage,
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 6.5),
                                decoration: BoxDecoration(
                                  color: isExpired
                                      ? const Color(0xFFF59E0B)
                                      : const Color(0xFF2563EB),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                alignment: Alignment.center,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      isExpired
                                          ? Icons.lock_open_rounded
                                          : Icons.play_arrow_rounded,
                                      size: 15,
                                      color: isExpired
                                          ? Colors.black
                                          : Colors.white,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isExpired
                                          ? (isAm ? 'ክፈት / አድስ' : 'Unlock')
                                          : (isAm
                                              ? 'አጫውት (Offline)'
                                              : 'Play Offline'),
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: isExpired
                                            ? Colors.black
                                            : Colors.white,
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
        ),
      ),
    );
  }
  Widget _buildOfflineVideoCoverBanner(
      VideoModel video, Color themeColor, bool isAm, bool isDark) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.all(6.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.smart_display_rounded,
              size: 20,
              color: Color(0xFF2563EB),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            video.subject.isNotEmpty ? video.subject : 'Curriculum',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopTextTabsBar(
    bool isDark,
    bool isAm,
    Color cardBg,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    final activeIndex = _tabController.index;

    final tabs = [
      {
        'title': 'QUIZ',
        'count': _allQuestionPkgs.length + _allEntranceExams.length,
        'icon': Icons.offline_bolt_rounded,
      },
      {
        'title': 'PDF',
        'count': _allPdfs.length,
        'icon': Icons.picture_as_pdf_rounded,
      },
      {
        'title': 'VIDEO',
        'count': _allVideos.length,
        'icon': Icons.smart_display_rounded,
      },
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final tab = tabs[index];
          final bool isSelected = activeIndex == index;
          const Color tabColor = Color(0xFF2563EB);

          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                left: index == 0 ? 0 : 4,
                right: index == tabs.length - 1 ? 0 : 4,
              ),
              child: InkWell(
                onTap: () {
                  _tabController.animateTo(index);
                  setState(() {});
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? (isDark
                            ? const Color(0xFF1E3A8A).withValues(alpha: 0.35)
                            : const Color(0xFFEFF6FF))
                        : cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF93C5FD)
                          : borderColor,
                      width: 1.0,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            tab['icon'] as IconData,
                            size: 15,
                            color: isSelected ? tabColor : subColor,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              tab['title'] as String,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: isSelected
                                    ? FontWeight.w900
                                    : FontWeight.w700,
                                letterSpacing: 0.5,
                                color: isSelected ? tabColor : textColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFFDBEAFE)
                                  : (isDark
                                      ? Colors.white10
                                      : const Color(0xFFF1F5F9)),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${tab['count']}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: isSelected ? tabColor : subColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (isSelected) ...[
                        const SizedBox(height: 3),
                        Container(
                          height: 2.5,
                          width: 38,
                          decoration: BoxDecoration(
                            color: tabColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildQuestionModeChip(
    String modeKey,
    String label,
    IconData icon,
    Color activeColor,
    Color cardBg,
    Color textColor,
  ) {
    final isSelected = _selectedQuestionMode == modeKey;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedQuestionMode = modeKey;
          _applyFilters();
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? activeColor : const Color(0xFFCBD5E1),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : activeColor,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.notoSansEthiopic(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Colors.white : textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(
    String label,
    int? gradeVal,
    Color cardBg,
    Color textColor,
    Color subColor,
  ) {
    final isSelected = _selectedGradeFilter == gradeVal;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedGradeFilter = gradeVal;
          _applyFilters();
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2563EB) : cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color:
                isSelected ? const Color(0xFF2563EB) : const Color(0xFFCBD5E1),
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : textColor,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String description,
    required Color textColor,
    required Color subColor,
  }) {
    final isAm = AppStateProvider.of(context).languageCode == 'am';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 52,
                color: const Color(0xFF2563EB),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                color: subColor,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                if (widget.onBrowseCurriculum != null) {
                  widget.onBrowseCurriculum!();
                } else if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                }
              },
              icon: const Icon(Icons.menu_book_rounded, size: 16),
              label: Text(
                isAm ? 'የትምህርት ምዕራፎችን ይመልከቱ' : 'Browse Curriculum Units',
                style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700, fontSize: 13),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                overlayColor: Colors.white.withValues(alpha: 0.15),
                shadowColor: const Color(0xFF2563EB).withValues(alpha: 0.35),
                elevation: 2,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPdfCard(
    OfflinePdfModel item,
    Color cardBg,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    final isAm = AppStateProvider.of(context).languageCode == 'am';
    final bool isExpired = _isPdfExpired(item);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isExpired
              ? const Color(0xFFF59E0B).withValues(alpha: 0.55)
              : borderColor,
          width: isExpired ? 1.3 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: const Color(0xFF00BFFF).withValues(alpha: 0.08),
          highlightColor: Colors.transparent,
          onTap: () => _openPdf(item),
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: (isExpired
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFFEF4444))
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      isExpired
                          ? Icons.lock_clock_rounded
                          : Icons.picture_as_pdf_rounded,
                      color: isExpired
                          ? const Color(0xFFD97706)
                          : const Color(0xFFEF4444),
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Grade ${item.grade} • Unit ${item.unit}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF2563EB),
                              ),
                            ),
                          ),
                          if (isExpired) _buildExpiredBadge(isAm),
                          if (item.fileSize > 0)
                            Text(
                              _formatBytes(item.fileSize),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                color: subColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.subject,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          color: subColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: isExpired ? 'Unlock / Renew' : 'Read Offline',
                      icon: Icon(
                        isExpired
                            ? Icons.lock_open_rounded
                            : Icons.menu_book_rounded,
                        color: isExpired
                            ? const Color(0xFFD97706)
                            : const Color(0xFF2563EB),
                        size: 22,
                      ),
                      onPressed: () => _openPdf(item),
                    ),
                    IconButton(
                      tooltip: 'Delete',
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: Color(0xFFEF4444),
                        size: 20,
                      ),
                      onPressed: () => _confirmDeletePdf(item),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeTypeBadge(String label, String count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        '$label: $count',
        style: GoogleFonts.notoSansEthiopic(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildQuestionPackageCard(
    OfflineQuestionPackage pkg,
    Color cardBg,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAm = AppStateProvider.of(context).languageCode == 'am';
    final themeColor = _getSubjectColor(pkg.subject);
    final subjectIcon = _getSubjectIcon(pkg.subject);
    final bool isExpired = _isQuestionPkgExpired(pkg);

    final bool hasPracticeExplicit = (pkg.mcqCount +
            pkg.trueFalseCount +
            pkg.blankCount +
            pkg.matchingCount) >
        0;
    final bool hasPractice = hasPracticeExplicit || pkg.totalQuestions > 0;

    final int practiceTotal = hasPracticeExplicit
        ? (pkg.mcqCount +
            pkg.trueFalseCount +
            pkg.blankCount +
            pkg.matchingCount)
        : pkg.totalQuestions;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isExpired
              ? const Color(0xFFF59E0B).withValues(alpha: 0.55)
              : borderColor,
          width: isExpired ? 1.3 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: themeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      isExpired ? Icons.lock_clock_rounded : subjectIcon,
                      color: isExpired ? const Color(0xFFD97706) : themeColor,
                      size: 22,
                    ),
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
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: themeColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Grade ${pkg.grade} • Unit ${pkg.unit}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: themeColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              pkg.subject,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: subColor,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            pkg.formattedSize,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: subColor,
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: isAm ? 'ጥቅሉን ሰርዝ' : 'Delete Package',
                            icon: const Icon(Icons.delete_outline_rounded,
                                color: Color(0xFFEF4444), size: 19),
                            onPressed: () => _confirmDeleteQuestionPackage(pkg),
                          ),
                        ],
                      ),
                      if (isExpired) ...[
                        const SizedBox(height: 5),
                        _buildExpiredBadge(isAm),
                      ],
                      const SizedBox(height: 5),
                      Text(
                        pkg.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (hasPractice) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669)
                      .withValues(alpha: isDark ? 0.15 : 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF059669)
                        .withValues(alpha: isDark ? 0.35 : 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF059669).withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.track_changes_rounded,
                              size: 14, color: Color(0xFF059669)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isAm
                                ? 'የልምምድ ጥያቄዎች (Practice Mode)'
                                : 'Practice Mode Questions',
                            style: GoogleFonts.notoSansEthiopic(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF059669),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF059669),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$practiceTotal ${isAm ? "ጥያቄዎች" : "Qns"}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (pkg.mcqCount > 0)
                          InkWell(
                            onTap: () => _startOfflineQuiz(pkg,
                                mode: QuizMode.practice,
                                initialType: 'multiple_choice'),
                            borderRadius: BorderRadius.circular(8),
                            child: _buildModeTypeBadge('ምርጫ (MCQ)',
                                '${pkg.mcqCount}', const Color(0xFF059669)),
                          ),
                        if (pkg.trueFalseCount > 0)
                          InkWell(
                            onTap: () => _startOfflineQuiz(pkg,
                                mode: QuizMode.practice,
                                initialType: 'true_false'),
                            borderRadius: BorderRadius.circular(8),
                            child: _buildModeTypeBadge(
                                'እውነት/ሐሰት',
                                '${pkg.trueFalseCount}',
                                const Color(0xFF059669)),
                          ),
                        if (pkg.blankCount > 0)
                          InkWell(
                            onTap: () => _startOfflineQuiz(pkg,
                                mode: QuizMode.practice,
                                initialType: 'blank_space'),
                            borderRadius: BorderRadius.circular(8),
                            child: _buildModeTypeBadge('ባዶ ቦታ',
                                '${pkg.blankCount}', const Color(0xFF059669)),
                          ),
                        if (pkg.matchingCount > 0)
                          InkWell(
                            onTap: () => _startOfflineQuiz(pkg,
                                mode: QuizMode.practice,
                                initialType: 'matching'),
                            borderRadius: BorderRadius.circular(8),
                            child: _buildModeTypeBadge(
                                'አዛምድ',
                                '${pkg.matchingCount}',
                                const Color(0xFF059669)),
                          ),
                        if (pkg.mcqCount == 0 &&
                            pkg.trueFalseCount == 0 &&
                            pkg.blankCount == 0 &&
                            pkg.matchingCount == 0)
                          _buildModeTypeBadge('ጥያቄዎች', '$practiceTotal',
                              const Color(0xFF059669)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _startOfflineQuiz(pkg,
                            mode: QuizMode.practice, initialType: 'all'),
                        icon: Icon(
                          isExpired
                              ? Icons.lock_open_rounded
                              : Icons.play_circle_fill_rounded,
                          size: 16,
                        ),
                        label: Text(
                          isExpired
                              ? (isAm ? 'ክፈት / አድስ (Unlock)' : 'Unlock / Renew')
                              : (isAm
                                  ? 'ልምምድ ጀምር (Start Practice)'
                                  : 'Start Practice Mode'),
                          style: GoogleFonts.notoSansEthiopic(
                              fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isExpired
                              ? const Color(0xFFF59E0B)
                              : const Color(0xFF059669),
                          foregroundColor:
                              isExpired ? Colors.black : Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (pkg.examCount > 0) ...[
              if (hasPractice) const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB)
                      .withValues(alpha: isDark ? 0.16 : 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF2563EB)
                        .withValues(alpha: isDark ? 0.35 : 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF2563EB).withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.school_rounded,
                              size: 14, color: Color(0xFF2563EB)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isAm
                                ? 'የፈተና ጥያቄዎች (Exam Mode)'
                                : 'Exam Mode Questions',
                            style: GoogleFonts.notoSansEthiopic(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF2563EB),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${pkg.examCount} ${isAm ? "ጥያቄዎች" : "Qns"}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _startOfflineQuiz(pkg,
                            mode: QuizMode.exam, initialType: 'all'),
                        icon: Icon(
                          isExpired
                              ? Icons.lock_open_rounded
                              : Icons.timer_rounded,
                          size: 16,
                        ),
                        label: Text(
                          isExpired
                              ? (isAm ? 'ክፈት / አድስ (Unlock)' : 'Unlock / Renew')
                              : (isAm
                                  ? 'ፈተና ጀምር (Start Exam)'
                                  : 'Start Exam Mode'),
                          style: GoogleFonts.notoSansEthiopic(
                              fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isExpired
                              ? const Color(0xFFF59E0B)
                              : const Color(0xFF2563EB),
                          foregroundColor:
                              isExpired ? Colors.black : Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEntranceExamOfflineCard(
    OfflineExamSubjectStatus item,
    Color cardBg,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAm = AppStateProvider.of(context).languageCode == 'am';
    final isSocial = item.stream.toLowerCase() == 'social';
    final streamColor =
        isSocial ? const Color(0xFFD97706) : const Color(0xFF0284C7);
    final subjectColor = _getSubjectColor(item.subject);
    final bool hasFullPass =
        SubscriptionService.hasExamMode12AccessSync(stream: item.stream);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: streamColor.withValues(alpha: isDark ? 0.45 : 0.30),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: streamColor.withValues(alpha: isDark ? 0.16 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: subjectColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_getSubjectIcon(item.subject),
                      color: subjectColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: streamColor.withValues(
                                  alpha: isDark ? 0.25 : 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'GRADE 12 • ${item.stream.toUpperCase()}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: streamColor,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${item.questionCount} Qs',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF10B981),
                              ),
                            ),
                          ),
                          if (!hasFullPass)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B)
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isAm ? 'Q1–10 ነጻ' : 'Q1–10 Free',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFD97706),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${item.subject} Entrance Exam',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isAm ? 'ሰርዝ' : 'Delete Offline Exam',
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Color(0xFFEF4444), size: 20),
                  onPressed: () => _deleteOfflineEntranceExam(item),
                ),
              ],
            ),
            if (item.bestLocalScore != null) ...[
              const SizedBox(height: 8),
              Text(
                'Best Score: ${item.bestLocalScore}%${item.hasPendingSync ? " · Pending Sync" : ""}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: subColor,
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _startOfflineEntranceExam(item),
                icon: const Icon(Icons.offline_pin_rounded, size: 17),
                label: Text(
                  isAm
                      ? 'ኦፍላይን ፈተና ጀምር (Start Offline Exam)'
                      : 'Start Offline Entrance Exam',
                  style: GoogleFonts.notoSansEthiopic(
                      fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: streamColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}