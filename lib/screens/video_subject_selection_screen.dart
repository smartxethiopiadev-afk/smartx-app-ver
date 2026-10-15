import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import 'video_lesson_screen.dart';
import 'video_unit_selection_screen.dart';

class VideoSubjectSelectionScreen extends StatefulWidget {
  final int grade;
  final bool isDarkMode;
  final String languageCode;

  const VideoSubjectSelectionScreen({
    super.key,
    required this.grade,
    required this.isDarkMode,
    required this.languageCode,
  });

  @override
  State<VideoSubjectSelectionScreen> createState() =>
      _VideoSubjectSelectionScreenState();
}

class _VideoSubjectSelectionScreenState
    extends State<VideoSubjectSelectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _getSubjects() {
    final List<Map<String, dynamic>> list = [
      {
        'id': 'Mathematics',
        'enTitle': 'Mathematics',
        'amTitle': 'ሂሳብ (Mathematics)',
        'units': 9,
        'color': const Color(0xFF2563EB),
        'coverUrl': VideoModel.defaultCoverForSubject('Mathematics'),
        'tagline': widget.languageCode == 'am'
            ? 'ካልኩለስ፣ ጂኦሜትሪ፣ አልጀብራ እና የፈተና ጥያቄዎች'
            : 'Calculus, Geometry, Algebra & Exam Solutions',
      },
      {
        'id': 'Physics',
        'enTitle': 'Physics',
        'amTitle': 'ፊዚክስ (Physics)',
        'units': 6,
        'color': const Color(0xFFDC2626),
        'coverUrl': VideoModel.defaultCoverForSubject('Physics'),
        'tagline': widget.languageCode == 'am'
            ? 'ሜካኒክስ፣ ሞገድ፣ ኤሌክትሪሲቲ እና ማግኔቲዝም'
            : 'Mechanics, Waves, Electricity & Magnetism',
      },
      {
        'id': 'Chemistry',
        'enTitle': 'Chemistry',
        'amTitle': 'ኬሚስትሪ (Chemistry)',
        'units': 6,
        'color': const Color(0xFFEA580C),
        'coverUrl': VideoModel.defaultCoverForSubject('Chemistry'),
        'tagline': widget.languageCode == 'am'
            ? 'ኦርጋኒክ፣ አቶሚክ መዋቅር እና ኬሚካላዊ ግብረ-መልሶች'
            : 'Organic, Atomic Structure & Chemical Reactions',
      },
      {
        'id': 'Biology',
        'enTitle': 'Biology',
        'amTitle': 'ስነ-ህይወት (Biology)',
        'units': 6,
        'color': const Color(0xFF16A34A),
        'coverUrl': VideoModel.defaultCoverForSubject('Biology'),
        'tagline': widget.languageCode == 'am'
            ? 'ጄኔቲክስ፣ ህዋስ፣ ፊዚዮሎጂ እና ስነ-ምህዳር'
            : 'Genetics, Cell Biology, Physiology & Ecosystems',
      },
    ];

    if (widget.grade == 9 || widget.grade == 10) {
      list.add({
        'id': 'Civics',
        'enTitle': 'Civics',
        'amTitle': 'የዜግነት ትምህርት (Civics)',
        'units': 5,
        'color': const Color(0xFF0284C7),
        'coverUrl': VideoModel.defaultCoverForSubject('Civics'),
        'tagline': widget.languageCode == 'am'
            ? 'ህገ-መንግስት፣ ዴሞክራሲ እና ስነ-ምግባር'
            : 'Constitution, Democracy & Ethical Values',
      });
    }

    if (widget.grade == 11 || widget.grade == 12) {
      list.add({
        'id': 'Agriculture',
        'enTitle': 'Agriculture',
        'amTitle': 'ግብርና (Agriculture)',
        'units': 6,
        'color': const Color(0xFF059669),
        'coverUrl': VideoModel.defaultCoverForSubject('Agriculture'),
        'tagline': widget.languageCode == 'am'
            ? 'የሰብል ማልማት፣ የአፈር ጥበቃ እና እንስሳት እርባታ'
            : 'Crop Science, Soil Management & Animal Breeding',
      });
      list.add({
        'id': 'Economics',
        'enTitle': 'Economics',
        'amTitle': 'ኢኮኖሚክስ (Economics)',
        'units': 6,
        'color': const Color(0xFFD97706),
        'coverUrl': VideoModel.defaultCoverForSubject('Economics'),
        'tagline': widget.languageCode == 'am'
            ? 'ማይክሮ፣ ማክሮ ኢኮኖሚክስ እና የገበያ ትንታኔ'
            : 'Micro & Macro Economics & Market Analysis',
      });
    }

    list.addAll([
      {
        'id': 'English',
        'enTitle': 'English',
        'amTitle': 'እንግሊዝኛ (English)',
        'units': 8,
        'color': const Color(0xFF7C3AED),
        'coverUrl': VideoModel.defaultCoverForSubject('English'),
        'tagline': widget.languageCode == 'am'
            ? 'ግራመር፣ ንባብ፣ ቃላት እና የብሄራዊ ፈተና ዝግጅት'
            : 'Grammar, Comprehension, Vocabulary & Exam Prep',
      },
      {
        'id': 'Geography',
        'enTitle': 'Geography',
        'amTitle': 'ጂኦግራፊ (Geography)',
        'units': 6,
        'color': const Color(0xFF0D9488),
        'coverUrl': VideoModel.defaultCoverForSubject('Geography'),
        'tagline': widget.languageCode == 'am'
            ? 'የካርታ ጥናት፣ የአየር ንብረት እና የተፈጥሮ ሀብት'
            : 'Map Reading, Climate Systems & Natural Resources',
      },
      {
        'id': 'History',
        'enTitle': 'History',
        'amTitle': 'ታሪክ (History)',
        'units': 6,
        'color': const Color(0xFF9333EA),
        'coverUrl': VideoModel.defaultCoverForSubject('History'),
        'tagline': widget.languageCode == 'am'
            ? 'የኢትዮጵያ፣ የአፍሪካ እና የአለም ታሪክ'
            : 'Ethiopian, African & World History',
      },
      {
        'id': 'ICT',
        'enTitle': 'ICT',
        'amTitle': 'ኢንፎርሜሽን ቴክኖሎጂ (ICT)',
        'units': 5,
        'color': const Color(0xFF0284C7),
        'coverUrl': VideoModel.defaultCoverForSubject('ICT'),
        'tagline': widget.languageCode == 'am'
            ? 'ኮምፒውተር፣ ዳታቤዝ፣ ፕሮግራሚንግ እና ኔትወርክ'
            : 'Computing, Databases, Coding & Networking',
      },
    ]);

    return list;
  }

  void _openSubjectVideos(String subjectId, String displayTitle) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoLessonScreen(
          grade: widget.grade,
          subject: subjectId,
          unitNumber: 1,
          unitTitle: '$displayTitle • All Video Parts',
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
        ),
      ),
    );
  }

  void _openSubjectUnits(String subjectId, Color subjectColor) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoUnitSelectionScreen(
          grade: widget.grade,
          subject: subjectId,
          subjectColor: subjectColor,
          isDarkMode: widget.isDarkMode,
          languageCode: widget.languageCode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isEn = widget.languageCode == 'en';
    final bool isLight = !widget.isDarkMode;

    final Color bgColor =
        isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor =
        isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    final allSubjects = _getSubjects();
    final filteredSubjects = allSubjects.where((sub) {
      final String en = sub['enTitle'].toString().toLowerCase();
      final String am = sub['amTitle'].toString().toLowerCase();
      return en.contains(_searchQuery) || am.contains(_searchQuery);
    }).toList();

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        scrolledUnderElevation: 0,
        backgroundColor: cardBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: isEn ? 'Back' : 'ተመለስ',
        ),
        title: Text(
          isEn
              ? 'Grade ${widget.grade} Video Subjects'
              : 'የ${widget.grade}ኛ ክፍል የቪዲዮ ትምህርቶች',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16.5,
            fontWeight: FontWeight.w900,
            color: textColor,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          children: [
            // Search Input
            Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val.trim().toLowerCase();
                  });
                },
                style: TextStyle(
                  color: textColor,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  hintText: isEn
                      ? 'Search subjects (e.g. Mathematics, Physics)...'
                      : 'የትምህርት አይነት ፈልግ (ለምሳሌ፡ ሂሳብ፣ ፊዚክስ)...',
                  hintStyle: TextStyle(color: subColor, fontSize: 12.5),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: Color(0xFF0284C7),
                    size: 20,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // 16:9 Subject Cover Banner Cards (Pure Cover Thumbnail, Zero Inner Shadow)
            ...filteredSubjects.map((sub) {
              final String subjectId = sub['id'] as String;
              final Color subjectColor = sub['color'] as Color;
              final String title =
                  isEn ? sub['enTitle'] as String : sub['amTitle'] as String;
              final String tagline = sub['tagline'] as String;
              final int unitsCount = sub['units'] as int;
              final String coverUrl = sub['coverUrl'] as String;

              return Container(
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor, width: 1.2),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Sleek Subject Cover Banner (Height reduced by 10%: 16 / 8.1)
                    GestureDetector(
                      onTap: () => _openSubjectVideos(subjectId, title),
                      child: AspectRatio(
                        aspectRatio: 16 / 8.1,
                        child: (coverUrl.isNotEmpty && coverUrl.startsWith('http'))
                            ? Image.network(
                                coverUrl,
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return Container(
                                    color: subjectColor.withValues(alpha: 0.15),
                                    alignment: Alignment.center,
                                    child: const CircularProgressIndicator(strokeWidth: 2.2),
                                  );
                                },
                                errorBuilder: (_, __, ___) => Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [subjectColor, subjectColor.withValues(alpha: 0.82)],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.school_rounded, color: Colors.white, size: 38),
                                      const SizedBox(height: 6),
                                      Text(
                                        title,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [subjectColor, subjectColor.withValues(alpha: 0.82)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.school_rounded, color: Colors.white, size: 38),
                                    const SizedBox(height: 6),
                                    Text(
                                      title,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ),

                    // 2. Clean Subject Footer + Continue Button
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: subjectColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isEn
                                      ? 'Grade ${widget.grade}'
                                      : '${widget.grade}ኛ ክፍል',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: subjectColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isEn
                                      ? '$unitsCount Units • Video Parts'
                                      : '$unitsCount ምዕራፎች • የቪዲዮ ክፍሎች',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF10B981),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            title,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tagline,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: subColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _openSubjectUnits(subjectId, subjectColor),
                                icon: Icon(
                                  Icons.view_list_rounded,
                                  size: 17,
                                  color: textColor,
                                ),
                                label: Text(
                                  isEn ? 'Units' : 'ምዕራፎች',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(color: borderColor),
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
                                  onPressed: () =>
                                      _openSubjectVideos(subjectId, title),
                                  icon: const Icon(
                                    Icons.play_circle_fill_rounded,
                                    size: 19,
                                  ),
                                  label: Text(
                                    isEn ? 'Continue' : 'ቀጥል (Continue)',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: subjectColor,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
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
            }),
          ],
        ),
      ),
    );
  }
}
