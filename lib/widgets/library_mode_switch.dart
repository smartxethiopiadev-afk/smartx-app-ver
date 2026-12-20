import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Full-width sliding switch for Library: "Q&A Quizzes" | "Short Notes".
/// The coloured thumb glides under the selected side and both halves
/// always share the whole row, so nothing is squeezed or left empty.
class LibraryModeSwitch extends StatelessWidget {
  final String mode; // 'qa' or 'notes'
  final bool isLight;
  final bool isAmharic;
  final ValueChanged<String> onChanged;

  const LibraryModeSwitch({
    super.key,
    required this.mode,
    required this.isLight,
    required this.isAmharic,
    required this.onChanged,
  });

  static const Color _blue1 = Color(0xFF2563EB);
  static const Color _blue2 = Color(0xFF1E40AF);
  static const Color _green1 = Color(0xFF10B981);
  static const Color _green2 = Color(0xFF047857);

  @override
  Widget build(BuildContext context) {
    final bool isQa = mode == 'qa';
    final Color track =
        isLight ? const Color(0xFFE8EEF7) : const Color(0xFF1E293B);
    final Color trackBorder =
        isLight ? const Color(0xFFD5DEEB) : const Color(0xFF334155);
    final Color idle =
        isLight ? const Color(0xFF475569) : const Color(0xFFCBD5E1);

    Widget half({
      required String value,
      required IconData icon,
      required String label,
      required Color accent,
    }) {
      final bool sel = mode == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: sel,
          label: label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(value),
            child: SizedBox(
              height: double.infinity,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      scale: sel ? 1.1 : 1.0,
                      duration: const Duration(milliseconds: 220),
                      child: Icon(icon, size: 18, color: sel ? Colors.white : accent),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: sel ? Colors.white : idle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: trackBorder),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: isQa ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1.0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isQa
                        ? const [_blue1, _blue2]
                        : const [_green1, _green2],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: (isQa ? _blue1 : _green1).withValues(alpha: 0.45),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              half(
                value: 'qa',
                icon: Icons.quiz_rounded,
                label: isAmharic ? 'ጥያቄ እና መልስ' : 'Q&A Quizzes',
                accent: _blue1,
              ),
              half(
                value: 'notes',
                icon: Icons.menu_book_rounded,
                label: isAmharic ? 'አጭር ማስታወሻ' : 'Short Notes',
                accent: _green1,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
