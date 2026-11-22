import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:carousel_slider/carousel_slider.dart';
import '../services/banner_cache_service.dart';

/// Ethio Concept Center Home Banner Showcase Carousel.
/// Showcases the official high-resolution academic flyers & banners
/// with zero sample text overlays, high-speed offline caching,
/// smooth auto-sliding, and full-screen pinch-to-zoom interactive preview.
class ImageSliderCarousel extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final int selectedGrade;

  const ImageSliderCarousel({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.selectedGrade = 12,
  });

  @override
  State<ImageSliderCarousel> createState() => _ImageSliderCarouselState();
}

class _ImageSliderCarouselState extends State<ImageSliderCarousel> {
  int _currentSlideIndex = 0;
  final CarouselSliderController _carouselController = CarouselSliderController();

  /// 4 Official Ethio Concept Center Promotional & Academic Banners
  final List<String> _bannerUrls = BannerCacheService.defaultBannerUrls;

  @override
  void initState() {
    super.initState();
    // Pre-cache banners immediately if not already cached
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        BannerCacheService.prefetchAllBanners(context);
      }
    });
  }

  /// Interactive full-screen preview on banner tap
  void _openBannerFullScreen(BuildContext context, int initialIndex) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.90),
      builder: (ctx) {
        int activeIndex = initialIndex;
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final String activeUrl = _bannerUrls[activeIndex];
            final bytes = BannerCacheService.getCachedBytes(activeUrl);
            final filePath = BannerCacheService.getCachedFilePath(activeUrl);

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Interactive Zoomable Image Card
                      Flexible(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: InteractiveViewer(
                            panEnabled: true,
                            minScale: 1.0,
                            maxScale: 3.5,
                            child: bytes != null
                                ? Image.memory(
                                    bytes,
                                    fit: BoxFit.contain,
                                  )
                                : (!kIsWeb && filePath != null && File(filePath).existsSync())
                                    ? Image.file(
                                        File(filePath),
                                        fit: BoxFit.contain,
                                      )
                                    : Image.network(
                                        activeUrl,
                                        fit: BoxFit.contain,
                                        loadingBuilder: (_, child, progress) {
                                          if (progress == null) return child;
                                          return const SizedBox(
                                            height: 240,
                                            child: Center(
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                                color: Colors.white,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Carousel Indicator in Modal
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: _bannerUrls.asMap().entries.map((entry) {
                            final isSelected = activeIndex == entry.key;
                            return GestureDetector(
                              onTap: () {
                                setDialogState(() {
                                  activeIndex = entry.key;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                width: isSelected ? 18 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(4),
                                  color: isSelected ? const Color(0xFF38BDF8) : Colors.white38,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),

                  // Close button
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Builds a cached banner image widget with zero flicker and 100% offline fallback
  Widget _buildBannerCard(String url, int index) {
    final bool isLight = !widget.isDarkMode;
    final bytes = BannerCacheService.getCachedBytes(url);
    final filePath = BannerCacheService.getCachedFilePath(url);

    Widget imageContent;

    if (bytes != null) {
      // 1. Instant RAM Cache
      imageContent = Image.memory(
        bytes,
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
      );
    } else if (!kIsWeb && filePath != null && File(filePath).existsSync()) {
      // 2. Sandboxed Disk Cache (100% offline)
      imageContent = Image.file(
        File(filePath),
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
      );
    } else {
      // 3. Network Image with graceful Shimmer & auto-cache trigger
      imageContent = Image.network(
        url,
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
            child: Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                      : null,
                  color: const Color(0xFF0284C7),
                ),
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: isLight ? const Color(0xFF0D2353) : const Color(0xFF0F172A),
            child: const Center(
              child: Icon(
                Icons.image_not_supported_rounded,
                color: Colors.white54,
                size: 32,
              ),
            ),
          );
        },
      );
    }

    return GestureDetector(
      onTap: () => _openBannerFullScreen(context, index),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 1.0, vertical: 0.0),
        decoration: BoxDecoration(
          color: isLight ? Colors.white : const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(16.0),
          border: Border.all(
            color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isLight
                  ? const Color(0xFF0D2353).withValues(alpha: 0.10)
                  : Colors.black.withValues(alpha: 0.50),
              blurRadius: 10.0,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16.0),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(child: imageContent),

                // Elegant slide counter badge on top-right (e.g. 1 / 13)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${index + 1} / ${_bannerUrls.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Offline status badge if currently loaded from cache
                if (BannerCacheService.isCached(url))
                  Positioned(
                    bottom: 8,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.bolt_rounded, size: 11, color: Color(0xFF38BDF8)),
                          SizedBox(width: 3),
                          Text(
                            'FAST CACHE',
                            style: TextStyle(
                              fontSize: 8.5,
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isLight = !widget.isDarkMode;

    return ValueListenableBuilder<int>(
      valueListenable: BannerCacheService.cacheUpdateNotifier,
      builder: (context, _, __) {
        return Column(
          children: [
            CarouselSlider.builder(
              carouselController: _carouselController,
              itemCount: _bannerUrls.length,
              options: CarouselOptions(
                aspectRatio: 16 / 9, // Exact 16:9 banner ratio with nothing cropped
                autoPlay: true,
                autoPlayInterval: const Duration(seconds: 5),
                autoPlayAnimationDuration: const Duration(milliseconds: 700),
                autoPlayCurve: Curves.easeInOutCubic,
                enlargeCenterPage: false,
                viewportFraction: 1.0,
                onPageChanged: (index, reason) {
                  setState(() {
                    _currentSlideIndex = index;
                  });
                },
              ),
              itemBuilder: (context, index, realIndex) {
                return _buildBannerCard(_bannerUrls[index], index);
              },
            ),
            const SizedBox(height: 8.0),
            // Modern Pill Indicator Dots with horizontal scroll support for all 13 banners
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: _bannerUrls.asMap().entries.map((entry) {
                  final bool isSelected = _currentSlideIndex == entry.key;
                  return GestureDetector(
                    onTap: () => _carouselController.animateToPage(entry.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      width: isSelected ? 18.0 : 5.0,
                      height: 4.5,
                      margin: const EdgeInsets.symmetric(horizontal: 2.0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4.0),
                        color: isSelected
                            ? (widget.isDarkMode ? const Color(0xFF38BDF8) : const Color(0xFF0284C7))
                            : (isLight
                                ? const Color(0xFFCBD5E1)
                                : const Color(0xFF475569)),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: (widget.isDarkMode ? const Color(0xFF38BDF8) : const Color(0xFF0284C7))
                                      .withValues(alpha: 0.45),
                                  blurRadius: 5,
                                  offset: const Offset(0, 1),
                                ),
                              ]
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        );
      },
    );
  }
}
