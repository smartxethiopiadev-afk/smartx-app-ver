import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Screen displayed when tapping the AI Tutor Chat icon.
/// Highlights upcoming AI-powered features for Ethiopian students.
class AiTutorComingSoonScreen extends StatelessWidget {
  final bool isDarkMode;
  final String languageCode;

  const AiTutorComingSoonScreen({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
  });

  Future<void> _launchTelegram(BuildContext context) async {
    final bool isAm = languageCode == 'am';
    final String msg = Uri.encodeComponent(
      isAm
          ? 'ሰላም Ethio Concept Center AI Team! የ AI Tutor አዲስ ፊቸር መቼ እንደሚለቀቅ ለማወቅ እና የቅድመ-ሙከራ (Early Beta) ተሳታፊ ለመሆን ፈልጌ ነው።'
          : 'Hello Ethio Concept Center Team! I would like to join the Early Access Beta for AI Tutor.',
    );
    final Uri telegramUri = Uri.parse('https://t.me/SmartX_Discussion?text=$msg');
    try {
      if (await canLaunchUrl(telegramUri)) {
        await launchUrl(telegramUri, mode: LaunchMode.externalApplication);
      } else {
        final Uri fallback = Uri.parse('https://t.me/SmartX_Discussion');
        await launchUrl(fallback, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAm
                  ? 'ቴሌግራም መክፈት አልተቻለም። እባክዎ @SmartX_Discussion ን ይጎብኙ'
                  : 'Could not open Telegram. Please visit @SmartX_Discussion',
            ),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = languageCode == 'am';
    final bool isLight = !isDarkMode;

    final Color bgColor = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color cardBg = isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);

    final List<Map<String, dynamic>> upcomingFeatures = [
      {
        'icon': Icons.psychology_rounded,
        'color': const Color(0xFF6366F1),
        'title': isAm ? '24/7 የኢትዮጵያ ስርአተ-ትምህርት አስተማሪ' : '24/7 Curriculum AI Tutor',
        'desc': isAm
            ? 'ከ9ኛ - 12ኛ ክፍል ማናቸውንም ርዕሰ ጉዳዮች፣ ፎርሙላዎች እና ፅንሰ-ሃሳቦች በቀላል አማርኛ እና እንግሊዝኛ ያስረዳል።'
            : 'Explains complex Grade 9-12 topics, concepts, and formulas step-by-step.',
      },
      {
        'icon': Icons.calculate_rounded,
        'color': const Color(0xFF0EA5E9),
        'title': isAm ? 'ደረጃ በደረጃ የፈተና ጥያቄዎች አፈታት' : 'Step-by-Step Question Solver',
        'desc': isAm
            ? 'የማትሪክ እና ሞዴል ፈተና ጥያቄዎችን ፎቶ በማንሳት ወይም በመጻፍ አሰራራቸውን በዝርዝር ማግኘት ይችላሉ።'
            : 'Snap or type any exam question to receive instant hints and fully worked solutions.',
      },
      {
        'icon': Icons.offline_bolt_rounded,
        'color': const Color(0xFF10B981),
        'title': isAm ? 'ከመስመር ውጭ (Offline AI) ሞዴል ድጋፍ' : 'Offline AI Support',
        'desc': isAm
            ? 'ኢንተርኔት በሌለበት ጊዜም የሚሰራ የታመቀ የሞባይል AI እውቀት ሞዴል ይካተታል።'
            : 'Local on-device lightweight AI assistance without needing an active data plan.',
      },
      {
        'icon': Icons.mic_rounded,
        'color': const Color(0xFFF59E0B),
        'title': isAm ? 'የድምፅ ንግግር እና ማብራሪያ (Voice AI)' : 'Voice & Audio Explanations',
        'desc': isAm
            ? 'ጥያቄዎን በድምፅ በመጠየቅ ማብራሪያውንም በአማርኛ እና እንግሊዝኛ ድምፅ መስማት ይችላሉ።'
            : 'Ask questions with your voice and listen to crystal-clear audio lessons.',
      },
    ];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0.5,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: isAm ? 'ተመለስ' : 'Back',
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.auto_awesome,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              isAm ? 'SmartX AI ረዳት' : 'SmartX AI Tutor',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Top futuristic badge & glow
            Center(
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFF06B6D4)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF6366F1).withValues(alpha: 0.35),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Icons.smart_toy_rounded,
                    size: 48,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Coming Soon Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.4),
                  width: 1.2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF6366F1),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isAm ? 'በቅርቡ ይጠብቁ (COMING SOON)' : 'COMING SOON • UNDER ACTIVE DEVELOPMENT',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF6366F1),
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Main Title
            Text(
              isAm
                  ? 'የኢትዮጵያ ተማሪዎች የ AI መማሪያ ስርዓት'
                  : 'SmartX AI Student Assistant',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: textColor,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 10),

            // Subtitle
            Text(
              isAm
                  ? 'በቀጣዩ ዝመና (Next Update) የሚለቀቅ! ለኢትዮጵያ አዲሱ ስርአተ-ትምህርት የተዘጋጀ ብልህ AI ረዳት ተማሪዎችን 24/7 በፅንሰ-ሃሳብ፣ በጥያቄ አሰራር እና በማስታወሻ ዝግጅት የሚያግዝ።'
                  : 'A dedicated AI learning assistant fine-tuned for the Ethiopian national curriculum. Get instant answers, conceptual explanations, and exam guidance 24/7.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: subColor,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 28),

            // Feature Highlights list
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                isAm ? 'የ AI ረዳቱ ዋና ዋና አገልግሎቶች' : 'What SmartX AI Will Do For You:',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),
            const SizedBox(height: 14),

            ...upcomingFeatures.map((feat) {
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isLight ? 0.03 : 0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: (feat['color'] as Color).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        feat['icon'] as IconData,
                        color: feat['color'] as Color,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            feat['title'] as String,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            feat['desc'] as String,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: subColor,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),

            const SizedBox(height: 20),

            // Action: Notify me / Join Telegram
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isLight
                      ? [const Color(0xFFEFF6FF), const Color(0xFFEEF2FF)]
                      : [const Color(0xFF1E293B), const Color(0xFF1E1B4B)],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.notifications_active_rounded,
                          color: Color(0xFF6366F1), size: 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isAm
                              ? 'ሲለቀቅ የመጀመሪያው ተጠቃሚ ይሁኑ!'
                              : 'Be the first to access SmartX AI!',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isAm
                                      ? 'እናመሰግናለን! የ AI ስርአቱ ሲለቀቅ ማሳወቂያ ይደርስዎታል።'
                                      : 'Thank you! You are now subscribed to AI updates.',
                                ),
                                backgroundColor: const Color(0xFF10B981),
                                duration: const Duration(seconds: 3),
                              ),
                            );
                          },
                          icon: const Icon(Icons.check_circle_outline, size: 18),
                          label: Text(
                            isAm ? 'አሳውቀኝ (Notify Me)' : 'Notify Me',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4F46E5),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: () => _launchTelegram(context),
                        icon: const Icon(Icons.send_rounded, size: 16),
                        label: Text(
                          isAm ? 'ቴሌግራም' : 'Telegram',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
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
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
