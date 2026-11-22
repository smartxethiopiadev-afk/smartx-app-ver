import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Branded Educational Image Placeholder ("Image Loading Field")
/// Displayed across Grade sections, Subject cards, and Unit video parts
/// whenever the database lacks a thumbnail or during online image loading.
class BrandedImagePlaceholder extends StatelessWidget {
  final String subject;
  final int? grade;
  final int? unitNumber;
  final int? partNumber;
  final double? height;
  final double? width;
  final BorderRadius? borderRadius;
  final bool showPlayIcon;
  final String? customLabel;

  const BrandedImagePlaceholder({
    super.key,
    required this.subject,
    this.grade,
    this.unitNumber,
    this.partNumber,
    this.height,
    this.width,
    this.borderRadius,
    this.showPlayIcon = true,
    this.customLabel,
  });

  Color _getPrimaryColor(String subj) {
    final s = subj.toLowerCase();
    if (s.contains('phys') || s.contains('ፊዚክስ')) return const Color(0xFF0284C7);
    if (s.contains('math') || s.contains('ሒሳብ')) return const Color(0xFF2563EB);
    if (s.contains('chem') || s.contains('ኬሚስትሪ')) return const Color(0xFF10B981);
    if (s.contains('bio') || s.contains('ባዮሎጂ')) return const Color(0xFF059669);
    if (s.contains('eng') || s.contains('እንግሊዝኛ')) return const Color(0xFF8B5CF6);
    if (s.contains('econ') || s.contains('ኢኮኖሚክስ')) return const Color(0xFFEA580C);
    if (s.contains('geo') || s.contains('ጂኦግራፊ')) return const Color(0xFFD97706);
    if (s.contains('hist') || s.contains('ታሪክ')) return const Color(0xFFB45309);
    if (s.contains('it') || s.contains('አይቲ')) return const Color(0xFF4F46E5);
    return const Color(0xFF1E3A8A);
  }

  IconData _getSubjectIcon(String subj) {
    final s = subj.toLowerCase();
    if (s.contains('phys') || s.contains('ፊዚክስ')) return Icons.bolt_rounded;
    if (s.contains('math') || s.contains('ሒሳብ')) return Icons.functions_rounded;
    if (s.contains('chem') || s.contains('ኬሚስትሪ')) return Icons.science_rounded;
    if (s.contains('bio') || s.contains('ባዮሎጂ')) return Icons.biotech_rounded;
    if (s.contains('eng') || s.contains('እንግሊዝኛ')) return Icons.translate_rounded;
    if (s.contains('econ') || s.contains('ኢኮኖሚክስ')) return Icons.trending_up_rounded;
    if (s.contains('geo') || s.contains('ጂኦግራፊ')) return Icons.public_rounded;
    if (s.contains('hist') || s.contains('ታሪክ')) return Icons.account_balance_rounded;
    if (s.contains('it') || s.contains('አይቲ')) return Icons.memory_rounded;
    return Icons.school_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor(subject);
    final iconData = _getSubjectIcon(subject);
    final radius = borderRadius ?? BorderRadius.circular(16);

    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          colors: [
            primaryColor.withValues(alpha: 0.85),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: primaryColor.withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Background subtle watermark icon
          Positioned(
            right: -15,
            bottom: -20,
            child: Opacity(
              opacity: 0.12,
              child: Icon(
                iconData,
                size: 130,
                color: Colors.white,
              ),
            ),
          ),

          // Central content
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top header tag
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(iconData, size: 12, color: Colors.white70),
                          const SizedBox(width: 4),
                          Text(
                            grade != null ? 'G$grade $subject' : subject,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Image Loading Field Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        customLabel ?? 'Image Field',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ),

                // Center: Play Icon or Unit/Part indicator
                Center(
                  child: showPlayIcon
                      ? Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.6),
                              width: 1.5,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.play_arrow_rounded,
                              size: 24,
                              color: Colors.white,
                            ),
                          ),
                        )
                      : Text(
                          unitNumber != null
                              ? 'Unit $unitNumber ${partNumber != null ? '• Part $partNumber' : ''}'
                              : subject,
                          style: GoogleFonts.plusJakartaSans(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),

                // Bottom: Concept Center watermark
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      unitNumber != null ? 'Unit $unitNumber' : 'Ethio Concept',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.white60,
                      ),
                    ),
                    const Text(
                      'Concept Center',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white38,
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
  }
}
