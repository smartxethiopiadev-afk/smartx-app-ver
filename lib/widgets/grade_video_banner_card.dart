// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import '../services/offline_manager.dart';
import '../services/subscription_service.dart';
import '../widgets/locked_unit_paywall_dialog.dart';
import '../screens/how_to_start_screen.dart';

/// 16:9 Editorial Banner Video Card for Grade Curriculum Lessons (Chemistry, Physics, etc.)
///
/// Clean Architecture:
/// 1. Strict 16:9 cover image with ZERO tint, zero scrim, and zero overlay covering the photo!
/// 2. Clean typography and badges neatly positioned below the image in the card body.
/// 3. Offline resilience: when offline or image load fails, holds the exact 16:9 space without
///    shifting, displaying a clean offline indicator ("ምስሉ አልተጫነም / Offline").
/// 4. Real download button with live % progress.
/// 5. Prominent "ቀጥል / Continue" button that navigates directly to the dedicated player screen.
class GradeVideoBannerCard extends StatefulWidget {
  final VideoModel video;
  final bool isDarkMode;
  final String languageCode;
  final Color? customAccentColor;
  final VoidCallback? onContinue;
  final VoidCallback? onDownloadCompleted;

  const GradeVideoBannerCard({
    super.key,
    required this.video,
    required this.isDarkMode,
    required this.languageCode,
    this.customAccentColor,
    this.onContinue,
    this.onDownloadCompleted,
  });

  @override
  State<GradeVideoBannerCard> createState() => _GradeVideoBannerCardState();
}

class _GradeVideoBannerCardState extends State<GradeVideoBannerCard> {
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  bool _isDownloaded = false;

  @override
  void initState() {
    super.initState();
    _checkDownloadedStatus();
  }

  void _checkDownloadedStatus() {
    final downloaded = widget.video.isOfflineDownloaded ||
        OfflineManager.isDownloadedSync(widget.video.id);
    if (mounted) {
      setState(() => _isDownloaded = downloaded);
    }
  }

  Color _resolveSubjectColor(String subject) {
    if (widget.customAccentColor != null) {
      return widget.customAccentColor!;
    }
    final s = subject.toLowerCase();
    if (s.contains('chem') || s.contains('ኬሚስትሪ')) {
      return const Color(0xFFEA580C); // Warm Ember Orange for Chemistry
    } else if (s.contains('phys') || s.contains('ፊዚክስ')) {
      return const Color(0xFFDC2626); // Crimson Red for Physics
    } else if (s.contains('math') || s.contains('ሂሳብ')) {
      return const Color(0xFF2563EB); // Royal Blue for Math
    } else if (s.contains('bio') || s.contains('ስነ-ህይወት')) {
      return const Color(0xFF16A34A); // Emerald Green for Biology
    } else if (s.contains('civ') || s.contains('ዜግነት')) {
      return const Color(0xFF0284C7); // Sky Blue for Civics
    } else if (s.contains('agri') || s.contains('ግብርና')) {
      return const Color(0xFF059669); // Forest Green for Agriculture
    } else if (s.contains('econ') || s.contains('ኢኮኖሚክስ')) {
      return const Color(0xFFD97706); // Amber for Economics
    }
    return const Color(0xFF7C3AED); // Deep Purple fallback
  }

  IconData _resolveSubjectIcon(String subject) {
    final s = subject.toLowerCase();
    if (s.contains('chem') || s.contains('ኬሚስትሪ')) return Icons.science_rounded;
    if (s.contains('phys') || s.contains('ፊዚክስ')) return Icons.bolt_rounded;
    if (s.contains('math') || s.contains('ሂሳብ')) return Icons.calculate_rounded;
    if (s.contains('bio') || s.contains('ስነ-ህይወት')) return Icons.eco_rounded;
    if (s.contains('civ') || s.contains('ዜግነት')) return Icons.gavel_rounded;
    if (s.contains('agri') || s.contains('ግብርና')) return Icons.agriculture_rounded;
    if (s.contains('econ') || s.contains('ኢኮኖሚክስ')) return Icons.trending_up_rounded;
    return Icons.menu_book_rounded;
  }

