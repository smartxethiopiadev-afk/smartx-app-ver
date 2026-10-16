import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../data/curriculum_units.dart';
import '../models/video_model.dart';
import '../services/download_service.dart';
import '../services/offline_manager.dart';
import '../services/subscription_service.dart';
import '../services/video_service.dart';
import '../services/video_cache_service.dart';
import '../widgets/branded_image_placeholder.dart';
import '../widgets/locked_unit_paywall_dialog.dart';
import '../widgets/quiz_selection_dialogs.dart';
import '../services/quiz_service.dart';
import 'pdf_viewer_screen.dart';
import 'quiz_screen.dart';
import 'video_lesson_screen.dart';

/// Modern Subject Video Browser matching the Video Tab aesthetic
/// Supports expandable units with multiple YouTube, Google Drive, and Cloud Storage videos per unit
class VideoUnitSelectionScreen extends StatefulWidget {
  final int grade;
  final String subject;
  final Color subjectColor;
  final bool isDarkMode;
  final String languageCode;

  const VideoUnitSelectionScreen({
    super.key,
    required this.grade,
    required this.subject,
    required this.subjectColor,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  State<VideoUnitSelectionScreen> createState() =>
      _VideoUnitSelectionScreenState();
}

class _VideoUnitSelectionScreenState extends State<VideoUnitSelectionScreen> {
  bool _isLoading = true;
  bool _isGradeUnlocked = false;
  List<VideoModel> _allVideos = [];
  final Map<int, List<VideoModel>> _videosByUnit = {};
  final Set<int> _expandedUnits = {1}; // Unit 1 expanded by default

  // Download state tracking
  final Map<String, double> _downloadProgress = {};
  final Set<String> _downloadingIds = {};
  final Set<String> _downloadedIds = {};

  @override
  void initState() {
    super.initState();
    SubscriptionService.addListener(_onSubscriptionChanged);
    DownloadService.tasksNotifier.addListener(_onDownloadTaskUpdate);
    _checkSubscription();
    _loadVideosWithCache();
  }

  @override
  void dispose() {
    SubscriptionService.removeListener(_onSubscriptionChanged);
    DownloadService.tasksNotifier.removeListener(_onDownloadTaskUpdate);
    super.dispose();
  }

  void _onSubscriptionChanged() {
    if (mounted) _checkSubscription();
  }

  void _onDownloadTaskUpdate() {
    if (!mounted) return;
    final tasks = DownloadService.activeTasks;
    setState(() {
      _downloadingIds.clear();
      for (final task in tasks.values) {
        if (task.type == DownloadType.videoLesson) {
          final vidId = task.taskId.replaceFirst('vid_', '');
          _downloadingIds.add(vidId);
          _downloadProgress[vidId] = task.progress;
        }
      }
    });
  }

  Future<void> _checkSubscription() async {
    final unlocked = await SubscriptionService.isGradeUnlocked(
      widget.grade,
      subject: widget.subject,
    );
    if (mounted) {
      setState(() => _isGradeUnlocked = unlocked);
    }
  }

  Future<void> _loadVideosWithCache() async {
    // 1. Instant load from local cache
    final cached = await VideoCacheService().getCachedSubjectVideos(
      widget.grade,
      widget.subject,
    );
    if (cached.isNotEmpty && mounted) {
      _organizeVideos(cached);
      setState(() => _isLoading = false);
    }

    // 2. Fetch latest videos from database / network
    try {
      final fetched = await VideoService.fetchVideos(
        grade: widget.grade,
        subject: widget.subject,
      );

      if (mounted) {
        _organizeVideos(fetched);
        // Cache the newly fetched list
        VideoCacheService().cacheSubjectVideos(
          widget.grade,
          widget.subject,
          fetched,
        );
        // Update downloaded IDs
        final offlineVideos = await OfflineManager.getOfflineVideos();
        final downloaded = offlineVideos.map((v) => v.id).toSet();
        setState(() {
          _downloadedIds.addAll(downloaded);
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('VideoUnitSelectionScreen: Failed to fetch videos: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _organizeVideos(List<VideoModel> videos) {
    _allVideos = List.from(videos);
    _videosByUnit.clear();
    for (final v in videos) {
      _videosByUnit.putIfAbsent(v.unitNumber, () => []).add(v);
    }
    // Sort videos by part number in each unit
    _videosByUnit.forEach((u, list) {
      list.sort((a, b) => a.partNumber.compareTo(b.partNumber));
    });
  }

  List<Map<String, dynamic>> _getCurriculumUnits() {
    final list = CurriculumUnits.getUnits(
      subjectId: widget.subject,
      grade: widget.grade,
    );
    if (list.isNotEmpty) return list;

    return List.generate(6, (index) {
      final uNum = index + 1;
      return {
        'id': '${widget.subject.toLowerCase()}_u$uNum',
        'grade': widget.grade,
        'enUnit': 'Unit $uNum: ${widget.subject} Fundamentals Part $uNum',
        'amUnit': 'ክፍል $uNum: የ${widget.subject} መሰረታዊ ትምህርቶች $uNum',
        'enDesc':
            'Core syllabus concepts, lecture breakdown, formulas and exercises.',
        'amDesc': 'የትምህርቱ ዋና ዋና ነጥቦች፣ ማብራሪያዎች እና የፈተና ጥያቄዎች።',
      };
    });
  }

  void _onPlayVideo(VideoModel video, int unitNumber) {
    final bool isUnitFree = unitNumber <= 1;
    final bool isUnlocked = isUnitFree ||
        _isGradeUnlocked ||
        SubscriptionService.isVideoUnitAccessibleSync(
          widget.grade,
          unitNumber,
          subject: widget.subject,
        );

    if (!isUnlocked) {
      LockedUnitPaywallDialog.show(
        context,
        grade: widget.grade,
        subject: widget.subject,
        unitNumber: unitNumber,
        video: video,
        customTitle: 'Grade ${widget.grade} ${widget.subject} - Unit $unitNumber',
        customSubtitle: widget.languageCode == 'am'
            ? 'ይህ የቪዲዮ ትምህርት የተቆለፈ ነው። ለመክፈት ከታች ካሉት አማራጮች አንዱን ይምረጡ፡'
            : 'This video lesson is locked. Select one of the options below to unlock and continue:',
        languageCode: widget.languageCode,
        isDarkMode: widget.isDarkMode,
        onUnlocked: _checkSubscription,
      );
    } else {
      final playlist = _videosByUnit[unitNumber] ?? [video];
      VideoLessonScreen.openVideo(
        context,
        video: video,
        playlist: playlist,
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
      );
    }
  }

  Future<void> _startDownload(VideoModel video, int unitNumber) async {
    final bool isUnitFree = unitNumber <= 1;
    final bool isUnlocked = isUnitFree ||
        _isGradeUnlocked ||
        SubscriptionService.isVideoUnitAccessibleSync(
          widget.grade,
          unitNumber,
          subject: widget.subject,
        );

    if (!isUnlocked) {
      _onPlayVideo(video, unitNumber);
      return;
    }

    try {
      setState(() => _downloadingIds.add(video.id));
      await DownloadService.downloadVideo(video: video);
      if (mounted) {
        setState(() {
          _downloadingIds.remove(video.id);
          _downloadedIds.add(video.id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.languageCode == 'am'
                  ? 'ቪዲዮው በተሳካ ሁኔታ ወደ Offline ተጭኗል!'
                  : 'Video downloaded successfully for offline viewing!',
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _downloadingIds.remove(video.id));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.languageCode == 'am'
                  ? 'ቪዲዮውን ማውረድ አልተቻለም። እባክዎ ኢንተርኔት ያረጋግጡ።'
                  : 'Could not download video. Please check connection.',
            ),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _openShortNote(int unitNumber, String unitTitle) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(
          pdfUrl: '',
          title: '${widget.subject} - Unit $unitNumber Short Note',
          subject: widget.subject,
          grade: widget.grade,
          unitNumber: unitNumber,
        ),
      ),
    );
  }

  void _openQuiz(int unitNumber, String unitTitle) {
    QuizSelectionDialogs.showModeSelectionModal(
      context: context,
      grade: widget.grade,
      subject: widget.subject,
      unitNumber: unitNumber,
      unitTitle: unitTitle,
      onModeChosen: (mode) {
        if (mode == QuizMode.practice) {
          QuizSelectionDialogs.showQuestionTypeModal(
            context: context,
            grade: widget.grade,
            subject: widget.subject,
            unitNumber: unitNumber,
            onTypeSelected: (chosenType) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => QuizScreen(
                    grade: widget.grade,
                    subject: widget.subject,
                    unit: unitNumber,
                    mode: QuizMode.practice,
                    initialQuestionType: chosenType,
                  ),
                ),
              );
            },
          );
        } else {
          QuizSelectionDialogs.showExamConfirmationModal(
            context: context,
            grade: widget.grade,
            subject: widget.subject,
            unitNumber: unitNumber,
            onStartExam: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => QuizScreen(
                    grade: widget.grade,
                    subject: widget.subject,
                    unit: unitNumber,
                    mode: QuizMode.exam,
                  ),
                ),
              );
            },
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

    final Color bgColor = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    final curriculumUnits = _getCurriculumUnits();

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: isAm ? 'ወደ ኋላ ተመለስ' : 'Back to Subjects',
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Grade ${widget.grade} • ${widget.subject}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
            Text(
              isAm
                  ? 'የቪዲዮ ትምህርቶች፣ ማስታወሻዎች እና ጥያቄዎች'
                  : 'Video lessons, short notes & quizzes',
              style: TextStyle(
                fontSize: 11.5,
                color: subColor,
              ),
            ),
          ],
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: _isLoading && _allVideos.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                children: [
                  // 1. TOP HERO SUBJECT BANNER (Mirroring Video Tab design)
                  _buildSubjectHeroBanner(isAm, isLight),

                  const SizedBox(height: 18),

                  // Section Title
                  Text(
                    isAm ? 'የምዕራፍ ቪዲዮዎች (Unit Video Lessons)' : 'Unit Video Lessons',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 2. EXPANDABLE UNITS LIST WITH MULTIPLE VIDEO PARTS
                  ...curriculumUnits.asMap().entries.map((entry) {
                    final int index = entry.key;
                    final unit = entry.value;
                    final int unitNumber = index + 1;

                    final String unitTitle = isAm
                        ? (unit['amUnit'] as String? ?? 'ክፍል $unitNumber')
                        : (unit['enUnit'] as String? ?? 'Unit $unitNumber');
                    final String unitDesc = isAm
                        ? (unit['amDesc'] as String? ?? '')
                        : (unit['enDesc'] as String? ?? '');

                    final bool isUnitFree = unitNumber <= 1;
                    final bool isUnlocked = isUnitFree ||
                        _isGradeUnlocked ||
                        SubscriptionService.isVideoUnitAccessibleSync(
                          widget.grade,
                          unitNumber,
                          subject: widget.subject,
                        );

                    final List<VideoModel> unitVideos =
                        _videosByUnit[unitNumber] ?? [];
                    final bool isExpanded = _expandedUnits.contains(unitNumber);

                    return _buildUnitCard(
                      unitNumber: unitNumber,
                      unitTitle: unitTitle,
                      unitDesc: unitDesc,
                      unitVideos: unitVideos,
                      isUnitFree: isUnitFree,
                      isUnlocked: isUnlocked,
                      isExpanded: isExpanded,
                      isAm: isAm,
                      isLight: isLight,
                      cardBg: cardBg,
                      textColor: textColor,
                      subColor: subColor,
                      borderColor: borderColor,
                    );
                  }),
                ],
              ),
      ),
    );
  }

  /// Top Subject Hero Banner matching the Video Tab style
  Widget _buildSubjectHeroBanner(bool isAm, bool isLight) {
    final totalVideos = _allVideos.length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            widget.subjectColor,
            widget.subjectColor.withValues(alpha: 0.8),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: widget.subjectColor.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified_rounded, size: 14, color: Colors.white),
                    const SizedBox(width: 5),
                    Text(
                      'Grade ${widget.grade} Curriculum',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  totalVideos > 0
                      ? '$totalVideos ${isAm ? 'ቪዲዮዎች' : 'Videos'}'
                      : (isAm ? 'ሙሉ ምዕራፎች' : 'Full Chapters'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            widget.subject,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isAm
                ? 'በቪዲዮ፣ በPDF ማጠቃለያ እና በፈተና ጥያቄዎች የተደራጀ የተሟላ ትምህርት'
                : 'Comprehensive curriculum lectures, exercise solutions and exam prep.',
            style: TextStyle(
              fontSize: 12.5,
              color: Colors.white.withValues(alpha: 0.88),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  /// Expandable Unit Card containing multiple YouTube/Drive/Storage Video parts
  Widget _buildUnitCard({
    required int unitNumber,
    required String unitTitle,
    required String unitDesc,
    required List<VideoModel> unitVideos,
    required bool isUnitFree,
    required bool isUnlocked,
    required bool isExpanded,
    required bool isAm,
    required bool isLight,
    required Color cardBg,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: !isUnlocked
              ? const Color(0xFFF59E0B).withValues(alpha: 0.4)
              : borderColor,
          width: 1.2,
        ),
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Unit Header Bar (Tap to toggle expand)
          InkWell(
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _expandedUnits.remove(unitNumber);
                } else {
                  _expandedUnits.add(unitNumber);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(
                children: [
                  // Unit Number Icon/Badge
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: widget.subjectColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(
                        '$unitNumber',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: widget.subjectColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Title & Video count
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          unitTitle,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          unitVideos.isNotEmpty
                              ? '${unitVideos.length} ${isAm ? 'የትምህርት ክፍሎች (Parts)' : 'Video Lessons'}'
                              : (isAm ? 'የትምህርት ክፍሎች' : 'Video Lesson Available'),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: subColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Lock/Unlock badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: isUnitFree
                          ? const Color(0xFF10B981).withValues(alpha: 0.12)
                          : (isUnlocked
                              ? const Color(0xFF0284C7).withValues(alpha: 0.12)
                              : const Color(0xFFF59E0B).withValues(alpha: 0.14)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isUnitFree
                              ? Icons.check_circle_rounded
                              : (isUnlocked
                                  ? Icons.lock_open_rounded
                                  : Icons.lock_rounded),
                          size: 13,
                          color: isUnitFree
                              ? const Color(0xFF10B981)
                              : (isUnlocked
                                  ? const Color(0xFF0284C7)
                                  : const Color(0xFFD97706)),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isUnitFree
                              ? (isAm ? 'ነጻ' : 'FREE')
                              : (isUnlocked
                                  ? (isAm ? 'ክፍት' : 'UNLOCKED')
                                  : (isAm ? 'ዝግ' : 'LOCKED')),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: isUnitFree
                              ? const Color(0xFF10B981)
                              : (isUnlocked
                                  ? const Color(0xFF0284C7)
                                  : const Color(0xFFD97706)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: subColor,
                  ),
                ],
              ),
            ),
          ),

          // Quick Action Hub for this Unit: PDF Notes & Quiz
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openShortNote(unitNumber, unitTitle),
                    icon: const Icon(Icons.description_rounded, size: 15, color: Color(0xFF2563EB)),
                    label: Text(
                      isAm ? 'ማስታወሻ' : 'Short Note',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      side: const BorderSide(color: Color(0xFF93C5FD)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openQuiz(unitNumber, unitTitle),
                    icon: const Icon(Icons.quiz_rounded, size: 15, color: Color(0xFF10B981)),
                    label: Text(
                      isAm ? 'ጥያቄዎች' : 'Unit Quiz',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF10B981)),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      side: const BorderSide(color: Color(0xFFA7F3D0)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 6),

          // Expanded Content: Multiple YouTube / Drive / Storage Video Parts
          if (isExpanded) ...[
            const Divider(height: 1),
            if (unitVideos.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: BrandedImagePlaceholder(
                  subject: widget.subject,
                  grade: widget.grade,
                  unitNumber: unitNumber,
                  height: 120,
                  customLabel: isAm ? 'ቪዲዮ በቅርቡ ይጫናል' : 'Video Pending Upload',
                  showPlayIcon: true,
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Column(
                  children: unitVideos.map((video) {
                    return _buildVideoPartCard(
                      video: video,
                      unitNumber: unitNumber,
                      isUnlocked: isUnlocked,
                      isAm: isAm,
                      isLight: isLight,
                      textColor: textColor,
                      subColor: subColor,
                    );
                  }).toList(),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// Modern YouTube / Play Store styled Video Part card
  Widget _buildVideoPartCard({
    required VideoModel video,
    required int unitNumber,
    required bool isUnlocked,
    required bool isAm,
    required bool isLight,
    required Color textColor,
    required Color subColor,
  }) {
    final bool isDownloaded = _downloadedIds.contains(video.id) || video.isOfflineDownloaded;
    final bool isDownloading = _downloadingIds.contains(video.id);
    final double progress = _downloadProgress[video.id] ?? 0.0;

    // Detect stream source (YouTube, Google Drive, or Cloud Storage)
    final bool isYt = video.youtubeId.isNotEmpty;
    final bool isDrive = video.isGoogleDrive;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 16:9 Thumbnail container
          GestureDetector(
            onTap: () => _onPlayVideo(video, unitNumber),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 110,
                height: 68,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Video Thumbnail or Branded Placeholder
                    if (video.thumbnailUrl.isNotEmpty)
                      Image.network(
                        video.thumbnailUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => BrandedImagePlaceholder(
                          subject: widget.subject,
                          grade: widget.grade,
                          unitNumber: unitNumber,
                          partNumber: video.partNumber,
                        ),
                      )
                    else
                      BrandedImagePlaceholder(
                        subject: widget.subject,
                        grade: widget.grade,
                        unitNumber: unitNumber,
                        partNumber: video.partNumber,
                      ),

                    // Play Icon Overlay
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),

                    // Duration Badge
                    Positioned(
                      bottom: 4,
                      right: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          video.durationText ?? '15 mins',
                          style: const TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          // Video Part Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Source Pill & Part indicator
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: isYt
                            ? const Color(0xFFEF4444).withValues(alpha: 0.15)
                            : (isDrive
                                ? const Color(0xFF0284C7).withValues(alpha: 0.15)
                                : const Color(0xFF10B981).withValues(alpha: 0.15)),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isYt ? 'Lesson' : 'HD Video',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: isYt
                              ? const Color(0xFFEF4444)
                              : const Color(0xFF0284C7),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Part ${video.partNumber}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // Title
                Text(
                  video.title.isNotEmpty
                      ? video.title
                      : '${widget.subject} Part ${video.partNumber}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                    height: 1.25,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                // Action row: Play and Download
                Row(
                  children: [
                    // Play Button
                    InkWell(
                      onTap: () => _onPlayVideo(video, unitNumber),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              !isUnlocked ? Icons.lock_outline_rounded : Icons.play_circle_rounded,
                              size: 14,
                              color: !isUnlocked ? const Color(0xFFD97706) : widget.subjectColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              !isUnlocked ? (isAm ? 'ይክፈቱ' : 'Unlock') : (isAm ? 'ይመልከቱ' : 'Watch'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: !isUnlocked ? const Color(0xFFD97706) : widget.subjectColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const Spacer(),

                    // Download Button
                    if (isDownloading)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              value: progress > 0 ? progress : null,
                              strokeWidth: 2,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${(progress * 100).toInt()}%',
                            style: TextStyle(fontSize: 10, color: subColor, fontWeight: FontWeight.bold),
                          ),
                        ],
                      )
                    else if (isDownloaded)
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF10B981)),
                          SizedBox(width: 3),
                          Text(
                            'Offline',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ],
                      )
                    else
                      InkWell(
                        onTap: () => _startDownload(video, unitNumber),
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.download_rounded, size: 14, color: subColor),
                              const SizedBox(width: 3),
                              Text(
                                isAm ? 'አውርድ' : 'Save',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: subColor,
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
    );
  }
}
