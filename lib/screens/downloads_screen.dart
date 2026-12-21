import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../main.dart';
import '../models/entrance_exam_models.dart';
import '../models/video_model.dart';
import '../services/credential_auth_service.dart';
import '../services/entrance_exam_db.dart';
import '../services/hugging_face_service.dart';
import '../services/offline_manager.dart';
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

  List<OfflineQuestionPackage> _allQuestionPkgs = [];

  List<OfflineExamSubjectStatus> _allEntranceExams = [];

  List<VideoModel> _allVideos = [];

  bool _isLoading = true;
  bool _deepLinkDone = false;
  final ValueNotifier<int> _rev = ValueNotifier<int>(0);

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
      if (mounted) setState(() {});
    });
    _loadAllDownloads();
    OfflineManager.addListener(_onOfflineChanged);
    SubscriptionService.addListener(_onSubscriptionChanged);
  }

  @override
  void dispose() {
    ScreenSecurityService.disable();
    _tabController.dispose();
    _rev.dispose();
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
        _isLoading = false;
      });
      _rev.value++;
      _maybeDeepLink();
    }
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
          'Do you want to delete "${item.title}" (${_formatBytes(item.fileSize)}) from your local storage?',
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
          'Do you want to delete "${pkg.title}" (${pkg.totalQuestions} questions) from your offline database?',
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
          'This will permanently remove all ${_allPdfs.length} PDF Notes, ${_allQuestionPkgs.length} Question Packages, ${_allEntranceExams.length} Entrance Exams, and ${_allVideos.length} Videos.',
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
            _buildBottomTabsBar(
                isDark, isAm, cardBg, textColor, subColor, borderColor),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── Offline hub: helpers ─────────────────────────

  Color _tabAccent(int tab) {
    switch (tab) {
      case 0:
        return const Color(0xFF2563EB);
      case 1:
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF7C3AED);
    }
  }

  Color _gradeAccent(int g) {
    switch (g) {
      case 9:
        return const Color(0xFF2563EB);
      case 10:
        return const Color(0xFF059669);
      case 11:
        return const Color(0xFFEA580C);
      case 12:
        return const Color(0xFF7C3AED);
      default:
        return const Color(0xFF0D9488);
    }
  }

  String _tabLabel(int tab, bool isAm) {
    switch (tab) {
      case 0:
        return isAm ? 'ጥያቄዎች' : 'Quizzes';
      case 1:
        return isAm ? 'PDF ማስታወሻ' : 'PDF Notes';
      default:
        return isAm ? 'ቪዲዮዎች' : 'Videos';
    }
  }

  int _videoGradeOf(VideoModel v) =>
      (v.isHowToStart || v.isMotivation || v.grade == 0) ? 0 : v.grade;

  Map<int, int> _gradeCountsFor(int tab) {
    final Map<int, int> out = {};
    if (tab == 0) {
      for (final q in _allQuestionPkgs) {
        out[q.grade] = (out[q.grade] ?? 0) + 1;
      }
      if (_allEntranceExams.isNotEmpty) {
        out[12] = (out[12] ?? 0) + _allEntranceExams.length;
      }
    } else if (tab == 1) {
      for (final p in _allPdfs) {
        out[p.grade] = (out[p.grade] ?? 0) + 1;
      }
    } else {
      for (final v in _allVideos) {
        final g = _videoGradeOf(v);
        out[g] = (out[g] ?? 0) + 1;
      }
    }
    return out;
  }

  Map<String, int> _subjectCountsFor(int tab, int grade) {
    final Map<String, int> out = {};
    if (tab == 0) {
      for (final q in _allQuestionPkgs.where((e) => e.grade == grade)) {
        out[q.subject] = (out[q.subject] ?? 0) + 1;
      }
      if (grade == 12) {
        for (final ex in _allEntranceExams) {
          final key = '${ex.subject} (Entrance)';
          out[key] = (out[key] ?? 0) + 1;
        }
      }
    } else if (tab == 1) {
      for (final p in _allPdfs.where((e) => e.grade == grade)) {
        out[p.subject] = (out[p.subject] ?? 0) + 1;
      }
    } else {
      for (final v in _allVideos.where((e) => _videoGradeOf(e) == grade)) {
        out[v.subject] = (out[v.subject] ?? 0) + 1;
      }
    }
    return out;
  }

  /// After the first load, jump straight to the grade/subject the user came from.
  void _maybeDeepLink() {
    if (_deepLinkDone || widget.initialGrade == null) return;
    _deepLinkDone = true;
    final int tab = _tabController.index;
    final int grade = widget.initialGrade!;
    final counts = _subjectCountsFor(tab, grade);
    if (counts.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nav = Navigator.of(context);
      nav.push(MaterialPageRoute(
        builder: (_) => _OfflineSubjectsPage(hub: this, tab: tab, grade: grade),
      ));
      final subj = widget.initialSubject;
      if (subj != null && counts.containsKey(subj)) {
        nav.push(MaterialPageRoute(
          builder: (_) => _OfflineUnitsPage(
              hub: this, tab: tab, grade: grade, subject: subj),
        ));
      }
    });
  }

  // ─────────────────────────── Level 1: grades ───────────────────────────

  Widget _buildDrillDownTabContent(
    bool isDark,
    bool isAm,
    Color cardBg,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    final tab = _tabController.index;
    final accent = _tabAccent(tab);
    final counts = _gradeCountsFor(tab);
    final grades = counts.keys.toList()..sort();
    final totalItems = _allPdfs.length +
        _allQuestionPkgs.length +
        _allEntranceExams.length +
        _allVideos.length;

    final banner = _buildHubBanner(isAm, accent, totalItems);

    if (grades.isEmpty) {
      return Column(
        children: [
          banner,
          Expanded(
            child: _buildEmptyState(
              icon: tab == 0
                  ? Icons.quiz_outlined
                  : (tab == 1
                      ? Icons.picture_as_pdf_outlined
                      : Icons.smart_display_outlined),
              title: tab == 0
                  ? (isAm ? 'የወረደ ጥያቄ የለም' : 'No Downloaded Question Sets')
                  : (tab == 1
                      ? (isAm ? 'የወረደ ማስታወሻ የለም' : 'No Downloaded PDF Notes')
                      : (isAm ? 'የወረደ ቪዲዮ የለም' : 'No Downloaded Videos')),
              description: isAm
                  ? 'ያለ ኢንተርኔት ለማጥናት ከላይብረሪ ወይም ከቪዲዮ ገጽ ላይ ያውርዱ።'
                  : 'Download notes, quizzes, or videos to study 100% offline.',
              textColor: textColor,
              subColor: subColor,
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        banner,
        Expanded(
          child: ListView.separated(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
            itemCount: grades.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, idx) {
              final g = grades[idx];
              final label = g == 0
                  ? (isAm ? 'መመሪያዎች እና Motivation' : 'Tutorials & Motivation')
                  : (isAm ? '$gኛ ክፍል' : 'Grade $g');
              return _OfflineBigCard(
                color: _gradeAccent(g),
                leadingText: g == 0 ? null : '$g',
                leadingIcon: g == 0 ? Icons.play_lesson_rounded : null,
                title: label,
                subtitle: isAm
                    ? '${counts[g]} የወረዱ ፋይሎች'
                    : '${counts[g]} saved item(s)',
                isDark: isDark,
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) =>
                        _OfflineSubjectsPage(hub: this, tab: tab, grade: g),
                  ));
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildHubBanner(bool isAm, Color accent, int total) {
    final dark = Color.alphaBlend(Colors.black.withValues(alpha: 0.30), accent);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accent, dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(Icons.offline_bolt_rounded,
                color: Colors.white, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAm ? 'ያለ ኢንተርኔት ያጥኑ' : 'Study without internet',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isAm ? '$total የተቀመጡ ፋይሎች' : '$total items saved on this phone',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isAm ? 'አድስ' : 'Refresh',
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: _loadAllDownloads,
          ),
          if (total > 0)
            IconButton(
              tooltip: isAm ? 'ሁሉንም አጥፋ' : 'Clear all',
              icon: const Icon(Icons.delete_sweep_rounded, color: Colors.white),
              onPressed: _confirmClearAllDownloads,
            ),
        ],
      ),
    );
  }

  // ───────────────────── Bottom switch: Quiz | PDF | Video ─────────────────────

  Widget _buildBottomTabsBar(
    bool isDark,
    bool isAm,
    Color cardBg,
    Color textColor,
    Color subColor,
    Color borderColor,
  ) {
    final active = _tabController.index;
    final tabs = <Map<String, dynamic>>[
      {
        'title': isAm ? 'ጥያቄ' : 'Quiz',
        'count': _allQuestionPkgs.length + _allEntranceExams.length,
        'icon': Icons.bolt_rounded,
      },
      {
        'title': 'PDF',
        'count': _allPdfs.length,
        'icon': Icons.picture_as_pdf_rounded,
      },
      {
        'title': isAm ? 'ቪዲዮ' : 'Video',
        'count': _allVideos.length,
        'icon': Icons.smart_display_rounded,
      },
    ];
    final accent = _tabAccent(active);
    final dark = Color.alphaBlend(Colors.black.withValues(alpha: 0.28), accent);
    final idle = isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Container(
        height: 50,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFEEF2F8),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor),
        ),
        child: Stack(
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment(-1.0 + active, 0),
              child: FractionallySizedBox(
                widthFactor: 1 / 3,
                heightFactor: 1,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [accent, dark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Row(
              children: List.generate(tabs.length, (i) {
                final t = tabs[i];
                final sel = active == i;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _tabController.index = i,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(t['icon'] as IconData,
                            size: 17, color: sel ? Colors.white : idle),
                        const SizedBox(height: 1),
                        Text(
                          '${t['title']} (${t['count']})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: sel ? Colors.white : idle,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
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
                                        video, themeColor),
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
                                            video, themeColor),
                                  )
                                : _buildOfflineVideoCoverBanner(
                                    video, themeColor),
                        Center(
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.88),
                              shape: BoxShape.circle,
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
                              'Unit ${video.unitNumber} • Part ${video.partNumber}',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF2563EB),
                              ),
                            ),
                          ),
                          if (isExpired) _buildExpiredBadge(isAm),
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
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFFEF4444)
                                      .withValues(alpha: 0.4),
                                ),
                              ),
                              child: const Icon(Icons.delete_outline_rounded,
                                  size: 16, color: Color(0xFFEF4444)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: InkWell(
                              onTap: openVideoWatchPage,
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 7),
                                decoration: BoxDecoration(
                                  color: isExpired
                                      ? const Color(0xFFF59E0B)
                                      : const Color(0xFF2563EB),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  isExpired
                                      ? (isAm ? 'ክፈት / አድስ' : 'Unlock')
                                      : (isAm
                                          ? 'አጫውት (Offline)'
                                          : 'Play Offline'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color:
                                        isExpired ? Colors.black : Colors.white,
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
          ),
        ),
      ),
    );
  }

  Widget _buildOfflineVideoCoverBanner(VideoModel video, Color themeColor) {
    return Container(
      color: themeColor.withValues(alpha: 0.14),
      alignment: Alignment.center,
      child: Icon(Icons.smart_display_rounded, size: 28, color: themeColor),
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
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 48, color: const Color(0xFF2563EB)),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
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
            const SizedBox(height: 18),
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
                elevation: 0,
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
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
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
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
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
                              'Unit ${item.unit}',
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
                      const SizedBox(height: 4),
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
                    ],
                  ),
                ),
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
          ),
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
    final bool isExpired = _isQuestionPkgExpired(pkg);

    final int practiceTotal = (pkg.mcqCount +
                pkg.trueFalseCount +
                pkg.blankCount +
                pkg.matchingCount) >
            0
        ? (pkg.mcqCount +
            pkg.trueFalseCount +
            pkg.blankCount +
            pkg.matchingCount)
        : pkg.totalQuestions;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isExpired
              ? const Color(0xFFF59E0B).withValues(alpha: 0.55)
              : themeColor.withValues(alpha: isDark ? 0.35 : 0.20),
        ),
        boxShadow: [
          BoxShadow(
            color: themeColor.withValues(alpha: isDark ? 0.14 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 6,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [themeColor, themeColor.withValues(alpha: 0.35)],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [themeColor, themeColor.withValues(alpha: 0.75)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Unit ${pkg.unit}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (isExpired) _buildExpiredBadge(isAm),
                const Spacer(),
                Icon(Icons.sd_storage_rounded, size: 13, color: subColor),
                const SizedBox(width: 4),
                Text(
                  pkg.formattedSize,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: subColor),
                ),
                const SizedBox(width: 6),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _confirmDeleteQuestionPackage(pkg),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.delete_outline_rounded,
                        color: Color(0xFFEF4444), size: 17),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              pkg.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: textColor,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (practiceTotal > 0)
                  Expanded(
                    child: _offlineActionButton(
                      icon: isExpired
                          ? Icons.lock_open_rounded
                          : Icons.play_arrow_rounded,
                      label: isExpired
                          ? (isAm ? 'ክፈት' : 'Unlock')
                          : (isAm ? 'ልምምድ' : 'Practice'),
                      count: isExpired ? null : practiceTotal,
                      colors: isExpired
                          ? const [Color(0xFFF59E0B), Color(0xFFD97706)]
                          : const [Color(0xFF10B981), Color(0xFF047857)],
                      onTap: () => _startOfflineQuiz(pkg,
                          mode: QuizMode.practice, initialType: 'all'),
                    ),
                  ),
                if (practiceTotal > 0 && pkg.examCount > 0)
                  const SizedBox(width: 10),
                if (pkg.examCount > 0)
                  Expanded(
                    child: _offlineActionButton(
                      icon: isExpired
                          ? Icons.lock_open_rounded
                          : Icons.timer_rounded,
                      label: isExpired
                          ? (isAm ? 'ክፈት' : 'Unlock')
                          : (isAm ? 'ፈተና' : 'Exam'),
                      count: isExpired ? null : pkg.examCount,
                      colors: isExpired
                          ? const [Color(0xFFF59E0B), Color(0xFFD97706)]
                          : const [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                      onTap: () => _startOfflineQuiz(pkg,
                          mode: QuizMode.exam, initialType: 'all'),
                    ),
                  ),
              ],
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

  /// Premium gradient pill button used on the offline question cards
  /// (Practice / Exam). Icon chip on the left, label in the middle and a
  /// small count badge on the right.
  Widget _offlineActionButton({
    required IconData icon,
    required String label,
    required List<Color> colors,
    required VoidCallback onTap,
    int? count,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          height: 50,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: colors.last.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 19, color: Colors.white),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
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
    final isAm = AppStateProvider.of(context).languageCode == 'am';
    final isSocial = item.stream.toLowerCase() == 'social';
    final streamColor =
        isSocial ? const Color(0xFFD97706) : const Color(0xFF0284C7);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: streamColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'GRADE 12 • ${item.stream.toUpperCase()} (${item.questionCount} Qs)',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: streamColor,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Color(0xFFEF4444), size: 20),
                  onPressed: () => _deleteOfflineEntranceExam(item),
                ),
              ],
            ),
            Text(
              '${item.subject} Entrance Exam',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _startOfflineEntranceExam(item),
                icon: const Icon(Icons.offline_pin_rounded, size: 17),
                label: Text(
                  isAm ? 'ኦፍላይን ፈተና ጀምር' : 'Start Offline Entrance Exam',
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: streamColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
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

// ═══════════════════════════════════════════════════════════════════════════
//  Offline drill-down pages: Grade → Subject → Units (each its own page)
// ═══════════════════════════════════════════════════════════════════════════

/// Keeps screenshots / screen recording blocked while any offline page is open.
class _SecurePage extends StatefulWidget {
  final Widget child;
  const _SecurePage({required this.child});

  @override
  State<_SecurePage> createState() => _SecurePageState();
}

class _SecurePageState extends State<_SecurePage> {
  @override
  void initState() {
    super.initState();
    ScreenSecurityService.enable();
  }

  @override
  void dispose() {
    ScreenSecurityService.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Large tappable card used for grade and subject rows.
class _OfflineBigCard extends StatelessWidget {
  final Color color;
  final String? leadingText;
  final IconData? leadingIcon;
  final String title;
  final String subtitle;
  final bool isDark;
  final VoidCallback onTap;

  const _OfflineBigCard({
    required this.color,
    this.leadingText,
    this.leadingIcon,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final dark = Color.alphaBlend(Colors.black.withValues(alpha: 0.25), color);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: isDark ? 0.35 : 0.18)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isDark ? 0.10 : 0.14),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [color, dark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Center(
                    child: leadingText != null
                        ? Text(
                            leadingText!,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          )
                        : Icon(leadingIcon ?? Icons.folder_rounded,
                            color: Colors.white, size: 28),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: subColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.chevron_right_rounded, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Gradient page header with a back button.
class _OfflineHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;

  const _OfflineHeader({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Color.alphaBlend(Colors.black.withValues(alpha: 0.30), color);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
          10, MediaQuery.of(context).padding.top + 8, 16, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.18),
            ),
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: Colors.white, size: 25),
          ),
        ],
      ),
    );
  }
}