  void _navigateToPlayer() {
    final bool isUnlocked = widget.video.isUnlocked ||
        widget.video.unitNumber <= 1 ||
        SubscriptionService.isGradeUnlockedSync(widget.video.grade, subject: widget.video.subject);

    if (!isUnlocked) {
      LockedUnitPaywallDialog.show(
        context,
        grade: widget.video.grade,
        subject: widget.video.subject,
        unitNumber: widget.video.unitNumber,
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
      );
      return;
    }

    if (widget.onContinue != null) {
      widget.onContinue!();
    } else {
      HowToStartScreen.open(
        context,
        video: widget.video,
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
        initialCategory: 'grade_lesson',
      );
    }
  }

  Future<void> _handleDownload() async {
    final bool isAm = widget.languageCode == 'am';
    if (_isDownloaded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAm ? 'ይህ ቪዲዮ ቀደም ሲል ከመስመር ውጭ ወርዷል!' : 'Video already downloaded offline!',
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.05;
    });

    try {
      final downloaded = await OfflineManager.downloadAndSaveVideo(
        widget.video,
        onProgress: (p, _, __) {
          if (mounted) setState(() => _downloadProgress = p);
        },
      );
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _isDownloaded = true;
        });
        if (widget.onDownloadCompleted != null) {
          widget.onDownloadCompleted!();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAm
                        ? '${downloaded.title} ከመስመር ውጭ በተሳካ ሁኔታ ወርዷል!'
                        : '${downloaded.title} saved successfully for offline viewing!',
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
          _isDownloading = false;
          _isDownloaded = false;
          _downloadProgress = 0.0;
        });
        final rawErr = e.toString().replaceAll('Exception:', '').trim();
        final displayErr = rawErr.isNotEmpty
            ? rawErr
            : (isAm
                ? 'ይህ ቪዲዮ በዳታቤዝ ውስጥ አልተገኘም ወይም ገና አልተጫነም!'
                : 'Video is not available in the database.');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    displayErr,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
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
    final bool isDark = widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';
    final Color subjectColor = _resolveSubjectColor(widget.video.subject);
    final IconData subjectIcon = _resolveSubjectIcon(widget.video.subject);

    final Color cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final String thumbUrl = widget.video.thumbnailUrl;
    final String durationText = widget.video.durationText ?? (isAm ? '18 ደቂቃ' : '18 mins');
    final String unitPartTag = isAm
        ? 'ምዕራፍ ${widget.video.unitNumber} • ክፍል ${widget.video.partNumber}'
        : 'Unit ${widget.video.unitNumber} • Part ${widget.video.partNumber}';

    final String descriptionPreview = (widget.video.description != null && widget.video.description!.isNotEmpty)
        ? widget.video.description!
        : (isAm
            ? '${widget.video.subject} የክፍል ${widget.video.grade} ዩኒት ${widget.video.unitNumber} የተሟላ ማብራሪያ እና የፈተና ጥያቄዎች አሰራር'
            : 'Comprehensive curriculum lesson covering core concepts, exam questions and explanations.');

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18.0),
        border: Border.all(
          color: _isDownloaded
              ? const Color(0xFF10B981).withValues(alpha: 0.5)
              : borderColor,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _navigateToPlayer,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Strict 16:9 Cover Image (100% CLEAN - No tint, no blue overlay, no obstruction!)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: _buildCoverImage(thumbUrl, subjectColor, subjectIcon, isAm),
              ),

              // 2. Metadata, Badges, Title, Description & Action Buttons (Neatly below the image)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Badges Row: Subject, Unit/Part, Duration & Offline Status
                    Row(
                      children: [
                        // Subject & Grade Chip
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: subjectColor.withValues(alpha: isDark ? 0.2 : 0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: subjectColor.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(subjectIcon, color: subjectColor, size: 12),
                              const SizedBox(width: 4),
                              Text(
                                isAm
                                    ? '${widget.video.subject} • ${widget.video.grade}ኛ ክፍል'
                                    : '${widget.video.subject} • Gr ${widget.video.grade}',
                                style: TextStyle(
                                  color: subjectColor,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),

                        // Unit/Part Tag
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: borderColor),
                          ),
                          child: Text(
                            unitPartTag,
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Spacer(),

                        // Duration Pill
                        Text(
                          durationText,
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        // Downloaded Offline badge
                        if (_isDownloaded) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 11),
                                const SizedBox(width: 3),
                                Text(
                                  isAm ? 'ወርዷል' : 'Offline',
                                  style: const TextStyle(
                                    color: Color(0xFF10B981),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 8),

                    // Lesson Title
                    Text(
                      widget.video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                        height: 1.3,
                      ),
                    ),

                    const SizedBox(height: 5),

                    // Description Preview
                    Text(
                      descriptionPreview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: textSecondary,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Bottom Action Row (Download & Continue)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Quick Download Button with Progress
                        InkWell(
                          onTap: _isDownloading ? null : _handleDownload,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: _isDownloaded
                                  ? const Color(0xFF10B981).withValues(alpha: 0.12)
                                  : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9)),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _isDownloaded
                                    ? const Color(0xFF10B981).withValues(alpha: 0.3)
                                    : borderColor,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _isDownloading
                                    ? SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          value: _downloadProgress > 0.05 ? _downloadProgress : null,
                                          color: subjectColor,
                                        ),
                                      )
                                    : Icon(
                                        _isDownloaded ? Icons.check_circle_rounded : Icons.download_rounded,
                                        size: 15,
                                        color: _isDownloaded ? const Color(0xFF10B981) : textColor,
                                      ),
                                const SizedBox(width: 5),
                                Text(
                                  _isDownloading
                                      ? '${(_downloadProgress * 100).toInt()}%'
                                      : (_isDownloaded
                                          ? (isAm ? 'ወርዷል' : 'Downloaded')
                                          : (isAm ? 'አውርድ' : 'Download')),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _isDownloaded ? const Color(0xFF10B981) : textColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Prominent "ቀጥል / Continue" Button
                        ElevatedButton(
                          onPressed: _navigateToPlayer,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: subjectColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isAm ? 'ቀጥል' : 'Continue',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.arrow_forward_rounded, size: 13),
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
      ),
    );
  }

  /// Builds the 16:9 cover image with robust offline fallback space holding
  Widget _buildCoverImage(
    String thumbUrl,
    Color subjectColor,
    IconData subjectIcon,
    bool isAm,
  ) {
    // 1. Check local device file if downloaded
    if (!kIsWeb && thumbUrl.isNotEmpty && (thumbUrl.startsWith('/') || thumbUrl.startsWith('file://'))) {
      final file = File(thumbUrl.replaceFirst('file://', ''));
      if (file.existsSync()) {
        return Image.file(file, fit: BoxFit.cover);
      }
    }

    // 2. Network image from database (Teacher photo / custom cover - 100% pure without tint)
    if (thumbUrl.isNotEmpty && thumbUrl.startsWith('http')) {
      return Image.network(
        thumbUrl,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _buildOfflineHoldSpace(subjectIcon, isAm),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return _buildOfflineHoldSpace(subjectIcon, isAm, isLoading: true);
        },
      );
    }

    // 3. Fallback when thumbUrl is empty
    return _buildOfflineHoldSpace(subjectIcon, isAm);
  }

  /// Holds the exact 16:9 space without shifting, displaying a sleek dark/slate card with offline notice
  Widget _buildOfflineHoldSpace(
    IconData subjectIcon,
    bool isAm, {
    bool isLoading = false,
  }) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF1E293B),
            Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                subjectIcon,
                color: Colors.white70,
                size: 28,
              ),
            ),
            const SizedBox(height: 8),
            if (isLoading)
              Text(
                isAm ? 'ምስል በመጫን ላይ...' : 'Loading image...',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wifi_off_rounded, color: Colors.white70, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      isAm ? 'ምስሉ አልተጫነም (ከመስመር ውጭ)' : 'Image failed to load (Offline)',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
