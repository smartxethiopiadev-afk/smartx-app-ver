import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import '../services/subscription_service.dart';
import '../services/video_service.dart';
import '../widgets/account_upgrade_dialog.dart';
import '../widgets/youtube_video_player_dialog.dart';
import '../services/offline_manager.dart';
import 'video_coming_soon_screen.dart';

class VideoLessonScreen extends StatefulWidget {
  final int grade;
  final String subject;
  final int unitNumber;
  final String unitTitle;
  final bool isDarkMode;
  final String languageCode;

  const VideoLessonScreen({
    super.key,
    required this.grade,
    required this.subject,
    required this.unitNumber,
    required this.unitTitle,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  State<VideoLessonScreen> createState() => _VideoLessonScreenState();
}

class _VideoLessonScreenState extends State<VideoLessonScreen> {
  bool _isLoading = true;
  List<VideoModel> _videos = [];
  String? _errorMessage;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'all'; // 'all', 'lecture', 'examples'

  @override
  void initState() {
    super.initState();
    _loadVideos();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadVideos() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await VideoService.fetchVideos(
        grade: widget.grade,
        subject: widget.subject,
        unit: widget.unitNumber,
      );

      if (mounted) {
        setState(() {
          _videos = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _handleUpgradeRedirection() {
    AccountUpgradeDialog.show(
      context,
      isDarkMode: widget.isDarkMode,
      languageCode: widget.languageCode,
      initialGrade: widget.grade,
      onSuccess: () {
        if (mounted) setState(() {});
      },
    );
  }

  void _playVideo(VideoModel video) {
    final bool isUnlocked = video.isUnlocked ||
        video.unitNumber <= 1 ||
        SubscriptionService.isGradeUnlockedSync(widget.grade, subject: widget.subject);

    if (!isUnlocked) {
      _handleUpgradeRedirection();
      return;
    }

    if ((video.videoUrl ?? '').isEmpty && (video.youtubeVideoId ?? '').isEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => VideoComingSoonScreen(
            isDarkMode: widget.isDarkMode,
            languageCode: widget.languageCode,
          ),
        ),
      );
      return;
    }

    YouTubeVideoPlayerDialog.show(
      context,
      video: video,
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
    const Color primaryColor = Color(0xFF0284C7);

    final filteredVideos = _videos.where((v) {
      final matchesSearch = v.title.toLowerCase().contains(_searchQuery) ||
          'part ${v.partNumber}'.contains(_searchQuery) ||
          'ክፍል ${v.partNumber}'.contains(_searchQuery);
      return matchesSearch;
    }).toList();

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        scrolledUnderElevation: 0,
        backgroundColor: cardBg,
        elevation: 0.5,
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
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isAm ? '${widget.grade}ኛ ክፍል' : 'Grade ${widget.grade}',
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: primaryColor),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.subject,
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
              widget.unitTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: subColor,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textColor),
            tooltip: isAm ? 'እንደገና ጫን' : 'Refresh',
            onPressed: _loadVideos,
          ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: primaryColor, strokeWidth: 3),
                  const SizedBox(height: 16),
                  Text(
                    isAm ? 'የቪዲዮ ትምህርቶች በመጫን ላይ...' : 'Loading video lessons...',
                    style: TextStyle(color: subColor, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            )
          : _videos.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            color: primaryColor.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.video_library_outlined,
                            size: 46,
                            color: primaryColor,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          isAm
                              ? 'የምዕራፍ ${widget.unitNumber} ቪዲዮ በቅርቡ ይጫናል'
                              : 'Unit ${widget.unitNumber} Video Lessons Coming Soon',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _errorMessage != null
                              ? (isAm ? 'ስህተት ተከስቷል፡ $_errorMessage' : 'Notice: $_errorMessage')
                              : (isAm
                                  ? 'የዚህ ክፍል ቪዲዮ ገና አልተጫነም። አዲስ ቪዲዮ ሲጨመር ወዲያውኑ እዚህ ይታያል።'
                                  : 'No video lessons published for this unit yet. When uploaded by the academic team, they will stream automatically here.'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: subColor,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: _loadVideos,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(
                            isAm ? 'ዳታቤዝ ፈትሽ (Refresh)' : 'Check Database for Videos',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Top Search & Filter Bar
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor, width: 1.2),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.search_rounded, color: primaryColor, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              onChanged: (val) {
                                setState(() {
                                  _searchQuery = val.trim().toLowerCase();
                                });
                              },
                              style: TextStyle(color: textColor, fontSize: 13.5, fontWeight: FontWeight.w600),
                              decoration: InputDecoration(
                                hintText: isAm ? 'ቪዲዮ ፈልግ (ለምሳሌ part 1)...' : 'Search video lesson parts...',
                                hintStyle: TextStyle(color: subColor, fontSize: 12.5),
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                          if (_searchQuery.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Filter chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip('all', isAm ? 'ሁሉም ቪዲዮዎች (${_videos.length})' : 'All Videos (${_videos.length})', isLight),
                          const SizedBox(width: 8),
                          _buildFilterChip('lecture', isAm ? 'ዋና ትምህርት' : 'Core Lectures', isLight),
                          const SizedBox(width: 8),
                          _buildFilterChip('examples', isAm ? 'የተሰሩ ምሳሌዎች' : 'Exam Solutions', isLight),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Video Lessons List
                    ...filteredVideos.map((video) {
                      final bool hasDirectStream = video.hasDirectStream;
                      final bool isUnlocked = video.isUnlocked ||
                          video.unitNumber <= 1 ||
                          SubscriptionService.isGradeUnlockedSync(widget.grade, subject: widget.subject);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: !isUnlocked
                                ? const Color(0xFFD97706).withValues(alpha: 0.35)
                                : borderColor,
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.22),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Video Banner / Stream Thumbnail
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                AspectRatio(
                                  aspectRatio: 16 / 9,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0F172A),
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                                      image: video.thumbnailUrl.isNotEmpty
                                          ? DecorationImage(
                                              image: NetworkImage(video.thumbnailUrl),
                                              fit: BoxFit.cover,
                                            )
                                          : null,
                                    ),
                                    child: video.thumbnailUrl.isEmpty
                                        ? Container(
                                            decoration: const BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: [Color(0xFF0D2353), Color(0xFF1E3A8A)],
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                              ),
                                            ),
                                            child: Center(
                                              child: Icon(
                                                Icons.play_circle_fill_rounded,
                                                color: Colors.white.withValues(alpha: 0.6),
                                                size: 56,
                                              ),
                                            ),
                                          )
                                        : null,
                                  ),
                                ),
                                // Play Overlay Button
                                GestureDetector(
                                  onTap: () => !isUnlocked ? _handleUpgradeRedirection() : _playVideo(video),
                                  child: Container(
                                    width: 58,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      color: !isUnlocked
                                          ? const Color(0xFFD97706)
                                          : const Color(0xFFEF4444),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: (!isUnlocked ? const Color(0xFFD97706) : const Color(0xFFEF4444))
                                              .withValues(alpha: 0.45),
                                          blurRadius: 14,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      !isUnlocked ? Icons.lock_rounded : Icons.play_arrow_rounded,
                                      size: !isUnlocked ? 26 : 38,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                // Duration Pill
                                Positioned(
                                  right: 12,
                                  bottom: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.8),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.schedule_rounded, size: 12, color: Colors.white),
                                        const SizedBox(width: 4),
                                        Text(
                                          video.durationText ?? '15 mins',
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
                                // Lock / Badge Tag
                                Positioned(
                                  left: 12,
                                  top: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: !isUnlocked
                                          ? const Color(0xFFD97706)
                                          : const Color(0xFF10B981).withValues(alpha: 0.95),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          !isUnlocked ? Icons.lock_rounded : Icons.verified_rounded,
                                          size: 12,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          !isUnlocked
                                              ? (isAm ? 'የተቆለፈ' : 'Locked')
                                              : (hasDirectStream ? 'HD Stream' : 'HD Video'),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Video Text Info
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: primaryColor.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          isAm ? 'ክፍል ${video.partNumber}' : 'Part ${video.partNumber}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w900,
                                            color: primaryColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          video.title,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w900,
                                            color: textColor,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    isAm
                                        ? 'የ${widget.subject} ምዕራፍ ${widget.unitNumber} ዋና ዋና ፅንሰ-ሀሳቦችን የሚያብራራ ትምህርት።'
                                        : 'Detailed video lecture breaking down unit formulas, theories, and matric questions.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: subColor,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 14),

                                  // Action Buttons: Watch & Download
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed: () => !isUnlocked ? _handleUpgradeRedirection() : _playVideo(video),
                                          icon: Icon(
                                            !isUnlocked ? Icons.lock_open_rounded : Icons.play_arrow_rounded,
                                            size: 18,
                                          ),
                                          label: Text(
                                            !isUnlocked
                                                ? (isAm ? 'ይክፈቱ' : 'Unlock')
                                                : (isAm ? 'ተመልከት' : 'Watch'),
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: !isUnlocked ? const Color(0xFFD97706) : const Color(0xFFEF4444),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(vertical: 12),
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      OutlinedButton.icon(
                                        onPressed: () async {
                                          if (!isUnlocked) {
                                            _handleUpgradeRedirection();
                                            return;
                                          }
                                          await OfflineManager.saveOfflineVideo(video);
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  isAm ? 'ቪዲዮው ከመስመር ውጭ ተቀምጧል!' : 'Video saved offline!',
                                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                                ),
                                                backgroundColor: const Color(0xFF10B981),
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          }
                                        },
                                        icon: Icon(
                                          !isUnlocked ? Icons.lock_rounded : Icons.download_rounded,
                                          size: 16,
                                          color: !isUnlocked ? const Color(0xFFD97706) : textColor,
                                        ),
                                        label: Text(
                                          isAm ? 'አውርድ' : 'Save',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: !isUnlocked ? const Color(0xFFD97706) : textColor,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          side: BorderSide(color: !isUnlocked ? const Color(0xFFD97706) : borderColor),
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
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
                    }),
                  ],
                ),
    );
  }

  Widget _buildFilterChip(String filterKey, String label, bool isLight) {
    final bool isSelected = _selectedFilter == filterKey;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = filterKey;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF0284C7)
              : (isLight ? const Color(0xFFF1F5F9) : const Color(0xFF334155)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? Colors.white : (isLight ? const Color(0xFF475569) : const Color(0xFFCBD5E1)),
          ),
        ),
      ),
    );
  }
}
