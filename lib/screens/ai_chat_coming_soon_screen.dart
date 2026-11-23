import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'feedback_report_screen.dart';

/// Interactive AI Chat Assistant Coming Soon Screen
/// Features rich preview of upcoming AI tutor capabilities (24/7 Question Answering,
/// Math & Science Step-by-Step Problem Solver, Exam Tips, and Smart Flashcards).
class AiChatComingSoonScreen extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;

  const AiChatComingSoonScreen({
    super.key,
    this.isDarkMode = false,
    this.languageCode = 'en',
  });

  @override
  State<AiChatComingSoonScreen> createState() => _AiChatComingSoonScreenState();
}

class _AiChatComingSoonScreenState extends State<AiChatComingSoonScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _isNotified = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isLight = !widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';

    final Color bgColor = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        scrolledUnderElevation: 0,
        backgroundColor: cardBg,
        elevation: 0.5,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: isLight ? const Color(0xFF0D2353) : Colors.white,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 8),
            Text(
              isAm ? 'ስማርት AI አስተማሪ (Smart AI)' : 'Smart AI Tutor',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          children: [
            // Hero AI Animated Avatar
            Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ScaleTransition(
                    scale: _pulseAnimation,
                    child: Container(
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFF6366F1).withValues(alpha: 0.35),
                            const Color(0xFF8B5CF6).withValues(alpha: 0.05),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFFEC4899)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF7C3AED).withValues(alpha: 0.45),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.smart_toy_rounded,
                      color: Colors.white,
                      size: 46,
                    ),
                  ),
                  Positioned(
                    bottom: 4,
                    right: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cardBg, width: 2),
                      ),
                      child: Text(
                        isAm ? 'በቅርቡ' : 'SOON',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Coming Soon Badge & Big Headline
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.rocket_launch_rounded, color: Color(0xFF6366F1), size: 16),
                  const SizedBox(width: 6),
                  Text(
                    isAm ? 'በዝግጅት ላይ ያለ ልዩ አገልጋይ' : 'Coming Soon • In Active Development',
                    style: const TextStyle(
                      color: Color(0xFF6366F1),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Text(
              isAm
                  ? 'የተማሪዎች AI ረዳት እና የጥያቄ መመለሻ\nበቅርቡ ይለቀቃል!'
                  : 'Smart AI Study Assistant &\nDoubt Solver Coming Soon!',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: textColor,
                height: 1.3,
                letterSpacing: -0.4,
              ),
            ),

            const SizedBox(height: 10),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                isAm
                    ? 'በማንኛውም ሰዓት ማንኛውንም የ9-12ኛ ክፍል ጥያቄ፣ የሂሳብ እና ፊዚክስ ስሌት ፎቶ በማንሳት ወይም በመጻፍ በቅጽበት መልስ የሚያገኙበት ዘመናዊ AI ስርዓት በዝግጅት ላይ ነው።'
                    : 'Get 24/7 personalized answers, step-by-step math and physics solutions, exam tips, and syllabus guidance tailored specifically to Ethiopian curriculum Grade 9-12.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: subColor,
                  height: 1.5,
                ),
              ),
            ),

            const SizedBox(height: 28),

            // Feature preview cards
            _buildFeaturePreview(
              isLight: isLight,
              cardBg: cardBg,
              textColor: textColor,
              subColor: subColor,
              icon: Icons.chat_bubble_outline_rounded,
              color: const Color(0xFF0284C7),
              title: isAm ? '24/7 የጥያቄዎች ቀጥታ መልስ' : '24/7 Instant Homework Help',
              description: isAm
                  ? 'ከማንኛውም ዩኒት የተቸገሩበትን ጥያቄ ጠይቀው ግልጽ ማብራሪያ ይቀበሉ።'
                  : 'Ask any question across all subjects and get clear explanations in seconds.',
            ),

            const SizedBox(height: 12),

            _buildFeaturePreview(
              isLight: isLight,
              cardBg: cardBg,
              textColor: textColor,
              subColor: subColor,
              icon: Icons.functions_rounded,
              color: const Color(0xFF10B981),
              title: isAm ? 'የሂሳብ እና ሳይንስ ደረጃ በደረጃ ስሌት' : 'Step-by-Step Math & Physics',
              description: isAm
                  ? 'ፎርሙላዎችን እንዴት መተግበር እንደሚቻል በቅደም ተከተል ያስረዳዎታል።'
                  : 'Understand the "why" and "how" behind every formula and derivation.',
            ),

            const SizedBox(height: 12),

            _buildFeaturePreview(
              isLight: isLight,
              cardBg: cardBg,
              textColor: textColor,
              subColor: subColor,
              icon: Icons.menu_book_rounded,
              color: const Color(0xFFF59E0B),
              title: isAm ? 'የፈተና እና የማትሪክ አቋራጭ ዘዴዎች' : 'National Exam & Matric Shortcuts',
              description: isAm
                  ? 'የማትሪክ ፈተና ጥያቄዎችን በፍጥነት የመስሪያ ዘዴዎች እና ጠቃሚ ምክሮች።'
                  : 'Proven tips, time-saving techniques, and mock tests for Matric prep.',
            ),

            const SizedBox(height: 28),

            // Notification / Telegram button
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isLight
                      ? [const Color(0xFFEEF2FF), const Color(0xFFF5F3FF)]
                      : [const Color(0xFF1E1B4B), const Color(0xFF2E1065)],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    isAm ? 'አዲሱ AI ሲለቀቅ መጀመሪያ ማወቅ ይፈልጋሉ?' : 'Want to be the first to try Smart AI?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            setState(() {
                              _isNotified = !_isNotified;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isAm
                                      ? (_isNotified
                                          ? 'እናመሰግናለን! AI ሲለቀቅ ማሳወቂያ ይደርስዎታል።'
                                          : 'ማሳወቂያው ተሰርዟል።')
                                      : (_isNotified
                                          ? 'Awesome! You will be notified as soon as Smart AI launches.'
                                          : 'Notification cancelled.'),
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                backgroundColor: const Color(0xFF4F46E5),
                                behavior: SnackBarBehavior.floating,
                                duration: const Duration(seconds: 3),
                              ),
                            );
                          },
                          icon: Icon(
                            _isNotified ? Icons.check_circle_rounded : Icons.notifications_active_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                          label: Text(
                            _isNotified
                                ? (isAm ? 'ተመዝግበዋል ✓' : 'Subscribed ✓')
                                : (isAm ? 'አሳውቁኝ (Notify Me)' : 'Notify Me'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isNotified ? const Color(0xFF10B981) : const Color(0xFF4F46E5),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => FeedbackReportScreen(
                                isDarkMode: widget.isDarkMode,
                                languageCode: widget.languageCode,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.support_agent_rounded, size: 16, color: Colors.white),
                        label: Text(
                          isAm ? 'ድጋፍ' : 'Support',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0088CC),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildFeaturePreview({
    required bool isLight,
    required Color cardBg,
    required Color textColor,
    required Color subColor,
    required IconData icon,
    required Color color,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: subColor,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
