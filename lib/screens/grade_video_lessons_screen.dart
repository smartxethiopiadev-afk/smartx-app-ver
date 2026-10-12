// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import '../services/download_service.dart';
import '../services/video_service.dart';
import '../services/offline_manager.dart';
import '../services/subscription_service.dart';
import '../widgets/locked_unit_paywall_dialog.dart';
import 'video_lesson_screen.dart';

class GradeVideoLessonsScreen extends StatefulWidget {
  final int grade;
  final String? initialSubject;
  final bool isDarkMode;
  final String languageCode;

  const GradeVideoLessonsScreen({
    super.key,
    required this.grade,
    this.initialSubject,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  State<GradeVideoLessonsScreen> createState() => _GradeVideoLessonsScreenState();
}

class _GradeVideoLessonsScreenState extends State<GradeVideoLessonsScreen> {
  late String _selectedSubject;
  int _selectedUnitFilter = 0; // 0 for All Units, 1, 2, 3...
  bool _isLoading = true;
  List<VideoModel> _allVideos = [];
  String _searchQuery = '';
  bool _onlyDownloaded = false;
  final TextEditingController _searchController = TextEditingController();

  // Download state tracker: videoId -> progress (0.0 to 1.0)
  final Map<String, double> _downloadProgress = {};
  final Set<String> _downloadingIds = {};
  final Set<String> _downloadedIds = {};

  @override
  void initState() {
    super.initState();
    _selectedSubject = widget.initialSubject ?? 'All';
    _loadVideos();
    _checkDownloadedVideos();
    OfflineManager.addListener(_onOfflineStateChanged);
  }

  @override
  void dispose() {
    OfflineManager.removeListener(_onOfflineStateChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onOfflineStateChanged() {
    if (mounted) {
      _checkDownloadedVideos();
    }
  }

  Future<void> _checkDownloadedVideos() async {
    final offlineVideos = await OfflineManager.getOfflineVideos();
    if (mounted) {
      setState(() {
        _downloadedIds.clear();
        for (final v in offlineVideos) {
          if (v.grade == widget.grade) {
            _downloadedIds.add(v.id);
          }
        }
      });
    }
  }

  List<String> _getSubjects() {
    final base = VideoService.getSubjectsForGrade(widget.grade);
    return ['All', ...base];
  }

  Future<void> _loadVideos() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final list = await VideoService.fetchVideos(
        grade: widget.grade,
        subject: _selectedSubject == 'All' ? null : _selectedSubject,
      );

      if (mounted) {
        setState(() {
          _allVideos = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _downloadVideo(VideoModel video) async {
    if (_downloadingIds.contains(video.id)) return;

    final bool isAm = widget.languageCode == 'am';

    setState(() {
      _downloadingIds.add(video.id);
      _downloadProgress[video.id] = 0.05;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isAm
                    ? 'ቪዲዮው በመውረድ ላይ ነው (ከፍተኛ ፍጥነት)...'
                    : 'Downloading video at high speed...',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 2),
        backgroundColor: const Color(0xFF0284C7),
      ),
    );

    try {
      final downloaded = await DownloadService.downloadVideo(
        video: video,
        onProgress: (progress, received, total) {
          if (mounted) {
            setState(() {
              _downloadProgress[video.id] = progress;
            });
          }
        },
      );

      if (mounted) {
        setState(() {
          _downloadingIds.remove(video.id);
          _downloadProgress.remove(video.id);
          _downloadedIds.add(video.id);

          final idx = _allVideos.indexWhere((v) => v.id == video.id);
          if (idx != -1) {
            _allVideos[idx] = downloaded;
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
                        ? 'ቪዲዮው በተሳካ ሁኔታ ወርዷል! ያለ ኢንተርኔት መመልከት ይችላሉ።'
                        : 'Video downloaded successfully! Available offline anytime.',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloadingIds.remove(video.id);
          _downloadProgress.remove(video.id);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAm ? 'ማውረድ አልተሳካም፡ እንደገና ይሞክሩ' : 'Download failed: please retry',
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _playVideo(VideoModel video, {List<VideoModel>? unitVideos}) {
    final bool isUnlocked = video.isUnlocked ||
        video.unitNumber <= 1 ||
        SubscriptionService.isGradeUnlockedSync(widget.grade, subject: video.subject);

    if (!isUnlocked) {
      LockedUnitPaywallDialog.show(
        context,
        grade: widget.grade,
        subject: video.subject,
        unitNumber: video.unitNumber,
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
        onUnlocked: () {
          if (mounted) setState(() {});
        },
      );
      return;
    }

    VideoLessonScreen.openVideo(
      context,
      video: video,
      playlist: unitVideos ?? _allVideos.where((v) => v.subject == video.subject).toList(),
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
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

    Color gradeThemeColor;
    switch (widget.grade) {
      case 9:
        gradeThemeColor = const Color(0xFF2563EB);
        break;
      case 10:
        gradeThemeColor = const Color(0xFF059669);
        break;
      case 11:
        gradeThemeColor = const Color(0xFFEA580C);
        break;
      case 12:
        gradeThemeColor = const Color(0xFF7C3AED);
        break;
      default:
        gradeThemeColor = const Color(0xFF0284C7);
    }

    // Filter videos by search query and offline toggle
    final filteredVideos = _allVideos.where((v) {
      if (_onlyDownloaded && !_downloadedIds.contains(v.id)) {
        return false;
      }
      if (_selectedUnitFilter > 0 && v.unitNumber != _selectedUnitFilter) {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.toLowerCase().trim();
        final matchTitle = v.title.toLowerCase().contains(q);
        final matchSubject = v.subject.toLowerCase().contains(q);
        final matchUnit = 'unit ${v.unitNumber}'.contains(q) || 'ክፍል ${v.unitNumber}'.contains(q);
        final matchPart = 'part ${v.partNumber}'.contains(q) || 'ክፍል ${v.partNumber}'.contains(q);
        return matchTitle || matchSubject || matchUnit || matchPart;
      }
      return true;
    }).toList();

    // Group videos by unitNumber: Map<int, List<VideoModel>>
    final Map<int, List<VideoModel>> unitGroups = {};
    for (final v in filteredVideos) {
      unitGroups.putIfAbsent(v.unitNumber, () => []).add(v);
    }
    final sortedUnitKeys = unitGroups.keys.toList()..sort();

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: cardBg,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: gradeThemeColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isAm ? '${widget.grade}ኛ ክፍል' : 'Grade ${widget.grade}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: gradeThemeColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isAm ? 'የትምህርት ቪዲዮዎች እና ዩኒቶች' : 'Video Lessons & Units',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            Text(
              isAm
                  ? 'በአንድ ዩኒት በርካታ ቪዲዮዎች • በስልክዎ ያውርዱ'
                  : 'Multiple videos per unit • Fast offline downloads',
              style: TextStyle(
                fontSize: 11,
                color: subColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          // Filter only downloaded toggle
          IconButton(
            tooltip: isAm ? 'የወረዱ ቪዲዮዎች ብቻ' : 'Downloaded only',
            icon: Icon(
              _onlyDownloaded ? Icons.download_done_rounded : Icons.offline_pin_outlined,
              color: _onlyDownloaded ? const Color(0xFF10B981) : subColor,
            ),
            onPressed: () {
              setState(() {
                _onlyDownloaded = !_onlyDownloaded;
              });
            },
          ),
          IconButton(
            tooltip: isAm ? 'እንደገና ጫን' : 'Refresh',
            icon: Icon(Icons.refresh_rounded, color: subColor),
            onPressed: _loadVideos,
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Search Bar
          Container(
            color: cardBg,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                setState(() {
                  _searchQuery = val;
                });
              },
              style: TextStyle(fontSize: 13.5, color: textColor),
              decoration: InputDecoration(
                hintText: isAm
                    ? 'የቪዲዮ ወይም የዩኒት ርዕስ ይፈልጉ...'
                    : 'Search video lessons by unit or title...',
                hintStyle: TextStyle(fontSize: 13, color: subColor),
                prefixIcon: Icon(Icons.search_rounded, size: 20, color: subColor),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = '';
                          });
                        },
                      )
                    : null,
                filled: true,
                fillColor: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // 2. Subject Horizontal Pills
          Container(
            width: double.infinity,
            color: cardBg,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: _getSubjects().length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final subj = _getSubjects()[index];
                  final bool isSelected = _selectedSubject == subj;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedSubject = subj;
                        _selectedUnitFilter = 0; // reset unit
                      });
                      _loadVideos();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        gradient: isSelected
                            ? LinearGradient(
                                colors: [gradeThemeColor, gradeThemeColor.withValues(alpha: 0.85)],
                              )
                            : null,
                        color: isSelected
                            ? null
                            : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A)),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? gradeThemeColor
                              : (isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155)),
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: gradeThemeColor.withValues(alpha: 0.35),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          _getSubjectDisplay(subj, isAm),
                          style: TextStyle(
                            fontSize: 12,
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
          ),

          const Divider(height: 1, thickness: 1),

          // 3. Units and Videos List View
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      color: gradeThemeColor,
                    ),
                  )
                : filteredVideos.isEmpty
                    ? _buildEmptyState(isAm, textColor, subColor, gradeThemeColor)
                    : ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                        itemCount: sortedUnitKeys.length,
                        itemBuilder: (context, index) {
                          final unitNum = sortedUnitKeys[index];
                          final videosInUnit = unitGroups[unitNum] ?? [];
                          return _buildUnitSection(
                            unitNum: unitNum,
                            videos: videosInUnit,
                            isLight: isLight,
                            isAm: isAm,
                            textColor: textColor,
                            subColor: subColor,
                            borderColor: borderColor,
                            cardBg: cardBg,
                            gradeThemeColor: gradeThemeColor,
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  String _getSubjectDisplay(String subject, bool isAm) {
    if (!isAm) return subject;
    switch (subject) {
      case 'All':
        return 'ሁሉም';
      case 'Mathematics':
        return 'ሂሳብ';
      case 'Physics':
        return 'ፊዚክስ';
      case 'Chemistry':
        return 'ኬሚስትሪ';
      case 'Biology':
        return 'ስነ-ህይወት';
      case 'Civics':
        return 'የዜግነት ትምህርት';
      case 'English':
        return 'እንግሊዝኛ';
      case 'Economics':
        return 'ኢኮኖሚክስ';
      case 'Agriculture':
        return 'ግብርና';
      default:
        return subject;
    }
  }

  Widget _buildUnitSection({
    required int unitNum,
    required List<VideoModel> videos,
    required bool isLight,
    required bool isAm,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
    required Color cardBg,
    required Color gradeThemeColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.25),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Unit Header Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: gradeThemeColor.withValues(alpha: isLight ? 0.08 : 0.16),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              border: Border(
                bottom: BorderSide(
                  color: gradeThemeColor.withValues(alpha: 0.18),
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: gradeThemeColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isAm ? 'ዩኒት $unitNum' : 'Unit $unitNum',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _getUnitTitleFallback(unitNum, videos.first.subject, isAm),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: borderColor),
                  ),
                  child: Text(
                    isAm ? '${videos.length} ቪዲዮዎች' : '${videos.length} Videos',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: gradeThemeColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 16:9 Subject/Unit Cover Cards (Zero inner shadow + Continue & Download)
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: videos.map((video) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _buildVideoBoxCard(
                    video: video,
                    unitVideos: videos,
                    isLight: isLight,
                    isAm: isAm,
                    textColor: textColor,
                    subColor: subColor,
                    borderColor: borderColor,
                    gradeThemeColor: gradeThemeColor,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  String _getUnitTitleFallback(int unit, String subject, bool isAm) {
    switch (unit) {
      case 1:
        return isAm ? 'መግቢያ እና መሠረታዊ ፅንሰ-ሀሳቦች' : 'Foundations & Core Principles';
      case 2:
        return isAm ? 'ስሌቶች እና ቀመሮች' : 'Theories & Mathematical Systems';
      case 3:
        return isAm ? 'እኩልታዎች እና አተገባበራቸው' : 'Equations & Advanced Models';
      case 4:
        return isAm ? 'ትንታኔ እና መተግበሪያዎች' : 'Analysis & Practical Applications';
      case 5:
        return isAm ? 'የፈተና ጥያቄዎች እና መልሶች' : 'Review & Practice Problems';
      case 6:
        return isAm ? 'የዩኒት ማጠቃለያ እና ዝግጅት' : 'Comprehensive Unit Mastery';
      default:
        return isAm ? 'ክፍል $unit የትምህርት ማብራሪያ' : 'Unit $unit Curriculum Content';
    }
  }

  Widget _buildVideoBoxCard({
    required VideoModel video,
    required List<VideoModel> unitVideos,
    required bool isLight,
    required bool isAm,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
    required Color gradeThemeColor,
  }) {
    final bool isDownloaded = _downloadedIds.contains(video.id) || video.isOfflineDownloaded;
    final bool isDownloading = _downloadingIds.contains(video.id);
    final double progress = _downloadProgress[video.id] ?? 0.0;

    return Container(
      decoration: BoxDecoration(
        color: isLight ? Colors.white : const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDownloaded
              ? const Color(0xFF10B981).withValues(alpha: 0.6)
              : borderColor,
          width: isDownloaded ? 1.5 : 1.1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. PURE 16:9 FULL COVER THUMBNAIL (NO INNER SHADOW OR DARK OVERLAY)
          GestureDetector(
            onTap: () => _playVideo(video, unitVideos: unitVideos),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildThumbnailImage(video, isLight, isAm, subColor),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: _buildFavoriteIconWidget(video.id),
                  ),
                ],
              ),
            ),
          ),

          if (isDownloading)
            LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: borderColor,
              color: const Color(0xFF10B981),
            ),

          // 2. Clean Footer below 16:9 Cover with Download & Continue Button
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
                        color: gradeThemeColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${video.subject} • ${isAm ? 'ክፍል ${video.partNumber}' : 'Part ${video.partNumber}'}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          color: gradeThemeColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.schedule_rounded, size: 13, color: subColor),
                    const SizedBox(width: 4),
                    Text(
                      video.durationText ?? '15:00',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: subColor,
                      ),
                    ),
                    const Spacer(),
                    if (isDownloaded)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isAm ? 'ወርዷል' : 'Offline Ready',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF10B981),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _downloadVideo(video),
                      icon: isDownloading
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF10B981),
                              ),
                            )
                          : Icon(
                              isDownloaded
                                  ? Icons.download_done_rounded
                                  : Icons.download_rounded,
                              size: 16,
                              color: isDownloaded
                                  ? const Color(0xFF10B981)
                                  : textColor,
                            ),
                      label: Text(
                        isDownloading
                            ? '${(progress * 100).toInt()}%'
                            : (isDownloaded
                                ? (isAm ? 'ወርዷል' : 'Downloaded')
                                : (isAm ? 'አውርድ' : 'Download')),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isDownloaded
                              ? const Color(0xFF10B981)
                              : textColor,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: isDownloaded
                              ? const Color(0xFF10B981)
                              : borderColor,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _playVideo(video, unitVideos: unitVideos),
                        icon: const Icon(Icons.play_circle_fill_rounded, size: 18),
                        label: Text(
                          isAm ? 'ቀጥል (Continue)' : 'Continue',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: gradeThemeColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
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

  Widget _buildThumbnailImage(VideoModel video, bool isLight, bool isAm, Color subColor) {
    if (!kIsWeb && video.localThumbnailPath != null && video.localThumbnailPath!.isNotEmpty) {
      final file = File(video.localThumbnailPath!);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
        );
      }
    }

    final String coverUrl = video.effectiveCoverUrl;
    if (coverUrl.isNotEmpty && coverUrl.startsWith('http')) {
      return Image.network(
        coverUrl,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildPlaceholderThumb(video, isLight),
      );
    }

    return _buildPlaceholderThumb(video, isLight);
  }

  Widget _buildPlaceholderThumb(VideoModel video, bool isLight) {
    Color gradColor = const Color(0xFF1E293B);
    switch (video.grade) {
      case 9:
        gradColor = const Color(0xFF1E40AF);
        break;
      case 10:
        gradColor = const Color(0xFF065F46);
        break;
      case 11:
        gradColor = const Color(0xFF9A3412);
        break;
      case 12:
        gradColor = const Color(0xFF5B21B6);
        break;
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [gradColor, const Color(0xFF0F172A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 22, color: Colors.white54),
            const SizedBox(height: 4),
            Text(
              isLight ? 'ምስሉን መጫን አልተቻለም' : 'ምስሉን መጫን አልተቻለም (Field loading)',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${video.subject} • ${video.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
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

  Widget _buildEmptyState(bool isAm, Color textColor, Color subColor, Color gradeThemeColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: gradeThemeColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.video_library_rounded, size: 40, color: gradeThemeColor),
            ),
            const SizedBox(height: 16),
            Text(
              isAm ? 'ምንም ቪዲዮ አልተገኘም' : 'No video lessons found',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: textColor),
            ),
            const SizedBox(height: 6),
            Text(
              isAm
                  ? 'እባክዎ ሌላ የትምህርት አይነት ወይም ዩኒት ይምረጡ'
                  : 'Try selecting a different subject or clearing your search.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subColor),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _selectedSubject = 'All';
                  _searchQuery = '';
                  _onlyDownloaded = false;
                  _searchController.clear();
                });
                _loadVideos();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: gradeThemeColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(isAm ? 'ሁሉንም አሳይ' : 'Show All Lessons'),
            ),
          ],
        ),
      ),
    );
  }
}
