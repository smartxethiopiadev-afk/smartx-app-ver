import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import '../screens/video_lesson_screen.dart';

/// Ethio Concept Center Home Banner Showcase Carousel.
/// Displays all 4 academic achievement banners (All Subjects 95/100, Mathematics A+,
/// History 95/100, Chemistry 95/100) with wide panoramic framing, smooth auto-sliding,
/// and interactive full-screen preview + direct subject deep-linking on tap.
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

  final List<Map<String, dynamic>> _slidesData = [
    {
      'subject': 'Mathematics',
      'scoreBadge': '95/100 • A+',
      'titleEn': 'Ethio Concept Center • Grade 9–12',
      'titleAm': 'ኢትዮ ኮንሴፕት ሴንተር • ከ9–12ኛ ክፍል',
      'descEn': 'Learn • Practice • Excel — Short notes, national exam banks & HD video lessons.',
      'descAm': 'ይማሩ • ይለማመዱ • ይልቁ — አጫጭር ማስታወሻዎች፣ የማትሪክ ጥያቄዎችና የቪዲዮ ትምህርቶች።',
      'primaryColor': const Color(0xFF006837),
      'secondaryColor': const Color(0xFF059669),
      'darkBaseColor': const Color(0xFF062E1B),
      'tagEn': 'ETHIO CONCEPT CENTER',
      'tagAm': 'ኢትዮ ኮንሴፕት ሴንተር',
      'icon': Icons.workspace_premium_rounded,
      'badgeIcon': Icons.school_rounded,
      'imageUrl': 'https://images.unsplash.com/photo-1523240795612-9a054b0db644?q=80&w=1200&auto=format&fit=crop',
    },
    {
      'subject': 'Mathematics',
      'scoreBadge': 'MATH A+',
      'titleEn': 'Mathematics A+ • Dream, Study, Achieve',
      'titleAm': 'ሂሳብ (Mathematics A+) • ፎርሙላዎችና ምሳሌዎች',
      'descEn': 'Step-by-step calculus, algebra, geometry & national matric exam solutions.',
      'descAm': 'ካልኩለስ፣ አልጀብራ፣ ጂኦሜትሪ እና የብሔራዊ ፈተና ጥያቄዎች ከነሙሉ ማብራሪያቸው።',
      'primaryColor': const Color(0xFF1D4ED8),
      'secondaryColor': const Color(0xFF0284C7),
      'darkBaseColor': const Color(0xFF0C1E3E),
      'tagEn': 'MATHEMATICS STREAM',
      'tagAm': 'የሂሳብ ትምህርት ክፍል',
      'icon': Icons.functions_rounded,
      'badgeIcon': Icons.calculate_rounded,
      'imageUrl': 'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?q=80&w=1200&auto=format&fit=crop',
    },
    {
      'subject': 'History',
      'scoreBadge': '95/100',
      'titleEn': 'History 95/100 • Historical Thinking',
      'titleAm': 'ታሪክ (History 95/100) • የኢትዮጵያና የዓለም ታሪክ',
      'descEn': 'Master Ethiopian, African & World History timelines, summaries & model exams.',
      'descAm': 'የኢትዮጵያ፣ የአፍሪካ እና የዓለም ታሪክ ዋና ዋና ነጥቦችና የፈተና ጥያቄዎች።',
      'primaryColor': const Color(0xFFD97706),
      'secondaryColor': const Color(0xFFB45309),
      'darkBaseColor': const Color(0xFF331D06),
      'tagEn': 'HISTORY EXCELLENCE',
      'tagAm': 'የታሪክ ትምህርት ክፍል',
      'icon': Icons.history_edu_rounded,
      'badgeIcon': Icons.museum_rounded,
      'imageUrl': 'https://images.unsplash.com/photo-1461360370896-922624d12aa1?q=80&w=1200&auto=format&fit=crop',
    },
    {
      'subject': 'Chemistry',
      'scoreBadge': '95/100',
      'titleEn': 'Chemistry 95/100 • Quality Lessons',
      'titleAm': 'ኬሚስትሪ (Chemistry 95/100) • ጥራት ያለው ትምህርት',
      'descEn': 'Organic chemistry, atomic structure, reactions & laboratory exam preparation.',
      'descAm': 'ኦርጋኒክ ኬሚስትሪ፣ አቶሚክ መዋቅር እና ኬሚካላዊ ግብረ-መልሶች የተሟላ ማብራሪያ።',
      'primaryColor': const Color(0xFF0D9488),
      'secondaryColor': const Color(0xFF0F766E),
      'darkBaseColor': const Color(0xFF082F2C),
      'tagEn': 'CHEMISTRY MASTERY',
      'tagAm': 'የኬሚስትሪ ትምህርት ክፍል',
      'icon': Icons.science_rounded,
      'badgeIcon': Icons.biotech_rounded,
      'imageUrl': 'https://images.unsplash.com/photo-1532094349884-543bc11b234d?q=80&w=1200&auto=format&fit=crop',
    },
    {
      'subject': 'Biology',
      'scoreBadge': '95/100',
      'titleEn': 'Biology & Natural Science Analysis',
      'titleAm': 'ባዮሎጂ እና ሳይንስ (Natural Science Analysis)',
      'descEn': 'Genetics, human physiology, ecology & national matric examination analysis.',
      'descAm': 'ጀነቲክስ፣ የሰውነት ክፍሎች እና የማትሪክ ሞዴል ፈተናዎች ትንታኔ።',
      'primaryColor': const Color(0xFF15803D),
      'secondaryColor': const Color(0xFF16A34A),
      'darkBaseColor': const Color(0xFF052E16),
      'tagEn': 'NATURAL SCIENCE ANALYSIS',
      'tagAm': 'የተፈጥሮ ሳይንስ ትንታኔ',
      'icon': Icons.biotech_rounded,
      'badgeIcon': Icons.eco_rounded,
      'imageUrl': 'https://images.unsplash.com/photo-1532187863486-abf9dbad1b69?q=80&w=1200&auto=format&fit=crop',
    },
  ];

  void _openBannerPreviewModal(Map<String, dynamic> slide) {
    final bool isEn = widget.languageCode == 'en';
    final String title = isEn ? slide['titleEn'] as String : slide['titleAm'] as String;
    final String desc = isEn ? slide['descEn'] as String : slide['descAm'] as String;
    final String tag = isEn ? slide['tagEn'] as String : slide['tagAm'] as String;
    final String subject = slide['subject'] as String;
    final String scoreBadge = slide['scoreBadge'] as String;
    final Color primaryColor = slide['primaryColor'] as Color;
    final IconData badgeIcon = slide['badgeIcon'] as IconData;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final bool isLight = !widget.isDarkMode;
        final Color sheetBg = isLight ? Colors.white : const Color(0xFF1E293B);
        final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
        final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: subColor.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(badgeIcon, color: primaryColor, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$tag • $scoreBadge',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 13,
                    color: subColor,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => VideoLessonScreen(
                            grade: widget.selectedGrade,
                            subject: subject,
                            unitNumber: 1,
                            unitTitle: 'Unit 1 • $subject',
                            isDarkMode: widget.isDarkMode,
                            languageCode: widget.languageCode,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.play_circle_fill_rounded, size: 20),
                    label: Text(
                      isEn ? 'Continue to $subject Video Parts' : 'ወደ $subject ቪዲዮ ክፍሎች ቀጥል',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isLight = !widget.isDarkMode;

    return Column(
      children: [
        CarouselSlider.builder(
          carouselController: _carouselController,
          itemCount: _slidesData.length,
          options: CarouselOptions(
            height: 152.0,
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
            final slide = _slidesData[index];
            final String title = widget.languageCode == 'en' ? slide['titleEn']! : slide['titleAm']!;
            final String desc = widget.languageCode == 'en' ? slide['descEn']! : slide['descAm']!;
            final String tag = widget.languageCode == 'en' ? slide['tagEn']! : slide['tagAm']!;
            final String scoreBadge = slide['scoreBadge'] as String;
            final Color primaryColor = slide['primaryColor']!;
            final Color secondaryColor = slide['secondaryColor']!;
            final IconData badgeIcon = slide['badgeIcon']!;

            return GestureDetector(
              onTap: () => _openBannerPreviewModal(slide),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 2.0, horizontal: 1.0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18.0),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withValues(alpha: isLight ? 0.20 : 0.35),
                      blurRadius: 16.0,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18.0),
                  child: Stack(
                    children: [
                      // 1. High-Resolution Real Educational Image Background
                      Positioned.fill(
                        child: (slide['imageUrl'] != null &&
                                (slide['imageUrl'] as String).isNotEmpty &&
                                (slide['imageUrl'] as String).startsWith('http'))
                            ? Image.network(
                                slide['imageUrl'] as String,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [primaryColor, secondaryColor, const Color(0xFF0F172A)],
                                    ),
                                  ),
                                ),
                              )
                            : Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [primaryColor, secondaryColor, const Color(0xFF0F172A)],
                                  ),
                                ),
                              ),
                      ),

                      // 2. Multi-layer cinematic gradient overlay for crystal clear text readability
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                const Color(0xFF070C16).withValues(alpha: 0.94),
                                const Color(0xFF070C16).withValues(alpha: 0.78),
                                primaryColor.withValues(alpha: 0.40),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.48, 0.82, 1.0],
                            ),
                          ),
                        ),
                      ),

                      // 3. Subtle ambient glow
                      Positioned(
                        right: 10,
                        top: 0,
                        bottom: 0,
                        child: Container(
                          width: 90,
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              colors: [
                                primaryColor.withValues(alpha: 0.25),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Right Score & Logo Badge
                      Positioned(
                        right: 16,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: 0.14),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.35),
                                    width: 1.5,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Image.asset(
                                  'assets/images/app_logo.png',
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Icon(
                                    badgeIcon,
                                    color: Colors.white,
                                    size: 28,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFACC15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  scoreBadge,
                                  style: const TextStyle(
                                    color: Color(0xFF0F172A),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Content text & badges
                      Positioned(
                        left: 18.0,
                        top: 14.0,
                        bottom: 14.0,
                        right: 88.0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // App Branding Tag Chip
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: primaryColor.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3),
                                width: 0.9,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5.5,
                                  height: 5.5,
                                  decoration: BoxDecoration(
                                    color: primaryColor,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: primaryColor,
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 5.5),
                                Text(
                                  tag,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.0,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6.0),
                          // Title
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.0,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3.5),
                          // Description
                          Text(
                            desc,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 11.0,
                              fontWeight: FontWeight.w500,
                              height: 1.3,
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
          },
        ),
        const SizedBox(height: 8.0),
        // Dots Indicator
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: _slidesData.asMap().entries.map((entry) {
            final bool isSelected = _currentSlideIndex == entry.key;
            return GestureDetector(
              onTap: () => _carouselController.animateToPage(entry.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: isSelected ? 22.0 : 6.0,
                height: 5.5,
                margin: const EdgeInsets.symmetric(horizontal: 3.0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4.0),
                  color: isSelected
                      ? const Color(0xFF0284C7)
                      : (isLight ? const Color(0xFFCBD5E1) : const Color(0xFF475569)),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