/// Level 2: subjects of one grade (own page).
class _OfflineSubjectsPage extends StatelessWidget {
  final _DownloadsHubScreenState hub;
  final int tab;
  final int grade;

  const _OfflineSubjectsPage({
    required this.hub,
    required this.tab,
    required this.grade,
  });

  @override
  Widget build(BuildContext context) {
    final app = AppStateProvider.of(context);
    final isDark = app.isDarkMode;
    final isAm = app.languageCode == 'am';
    final bg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final color = hub._gradeAccent(grade);

    return _SecurePage(
      child: Scaffold(
        backgroundColor: bg,
        body: ValueListenableBuilder<int>(
          valueListenable: hub._rev,
          builder: (context, _, __) {
            final counts = hub._subjectCountsFor(tab, grade);
            final subjects = counts.keys.toList()..sort();
            final gradeTitle = grade == 0
                ? (isAm ? 'መመሪያዎች' : 'Tutorials')
                : (isAm ? '$gradeኛ ክፍል' : 'Grade $grade');

            return Column(
              children: [
                _OfflineHeader(
                  title: gradeTitle,
                  subtitle:
                      '${hub._tabLabel(tab, isAm)} - ${isAm ? "${subjects.length} ትምህርቶች" : "${subjects.length} subject(s)"}',
                  color: color,
                  icon: tab == 0
                      ? Icons.bolt_rounded
                      : (tab == 1
                          ? Icons.picture_as_pdf_rounded
                          : Icons.smart_display_rounded),
                ),
                Expanded(
                  child: subjects.isEmpty
                      ? Center(
                          child: Text(
                            isAm ? 'ምንም ፋይል የለም' : 'Nothing saved here',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? const Color(0xFF94A3B8)
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        )
                      : ListView.separated(
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                              16, 18, 16, MediaQuery.of(context).padding.bottom + 18),
                          itemCount: subjects.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, i) {
                            final subj = subjects[i];
                            final sc = hub._getSubjectColor(subj);
                            return _OfflineBigCard(
                              color: sc,
                              leadingIcon: hub._getSubjectIcon(subj),
                              title: subj,
                              subtitle: isAm
                                  ? '${counts[subj]} ምዕራፎች (Units)'
                                  : '${counts[subj]} saved unit(s)',
                              isDark: isDark,
                              onTap: () {
                                Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => _OfflineUnitsPage(
                                    hub: hub,
                                    tab: tab,
                                    grade: grade,
                                    subject: subj,
                                  ),
                                ));
                              },
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Level 3: the saved units (PDF / quiz / video) of one subject (own page).
class _OfflineUnitsPage extends StatelessWidget {
  final _DownloadsHubScreenState hub;
  final int tab;
  final int grade;
  final String subject;

  const _OfflineUnitsPage({
    required this.hub,
    required this.tab,
    required this.grade,
    required this.subject,
  });

  @override
  Widget build(BuildContext context) {
    final app = AppStateProvider.of(context);
    final isDark = app.isDarkMode;
    final isAm = app.languageCode == 'am';
    final bg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final cleanSubject = subject.replaceAll(' (Entrance)', '');
    final isEntrance = subject.endsWith(' (Entrance)');
    final color = hub._getSubjectColor(cleanSubject);

    return _SecurePage(
      child: Scaffold(
        backgroundColor: bg,
        body: ValueListenableBuilder<int>(
          valueListenable: hub._rev,
          builder: (context, _, __) {
            final List<Widget> cards = [];

            if (tab == 0) {
              if (isEntrance && grade == 12) {
                for (final e in hub._allEntranceExams
                    .where((e) => e.subject == cleanSubject)) {
                  cards.add(hub._buildEntranceExamOfflineCard(
                      e, cardBg, textColor, subColor, borderColor));
                }
              } else {
                final pkgs = hub._allQuestionPkgs
                    .where((q) => q.grade == grade && q.subject == cleanSubject)
                    .toList()
                  ..sort((a, b) => a.unit.compareTo(b.unit));
                for (final q in pkgs) {
                  cards.add(hub._buildQuestionPackageCard(
                      q, cardBg, textColor, subColor, borderColor));
                }
              }
            } else if (tab == 1) {
              final pdfs = hub._allPdfs
                  .where((p) => p.grade == grade && p.subject == cleanSubject)
                  .toList()
                ..sort((a, b) => a.unit.compareTo(b.unit));
              for (final p in pdfs) {
                cards.add(hub._buildPdfCard(
                    p, cardBg, textColor, subColor, borderColor));
              }
            } else {
              final vids = hub._allVideos
                  .where((v) =>
                      hub._videoGradeOf(v) == grade && v.subject == cleanSubject)
                  .toList()
                ..sort((a, b) => a.unitNumber.compareTo(b.unitNumber));
              for (final v in vids) {
                cards.add(hub._buildOfflineVideoCard(
                    v, isDark, isAm, cardBg, textColor, subColor, borderColor));
              }
            }

            final gradeTitle = grade == 0
                ? (isAm ? 'መመሪያዎች' : 'Tutorials')
                : (isAm ? '$gradeኛ ክፍል' : 'Grade $grade');

            return Column(
              children: [
                _OfflineHeader(
                  title: cleanSubject,
                  subtitle:
                      '$gradeTitle - ${hub._tabLabel(tab, isAm)} - ${cards.length}',
                  color: color,
                  icon: hub._getSubjectIcon(cleanSubject),
                ),
                Expanded(
                  child: cards.isEmpty
                      ? Center(
                          child: Text(
                            isAm ? 'ምንም ፋይል የለም' : 'Nothing saved here',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                              color: subColor,
                            ),
                          ),
                        )
                      : ListView.separated(
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                              16, 18, 16, MediaQuery.of(context).padding.bottom + 18),
                          itemCount: cards.length,
                          separatorBuilder: (_, __) =>
                              SizedBox(height: tab == 2 ? 14 : 12),
                          itemBuilder: (_, i) => cards[i],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
