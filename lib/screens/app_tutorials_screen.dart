// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import '../services/video_service.dart';
import '../services/offline_manager.dart';
import '../widgets/youtube_video_player_dialog.dart';
import 'fullscreen_video_player_screen.dart';

class AppTutorialsScreen extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final String initialFilter; // 'all', 'how_to_start', 'motivation', 'offline'

  const AppTutorialsScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.initialFilter = 'all',
  });

  static Future<void> open(
    BuildContext context, {
    required bool isDarkMode,
    required String languageCode,
    String initialFilter = 'all',
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AppTutorialsScreen(
          isDarkMode: isDarkMode,
          languageCode: languageCode,
          initialFilter: initialFilter,
        ),
      ),
    );
  }

  @override
  State<AppTutorialsScreen> createState() => _AppTutorialsScreenState();
}

class _AppTutorialsScreenState extends State<AppTutorialsScreen> {
  List<VideoModel> _allVideos = [];
  List<VideoModel> _filteredVideos = [];
  Set<String> _downloadedVideoIds = {};
  final Map<String, double> _downloadProgress = {};

  bool _isLoading = true;
  String _activeFilter = 'all'; // 'all', 'how_to_start', 'motivation', 'offline'
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _activeFilter = widget.initialFilter;
    _loadVideos();
    OfflineManager.addListener(_refreshOfflineStatus);
  }

  @override
  void dispose() {
    _searchController.dispose();
    OfflineManager.removeListener(_refreshOfflineStatus);
    super.dispose();
  }

  Future<void> _refreshOfflineStatus() async {
    final offlineVideos = await OfflineManager.getOfflineVideos();
    if (mounted) {
      setState(() {
        _downloadedVideoIds = offlineVideos.map((v) => v.id).toSet();
      });
      _applyFilter();
    }
  }

  Future<void> _loadVideos() async {
    setState(() => _isLoading = true);
    try {
      final videos = await VideoService.fetchTutorialVideosList();
      final offlineVideos = await OfflineManager.getOfflineVideos();
      _downloadedVideoIds = offlineVideos.map((v) => v.id).toSet();

      // Merge online videos and offline videos (ensuring downloaded local paths exist)
      final Map<String, VideoModel> videoMap = {};
      for (final v in videos) {
        videoMap[v.id] = v;
      }
      for (final ov in offlineVideos) {
        videoMap[ov.id] = ov;
      }

      if (mounted) {
        setState(() {
          _allVideos = videoMap.values.toList();
          _isLoading = false;
        });
        _applyFilter();
      }
    } catch (_) {
      final offlineVideos = await OfflineManager.getOfflineVideos();
      if (mounted) {
        setState(() {
          _allVideos = offlineVideos;
          _downloadedVideoIds = offlineVideos.map((v) => v.id).toSet();
          _isLoading = false;
        });
        _applyFilter();
      }
    }
  }

  void _applyFilter() {
    final query = _searchQuery.toLowerCase().trim();
    List<VideoModel> list = List.from(_allVideos);

    if (_activeFilter == 'how_to_start') {
      list = list.where((v) => v.isHowToStart).toList();
    } else if (_activeFilter == 'motivation') {
      list = list.where((v) => v.isMotivation).toList();
    } else if (_activeFilter == 'offline') {
      list = list.where((v) => _downloadedVideoIds.contains(v.id)).toList();
    }

    if (query.isNotEmpty) {
      list = list.where((v) {
        final t = v.title.toLowerCase();
        final s = v.subject.toLowerCase();
        return t.contains(query) || s.contains(query);
      }).toList();
    }

    setState(() {
      _filteredVideos = list;
    });
  }

  Future<void> _handleDownload(VideoModel video) async {
    final bool isAm = widget.languageCode == 'am';
    final bool isDownloaded = _downloadedVideoIds.contains(video.id);

    if (isDownloaded) {
      // Confirm deletion
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
          title: Text(
            isAm ? 'ቪዲዮውን መሰረዝ ይፈልጋሉ?' : 'Remove Download?',
            style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black87),
          ),
          content: Text(
            isAm
                ? '"${video.title}" ከወረዱ ቪዲዮዎች ይጥፋ?'
                : 'Remove "${video.title}" from offline storage?',
            style: TextStyle(color: widget.isDarkMode ? Colors.white70 : Colors.black54),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isAm ? 'ተው' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(isAm ? 'አጥፋ' : 'Remove', style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );

      if (confirm == true) {
        await OfflineManager.removeOfflineVideo(video.id);
        setState(() {
          _downloadedVideoIds.remove(video.id);
        });
        _applyFilter();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isAm ? 'ቪዲዮው ከመስመር ውጭ ተሰርዟል' : 'Video removed from offline'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
      return;
    }

    // Start download with real progress
    setState(() {
      _downloadProgress[video.id] = 0.05;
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
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isAm ? '"${video.title}" በማውረድ ላይ ነው...' : 'Downloading "${video.title}"...',
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF0284C7),
        behavior: SnackBarBehavior.floating,
      ),
    );

    try {
      final downloadedVideo = await OfflineManager.downloadAndSaveVideo(
        video,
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
          _downloadProgress.remove(video.id);
          _downloadedVideoIds.add(video.id);
          // update video in list with local path
          final idx = _allVideos.indexWhere((v) => v.id == video.id);
          if (idx != -1) {
            _allVideos[idx] = downloadedVideo;
          }
        });
        _applyFilter();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAm ? 'ቪዲዮው ከመስመር ውጭ በተሳካ ሁኔታ ወርዷል!' : 'Video downloaded successfully for offline viewing!',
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
        setState(() {
          _downloadProgress.remove(video.id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAm ? 'ቪዲዮውን ማውረድ አልተሳካም: $e' : 'Download failed: $e'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _playVideo(VideoModel video) {
    // If downloaded locally, open in fullscreen player directly
    if (video.localFilePath != null && video.localFilePath!.isNotEmpty) {
      FullscreenVideoPlayerScreen.open(
        context,
        videoUrl: video.localFilePath!,
        title: video.title,
        subtitle: widget.languageCode == 'am' ? 'ከመስመር ውጭ የወረደ (Offline)' : 'Offline Downloaded',
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
      );
      return;
    }

    if (video.hasDirectStream && video.streamUrl.isNotEmpty) {
      FullscreenVideoPlayerScreen.open(
        context,
        videoUrl: video.streamUrl,
        title: video.title,
        subtitle: video.videoType,
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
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
    final bool isLight = !widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';
    final Color bgColor = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0.5,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isAm ? 'የመተግበሪያ እና የተነሳሽነት ቪዲዮዎች' : 'App Guides & Motivation Videos',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 22, color: Color(0xFF0284C7)),
            onPressed: _loadVideos,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadVideos,
        color: const Color(0xFF0284C7),
        child: Column(
          children: [
            // Search Bar & Filter Chips
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              color: cardBg,
              child: Column(
                children: [
                  // Search box
                  Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF334155),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) {
                        _searchQuery = val;
                        _applyFilter();
                      },
                      style: TextStyle(fontSize: 13, color: textColor),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.search_rounded, size: 20, color: subColor),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                color: subColor,
                                onPressed: () {
                                  _searchController.clear();
                                  _searchQuery = '';
                                  _applyFilter();
                                },
                              )
                            : null,
                        hintText: isAm ? 'ቪዲዮዎችን ፈልግ...' : 'Search tutorials or motivation...',
                        hintStyle: TextStyle(fontSize: 12.5, color: subColor),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChip(
                          label: isAm ? 'ሁሉም (${_allVideos.length})' : 'All (${_allVideos.length})',
                          filterKey: 'all',
                          icon: Icons.grid_view_rounded,
                        ),
                        const SizedBox(width: 8),
                        _buildFilterChip(
                          label: isAm ? 'የአጠቃቀም መመሪያ' : 'How to Start',
                          filterKey: 'how_to_start',
                          icon: Icons.play_circle_outline_rounded,
                          color: const Color(0xFF0284C7),
                        ),
                        const SizedBox(width: 8),
                        _buildFilterChip(
                          label: isAm ? 'የሞራል እና ተነሳሽነት' : 'Motivation',
                          filterKey: 'motivation',
                          icon: Icons.lightbulb_outline_rounded,
                          color: const Color(0xFF8B5CF6),
                        ),
                        const SizedBox(width: 8),
                        _buildFilterChip(
                          label: isAm ? 'የወረዱ (${_downloadedVideoIds.length})' : 'Offline (${_downloadedVideoIds.length})',
                          filterKey: 'offline',
                          icon: Icons.download_done_rounded,
                          color: const Color(0xFF10B981),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Video List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: Color(0xFF0284C7)),
                    )
                  : _filteredVideos.isEmpty
                      ? _buildEmptyState(isLight, isAm, textColor, subColor)
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          itemCount: _filteredVideos.length,
                          itemBuilder: (context, index) {
                            final video = _filteredVideos[index];
                            return _buildVideoCard(
                              video: video,
                              isLight: isLight,
                              isAm: isAm,
                              cardBg: cardBg,
                              textColor: textColor,
                              subColor: subColor,
                              borderColor: borderColor,
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required String filterKey,
    required IconData icon,
    Color? color,
  }) {
    final bool isSelected = _activeFilter == filterKey;
    final Color activeColor = color ?? const Color(0xFF0284C7);

    return InkWell(
      onTap: () {
        setState(() => _activeFilter = filterKey);
        _applyFilter();
      },
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : activeColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? activeColor : activeColor.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? Colors.white : activeColor,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Colors.white : activeColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isLight, bool isAm, Color textColor, Color subColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.smart_display_rounded, size: 54, color: Color(0xFF0284C7)),
            ),
            const SizedBox(height: 16),
            Text(
              isAm ? 'ምንም ቪዲዮ አልተገኘም' : 'No videos found',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isAm
                  ? 'እባክዎ የበይነመረብ ግንኙነትዎን ወይም የተመረጠውን ማጣሪያ ያረጋግጡ'
                  : 'Check your internet connection or try changing the filter',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: subColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoCard({
    required VideoModel video,
    required bool isLight,
    required bool isAm,
    required Color cardBg,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
  }) {
    final String thumbUrl = video.thumbnailUrl;
    final bool isDownloaded = _downloadedVideoIds.contains(video.id);
    final double? progress = _downloadProgress[video.id];
    final bool isDownloading = progress != null;

    final bool isMotivation = video.isMotivation;
    final Color badgeColor = isMotivation ? const Color(0xFF8B5CF6) : const Color(0xFF0284C7);
    final String badgeLabel = isMotivation
        ? (isAm ? 'ተነሳሽነት' : 'Motivation')
        : (isAm ? 'እንዴት ልጀምር' : 'How to Start');

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.2),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. YouTube Aspect Ratio (16:9) Thumbnail with Focal Cover
          Stack(
            alignment: Alignment.center,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: SizedBox(
                  width: double.infinity,
                  child: thumbUrl.isNotEmpty
                      ? Image.network(
                          thumbUrl,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                          errorBuilder: (ctx, err, stack) => _buildPlaceholderThumbnail(video, isAm),
                          loadingBuilder: (ctx, child, progress) {
                            if (progress == null) return child;
                            return Container(
                              color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
                              child: Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0284C7)),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      isAm ? 'ምስል በመጫን ላይ...' : 'Loading image...',
                                      style: TextStyle(fontSize: 10.5, color: subColor),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        )
                      : _buildPlaceholderThumbnail(video, isAm),
                ),
              ),

              // Play overlay button
              GestureDetector(
                onTap: () => _playVideo(video),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.92),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 28),
                ),
              ),

              // Category Badge (Top Left)
              Positioned(
                left: 10,
                top: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Text(
                    badgeLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),

              // Eye Badge (Top Right) - Distinctly Visible
              Positioned(
                right: 10,
                top: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 0.8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.remove_red_eye_rounded, color: Colors.white, size: 13),
                      const SizedBox(width: 4),
                      Text(
                        isAm ? 'እይ' : 'Watch',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Duration / Offline badge (Bottom Right)
              Positioned(
                right: 10,
                bottom: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isDownloaded) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.offline_pin_rounded, color: Colors.white, size: 12),
                            const SizedBox(width: 4),
                            Text(
                              isAm ? 'ወርዷል' : 'Offline',
                              style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        video.durationText ?? '5 mins',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // 2. Bottom Info & Direct "Continue" Action
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            video.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isMotivation
                                ? (isAm ? 'የትምህርት ተነሳሽነት እና የሞራል ምክር' : 'Academic inspiration & motivation')
                                : (isAm ? 'የመተግበሪያ አጠቃቀም ዝርዝር መመሪያ' : 'Step-by-step application walkthrough'),
                            style: TextStyle(fontSize: 11, color: subColor),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Quick Download Icon Button
                    if (isDownloading)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF0284C7)),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 13,
                              height: 13,
                              child: CircularProgressIndicator(
                                value: progress > 0 ? progress : null,
                                strokeWidth: 1.8,
                                color: const Color(0xFF0284C7),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${(progress * 100).toInt()}%',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0284C7),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      IconButton(
                        onPressed: () => _handleDownload(video),
                        tooltip: isDownloaded ? (isAm ? 'ወርዷል' : 'Saved') : (isAm ? 'አውርድ' : 'Download'),
                        icon: Icon(
                          isDownloaded ? Icons.check_circle_rounded : Icons.download_rounded,
                          size: 20,
                          color: isDownloaded ? const Color(0xFF10B981) : const Color(0xFF0284C7),
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: isDownloaded
                              ? const Color(0xFF10B981).withValues(alpha: 0.1)
                              : const Color(0xFF0284C7).withValues(alpha: 0.1),
                          padding: const EdgeInsets.all(7),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),

                // Dedicated "Continue" (ቀጥል) Button
                SizedBox(
                  width: double.infinity,
                  height: 38,
                  child: ElevatedButton(
                    onPressed: () => _playVideo(video),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          isAm ? 'ቀጥል (ቪዲዮውን ይመልከቱ)' : 'Continue (Watch Video)',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward_rounded, size: 15),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderThumbnail(VideoModel video, bool isAm) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.wifi_off_rounded, color: Colors.white60, size: 30),
            const SizedBox(height: 5),
            Text(
              isAm ? 'ምስል መጫን አልተቻለም' : 'Thumbnail load failed',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              isAm ? '(ከመስመር ውጭ)' : '(Offline)',
              style: const TextStyle(color: Colors.white54, fontSize: 9.5),
            ),
          ],
        ),
      ),
    );
  }
}
