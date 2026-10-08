import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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
  State<VideoSubjectSelectionScreen> createState() => _VideoSubjectSelectionScreenState();
}

class _VideoSubjectSelectionScreenState extends State<VideoSubjectSelectionScreen> {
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
        'amTitle': 'ሂሳብ',
        'units': 9,
        'color': const Color(0xFF2563EB),
        'icon': Icons.calculate_rounded,
        'tagline': widget.languageCode == 'am' ? 'ካልኩለስ፣ ጂኦሜትሪ እና አልጀብራ' : 'Calculus, Geometry & Algebra',
      },
      {
        'id': 'Physics',
        'enTitle': 'Physics',
        'amTitle': 'ፊዚክስ',
        'units': 6,
        'color': const Color(0xFFDC2626),
        'icon': Icons.bolt_rounded,
        'tagline': widget.languageCode == 'am' ? 'ሜካኒክስ፣ ሞገድ እና ኤሌክትሪሲቲ' : 'Mechanics, Waves & Electricity',
      },
      {
        'id': 'Chemistry',
        'enTitle': 'Chemistry',
        'amTitle': 'ኬሚስትሪ',
        'units': 6,
        'color': const Color(0xFFEA580C),
        'icon': Icons.science_rounded,
        'tagline': widget.languageCode == 'am' ? 'ኦርጋኒክ እና አቶሚክ ኬሚስትሪ' : 'Organic & Atomic Chemistry',
      },
      {
        'id': 'Biology',
        'enTitle': 'Biology',
        'amTitle': 'ስነ-ህይወት',
        'units': 6,
        'color': const Color(0xFF16A34A),
        'icon': Icons.eco_rounded,
        'tagline': widget.languageCode == 'am' ? 'ጄኔቲክስ፣ ህዋስ እና የስነ-ምህዳር ትምህርት' : 'Genetics, Cells & Ecosystems',
      },
    ];

    if (widget.grade == 9 || widget.grade == 10) {
      list.add({
        'id': 'Civics',
        'enTitle': 'Civics',
        'amTitle': 'የዜግነት ትምህርት',
        'units': 5,
        'color': const Color(0xFF0284C7),
        'icon': Icons.gavel_rounded,
        'tagline': widget.languageCode == 'am' ? 'ህገ-መንግስት እና ዴሞክራሲ' : 'Constitution & Democracy',
      });
    }

    if (widget.grade == 11 || widget.grade == 12) {
      list.add({
        'id': 'Agriculture',
        'enTitle': 'Agriculture',
        'amTitle': 'ግብርና',
        'units': 6,
        'color': const Color(0xFF059669),
        'icon': Icons.agriculture_rounded,
        'tagline': widget.languageCode == 'am' ? 'የሰብል ማልማት እና እንስሳት እርባታ' : 'Crop Science & Animal Breeding',
      });
      list.add({
        'id': 'Economics',
        'enTitle': 'Economics',
        'amTitle': 'ኢኮኖሚክስ',
        'units': 6,
        'color': const Color(0xFFD97706),
        'icon': Icons.trending_up_rounded,
        'tagline': widget.languageCode == 'am' ? 'ማይክሮ እና ማክሮ ኢኮኖሚክስ' : 'Micro & Macro Economics',
      });
    }

    list.addAll([
      {
        'id': 'English',
        'enTitle': 'English',
        'amTitle': 'እንግሊዝኛ',
        'units': 8,
        'color': const Color(0xFF7C3AED),
        'icon': Icons.translate_rounded,
        'tagline': widget.languageCode == 'am' ? 'ግራመር፣ ድርሰት እና ንባብ' : 'Grammar, Essay & Reading',
      },
      {
        'id': 'Geography',
        'enTitle': 'Geography',
        'amTitle': 'ጂኦግራፊ',
        'units': 6,
        'color': const Color(0xFF0D9488),
        'icon': Icons.public_rounded,
        'tagline': widget.languageCode == 'am' ? 'የካርታ ጥናት እና ተፈጥሮ' : 'Map Reading & Earth Systems',
      },
      {
        'id': 'History',
        'enTitle': 'History',
        'amTitle': 'ታሪክ',
        'units': 6,
        'color': const Color(0xFF9333EA),
        'icon': Icons.history_edu_rounded,
        'tagline': widget.languageCode == 'am' ? 'የኢትዮጵያ እና የአለም ታሪክ' : 'Ethiopian & World History',
      },
      {
        'id': 'ICT',
        'enTitle': 'ICT',
        'amTitle': 'ኢንፎርሜሽን ቴክኖሎጂ',
        'units': 5,
        'color': const Color(0xFF0284C7),
        'icon': Icons.computer_rounded,
        'tagline': widget.languageCode == 'am' ? 'ኮምፒውተር፣ ፕሮግራሚንግ እና ኔትወርክ' : 'Computing, Coding & Networks',
      },
    ]);

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final bool isEn = widget.languageCode == 'en';
    final bool isLight = !widget.isDarkMode;

    final Color bgColor = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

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
        elevation: 0.5,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: isEn ? 'Back' : 'ተመለስ',
        ),
        title: Text(
          isEn ? 'Grade ${widget.grade} Video Academy' : 'የ${widget.grade}ኛ ክፍል ቪዲዮ አካዳሚ',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: textColor,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            // Hero Banner Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isLight
                      ? [const Color(0xFF0D2353), const Color(0xFF1E3A8A)]
                      : [const Color(0xFF1E293B), const Color(0xFF0F172A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0D2353).withValues(alpha: isLight ? 0.25 : 0.5),
                    blurRadius: 16,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.5)),
                        ),
                        child: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF38BDF8), size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEn ? 'Grade ${widget.grade} Video Masterclass' : 'የ${widget.grade}ኛ ክፍል የቪዲዮ ትምህርቶች',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isEn
                                  ? 'Interactive HD videos, formula breakdown & exam prep'
                                  : 'በጥራት የተቀረጹ የቪዲዮ ገለጻዎች እና የፈተና አሰራር ስልቶች',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Search Input
                  Container(
                    decoration: BoxDecoration(
                      color: isLight ? Colors.white : const Color(0xFF334155),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) {
                        setState(() {
                          _searchQuery = val.trim().toLowerCase();
                        });
                      },
                      style: TextStyle(color: textColor, fontSize: 13.5, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: isEn ? 'Search subjects (e.g. Physics, Math)...' : 'ትምህርት ፈልግ (ለምሳሌ፡ ፊዚክስ፣ ሂሳብ)...',
                        hintStyle: TextStyle(color: subColor, fontSize: 12.5),
                        prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF0284C7), size: 20),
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
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Section Label
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isEn ? 'Available Subjects' : 'የሚሰጡ የትምህርት አይነቶች',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${filteredSubjects.length} ${isEn ? 'Subjects' : 'ትምህርቶች'}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0284C7),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Subject Cards
            ...filteredSubjects.map((sub) {
              final Color subjectColor = sub['color'] as Color;
              final IconData subjectIcon = sub['icon'] as IconData;
              final String title = isEn ? sub['enTitle'] : sub['amTitle'];
              final String tagline = sub['tagline'] as String;
              final int unitsCount = sub['units'] as int;

              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: subjectColor.withValues(alpha: isLight ? 0.06 : 0.15),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => VideoUnitSelectionScreen(
                            grade: widget.grade,
                            subject: sub['id'] ?? title,
                            subjectColor: subjectColor,
                            isDarkMode: widget.isDarkMode,
                            languageCode: widget.languageCode,
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  subjectColor,
                                  subjectColor.withValues(alpha: 0.8),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: subjectColor.withValues(alpha: 0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Icon(subjectIcon, color: Colors.white, size: 26),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        title,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                          color: textColor,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: subjectColor.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        isEn ? '$unitsCount Units' : '$unitsCount ዩኒቶች',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                          color: subjectColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  tagline,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: subColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF334155),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.arrow_forward_ios_rounded, color: subColor, size: 14),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
