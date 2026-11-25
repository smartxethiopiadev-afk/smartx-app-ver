import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:carousel_slider/carousel_slider.dart';
import '../services/cache_services.dart';

/// Home Banner Showcase Carousel.
/// Loads academic flyers & banners dynamically from Supabase via BannerCacheService,
/// with high-speed offline caching, smooth auto-sliding, and pinch-to-zoom preview.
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

  List<String> _bannerUrls = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBanners();
  }

  Future<void> _loadBanners() async {
    final urls = await BannerCacheService.fetchBannerUrls();
    if (!mounted) return;
    setState(() {
      _bannerUrls = urls;
      _isLoading = false;
    });
    if (urls.isNotEmpty && mounted) {
      BannerCacheService.prefetchAllBanners(context);
    }
  }

  /// Interactive full-screen preview on banner tap
  void _openBannerFullScreen(BuildContext context, int initialIndex) {
    if (_bannerUrls.isEmpty) return;
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.90),
      builder: (ctx) {
        int activeIndex = initialIndex.clamp(0, _bannerUrls.length - 1);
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
                      Flexible(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: InteractiveViewer(
                            panEnabled: true,
                            minScale: 1.0,
                            maxScale: 3.5,
                            child: bytes != null
                                ? Image.memory(bytes, fit: BoxFit.contain)
                                : (!kIsWeb && filePath != null && File(filePath).existsSync())
                                    ? Image.file(File(filePath), fit: BoxFit.contain)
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
      imageContent = Image.memory(
        bytes,
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
      );
    } else if (!kIsWeb && filePath != null && File(filePath).existsSync()) {
      imageContent = Image.file(
        File(filePath),
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
      );
    } else {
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
                    child: Text(
                      '${index + 1} / ${_bannerUrls.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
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

  Widget _buildEmptyOrAssetShowcase(bool isLight) {
    final bool isAm = widget.languageCode == 'am';
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0D2353).withValues(alpha: isLight ? 0.12 : 0.45),
            blurRadius: 12.0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.0),
        child: AspectRatio(
          aspectRatio: 16 / 8.5,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/grade12_bg.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF0D2353), Color(0xFF1D4ED8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF091638).withValues(alpha: 0.88),
                      const Color(0xFF0D2353).withValues(alpha: 0.60),
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'assets/images/app_logo_512.png',
                        width: 58,
                        height: 58,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAm ? 'የ9–12ኛ ክፍል የጥናት ማዕከል' : 'Grade 9–12 Learning Hub',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            isAm
                                ? 'ቪዲዮ ትምህርቶች፣ አጫጭር ማስታወሻዎች እና የ12ኛ ክፍል መግቢያ ፈተናዎች'
                                : 'Video lessons, short notes & Grade 12 Entrance Exam prep',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (_isLoading) ...[
                            const SizedBox(height: 8),
                            const LinearProgressIndicator(
                              minHeight: 2,
                              color: Color(0xFF38BDF8),
                              backgroundColor: Colors.white24,
                            ),
                          ],
                        ],
                      ),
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

  @override
  Widget build(BuildContext context) {
    final bool isLight = !widget.isDarkMode;

    if (_bannerUrls.isEmpty) {
      return _buildEmptyOrAssetShowcase(isLight);
    }

    return ValueListenableBuilder<int>(
      valueListenable: BannerCacheService.cacheUpdateNotifier,
      builder: (context, _, __) {
        return Column(
          children: [
            CarouselSlider.builder(
              carouselController: _carouselController,
              itemCount: _bannerUrls.length,
              options: CarouselOptions(
                aspectRatio: 16 / 9,
                autoPlay: _bannerUrls.length > 1,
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
            if (_bannerUrls.length > 1) ...[
              const SizedBox(height: 8.0),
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
          ],
        );
      },
    );
  }
}
