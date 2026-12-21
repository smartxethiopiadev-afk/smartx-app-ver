import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shared, redesigned page header used by Student Progress, Developer,
/// About, Privacy, Terms, Feedback ... so every page has the same modern
/// look: deep-blue gradient, curved bottom edge, glass back button.
AppBar buildModernAppBar(
  BuildContext context, {
  required String title,
  String? subtitle,
  bool showLiveDot = false,
  bool isLight = true,
  List<Widget>? actions,
}) {
  final List<Color> colors = isLight
      ? const [Color(0xFF0B1F4D), Color(0xFF1D4ED8)]
      : const [Color(0xFF0A1226), Color(0xFF1E3A8A)];

  return AppBar(
    toolbarHeight: 66,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: false,
    automaticallyImplyLeading: false,
    backgroundColor: Colors.transparent,
    foregroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
    ),
    flexibleSpace: Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: colors.last.withValues(alpha: 0.30),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
    ),
    titleSpacing: 0,
    leading: Padding(
      padding: const EdgeInsets.only(left: 12, top: 11, bottom: 11),
      child: Material(
        color: Colors.white.withValues(alpha: 0.16),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => Navigator.of(context).maybePop(),
          child: const Icon(Icons.arrow_back_rounded,
              color: Colors.white, size: 21),
        ),
      ),
    ),
    leadingWidth: 56,
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16.5,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            letterSpacing: -0.2,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Row(
            children: [
              if (showLiveDot) ...[
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFF34D399),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    ),
    actions: actions,
  );
}
