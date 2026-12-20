// ignore_for_file: deprecated_member_use
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

// =============================================================================
//  HOME HERO HEADER  (blue curved header + floating banner)
// =============================================================================

/// Smooth, flowing wave used for the bottom edge of the blue home header.
/// [alt] draws a mirrored wave so two layers can be stacked for a
/// premium "layered wave" look.
class HomeWaveClipper extends CustomClipper<Path> {
  final double depth;
  final bool alt;

  const HomeWaveClipper({this.depth = 38, this.alt = false});

  @override
  Path getClip(Size size) {
    final double w = size.width;
    final double h = size.height;
    final double d = depth;
    final Path p = Path();
    p.moveTo(0, 0);
    if (!alt) {
      p.lineTo(0, h - d);
      p.quadraticBezierTo(w * 0.25, h, w * 0.5, h - d * 0.55);
      p.quadraticBezierTo(w * 0.78, h - d * 1.15, w, h - d * 0.30);
    } else {
      p.lineTo(0, h - d * 0.35);
      p.quadraticBezierTo(w * 0.22, h - d * 1.20, w * 0.5, h - d * 0.50);
      p.quadraticBezierTo(w * 0.78, h, w, h - d);
    }
    p.lineTo(w, 0);
    p.close();
    return p;
  }

  @override
  bool shouldReclip(covariant HomeWaveClipper oldClipper) =>
      oldClipper.depth != depth || oldClipper.alt != alt;
}

class _HeroDecorPainter extends CustomPainter {
  const _HeroDecorPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // Soft cyan glow (top right)
    final Offset glowA = Offset(w * 0.95, h * 0.04);
    canvas.drawCircle(
      glowA,
      w * 0.6,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF38BDF8).withValues(alpha: 0.50),
            const Color(0xFF38BDF8).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: glowA, radius: w * 0.6)),
    );

    // Soft violet glow (bottom left)
    final Offset glowB = Offset(w * 0.02, h * 0.78);
    canvas.drawCircle(
      glowB,
      w * 0.5,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF6366F1).withValues(alpha: 0.38),
            const Color(0xFF6366F1).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: glowB, radius: w * 0.5)),
    );

    // Thin concentric rings
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = Colors.white.withValues(alpha: 0.10);
    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(Offset(w * 0.90, h * 0.10), 48.0 * i, ring);
    }

    // Sparkle dots (bottom right, visible on the curve area)
    final Paint dot = Paint()..color = Colors.white.withValues(alpha: 0.22);
    for (int r = 0; r < 4; r++) {
      for (int c = 0; c < 7; c++) {
        canvas.drawCircle(
          Offset(w - 22 - c * 13.0, h - 74 + r * 13.0),
          1.5,
          dot,
        );
      }
    }

    // Tiny 4-point stars
    final Paint star = Paint()..color = Colors.white.withValues(alpha: 0.55);
    void drawStar(Offset c, double s) {
      final Path sp = Path()
        ..moveTo(c.dx, c.dy - s)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s)
        ..close();
      canvas.drawPath(sp, star);
    }

    drawStar(Offset(w * 0.62, h * 0.07), 5);
    drawStar(Offset(w * 0.30, h * 0.90), 4);
    drawStar(Offset(w * 0.93, h * 0.62), 4.5);
  }

  @override
  bool shouldRepaint(covariant _HeroDecorPainter oldDelegate) => false;
}

/// Modern blue curved header. Contains the greeting row and the floating
/// banner (passed in as [banner]). The search bar has been removed.
class HomeHeroHeader extends StatelessWidget {
  final bool isLight;
  final String title;
  final String subtitle;
  final String unlockLabel;
  final VoidCallback onUnlock;
  final Widget banner;

  const HomeHeroHeader({
    super.key,
    required this.isLight,
    required this.title,
    required this.subtitle,
    required this.unlockLabel,
    required this.onUnlock,
    required this.banner,
  });

  @override
  Widget build(BuildContext context) {
    final List<Color> gradient = isLight
        ? const [
            Color(0xFF0D2353), // matches AppBar colour -> seamless join
            Color(0xFF133A9E),
            Color(0xFF1C63DC),
            Color(0xFF2B93F2),
          ]
        : const [
            Color(0xFF0F172A),
            Color(0xFF14285A),
            Color(0xFF1B3B8F),
            Color(0xFF1E55C8),
          ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Back wave layer (lighter, offset) - gives depth
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: -16,
            child: ClipPath(
              clipper: const HomeWaveClipper(depth: 40, alt: true),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF38BDF8).withValues(alpha: 0.55),
                      const Color(0xFF60A5FA).withValues(alpha: 0.35),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),

          // Front wave layer (main)
          ClipPath(
            clipper: const HomeWaveClipper(depth: 40),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: gradient,
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.38, 0.72, 1.0],
                ),
              ),
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: CustomPaint(painter: _HeroDecorPainter()),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildGreetingRow(),
                        const SizedBox(height: 16),
                        banner,
                        const SizedBox(height: 50),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGreetingRow() {
    return Row(
      children: [
        // Logo avatar with glowing ring
        Container(
          width: 52,
          height: 52,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Colors.white, Color(0xFF7DD3FC)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.55),
                blurRadius: 16,
                spreadRadius: 1,
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/images/app_logo_512.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: const Color(0xFF1D4ED8),
                child: const Icon(Icons.school_rounded,
                    color: Colors.white, size: 26),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.3,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.82),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // Golden "Unlock" pill
        GestureDetector(
          onTap: onUnlock,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.7), width: 1.1),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.5),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.workspace_premium_rounded,
                    color: Color(0xFF78350F), size: 16),
                const SizedBox(width: 4),
                Text(
                  unlockLabel,
                  style: const TextStyle(
                    color: Color(0xFF78350F),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
//  PREMIUM GRADE CARD  (every card has its own pattern + gradient)
// =============================================================================

class _CardPatternPainter extends CustomPainter {
  final int variant;
  const _CardPatternPainter(this.variant);

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = Colors.white.withValues(alpha: 0.17);
    final Paint fill = Paint()..color = Colors.white.withValues(alpha: 0.10);
    final Paint dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.24);

    switch (variant % 6) {
      // ---- 0 : concentric rings (Grade 9) --------------------------------
      case 0:
        for (int i = 1; i <= 5; i++) {
          canvas.drawCircle(Offset(w * 0.98, h * 0.98), 30.0 * i, line);
        }
        canvas.drawCircle(Offset(w * 0.06, h * 0.04), 46, fill);
        break;

      // ---- 1 : flowing waves (Grade 10) ----------------------------------
      case 1:
        for (int k = 0; k < 5; k++) {
          final Path p = Path();
          final double base = h * 0.30 + k * 17.0;
          p.moveTo(0, base);
          for (double x = 0; x <= w; x += 5) {
            final double y =
                base + math.sin((x / w) * math.pi * 3 + k * 0.7) * 7.0;
            p.lineTo(x, y);
          }
          canvas.drawPath(p, line);
        }
        canvas.drawCircle(Offset(w * 0.95, h * 0.02), 40, fill);
        break;

      // ---- 2 : dot grid + quarter burst (Grade 11) -----------------------
      case 2:
        for (double x = w * 0.42; x < w; x += 14) {
          for (double y = 10; y < h * 0.62; y += 14) {
            canvas.drawCircle(Offset(x, y), 1.6, dotPaint);
          }
        }
        canvas.drawCircle(Offset(w * 0.02, h * 1.0), 62, fill);
        canvas.drawCircle(Offset(w * 0.02, h * 1.0), 40, fill);
        break;

      // ---- 3 : diamond lattice (Grade 12) --------------------------------
      case 3:
        for (int j = 0; j < 5; j++) {
          for (int i = 0; i < 5; i++) {
            final double cx = w * 0.40 + i * 28.0 + (j.isOdd ? 14.0 : 0.0);
            final double cy = 14.0 + j * 24.0;
            final Path d = Path()
              ..moveTo(cx, cy - 10)
              ..lineTo(cx + 10, cy)
              ..lineTo(cx, cy + 10)
              ..lineTo(cx - 10, cy)
              ..close();
            canvas.drawPath(d, line);
          }
        }
        canvas.drawCircle(Offset(w * 0.04, h * 0.98), 52, fill);
        break;

      // ---- 4 : molecule network (Natural stream) -------------------------
      case 4:
        final List<Offset> nodes = [
          Offset(w * 0.55, h * 0.12),
          Offset(w * 0.82, h * 0.22),
          Offset(w * 0.70, h * 0.42),
          Offset(w * 0.92, h * 0.52),
          Offset(w * 0.46, h * 0.38),
        ];
        for (int i = 0; i < nodes.length - 1; i++) {
          canvas.drawLine(nodes[i], nodes[i + 1], line);
        }
        canvas.drawLine(nodes[0], nodes[4], line);
        canvas.drawLine(nodes[1], nodes[3], line);
        for (final Offset n in nodes) {
          canvas.drawCircle(n, 5, dotPaint);
          canvas.drawCircle(n, 9, line);
        }
        canvas.drawCircle(Offset(w * 0.05, h * 1.0), 48, fill);
        break;

      // ---- 5 : globe lines (Social stream) -------------------------------
      default:
        final Offset c = Offset(w * 0.76, h * 0.30);
        const double r = 50;
        canvas.drawCircle(c, r, line);
        for (final double f in [0.34, 0.68]) {
          canvas.drawOval(
              Rect.fromCenter(center: c, width: r * 2 * f, height: r * 2),
              line);
        }
        for (final double dy in [-0.5, 0.0, 0.5]) {
          final double yy = c.dy + dy * r;
          final double half = math.sqrt(r * r - (dy * r) * (dy * r));
          canvas.drawLine(Offset(c.dx - half, yy), Offset(c.dx + half, yy), line);
        }
        canvas.drawCircle(Offset(w * 0.03, h * 1.0), 50, fill);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _CardPatternPainter oldDelegate) =>
      oldDelegate.variant != variant;
}

class PremiumGradeCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color primaryColor;
  final Color secondaryColor;
  final bool isLight;
  final VoidCallback onTap;

  /// Kept so the old call-sites keep compiling (not shown in the new design).
  final String statusText;
  final String buttonText;
  final double progress;

  final bool isUnlocked;

  /// 0..5 -> selects the decorative pattern of the card.
  final int variant;

  /// Large faded numeral (e.g. "9") shown behind the card content.
  final String? bigLabel;

  /// When set, a small count pill is shown instead of the lock badge.
  final String? badgeText;

  /// Show the lock / unlock badge (ignored when [badgeText] is set).
  final bool showLock;

  const PremiumGradeCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.primaryColor,
    required this.secondaryColor,
    required this.isLight,
    required this.onTap,
    this.statusText = '',
    this.buttonText = '',
    this.progress = 0,
    this.isUnlocked = true,
    this.variant = 0,
    this.bigLabel,
    this.badgeText,
    this.showLock = true,
  });

  @override
  State<PremiumGradeCard> createState() => _PremiumGradeCardState();
}

class _PremiumGradeCardState extends State<PremiumGradeCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final Color top = Color.lerp(
        widget.primaryColor, Colors.white, widget.isLight ? 0.10 : 0.0)!;
    final Color bottom = Color.lerp(
        widget.secondaryColor, Colors.black, widget.isLight ? 0.08 : 0.30)!;
    final String cleanSubtitle = widget.subtitle.replaceAll('\n', ' ');

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              colors: [top, bottom],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.primaryColor
                    .withValues(alpha: widget.isLight ? 0.38 : 0.28),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Stack(
              children: [
                // Unique pattern per card
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CardPatternPainter(widget.variant),
                  ),
                ),

                // Glossy light in the top-left corner
                Positioned(
                  top: -46,
                  left: -36,
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0.30),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),

                // Big faded numeral or watermark icon
                if (widget.bigLabel != null)
                  Positioned(
                    right: 8,
                    top: 34,
                    child: Text(
                      widget.bigLabel!,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 78,
                        height: 1.0,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -4,
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                  )
                else
                  Positioned(
                    right: -6,
                    top: 40,
                    child: Transform.rotate(
                      angle: -0.2,
                      child: Icon(
                        widget.icon,
                        size: 92,
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                    ),
                  ),

                // Content
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Glass icon
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.42),
                                width: 1.1,
                              ),
                            ),
                            child: Icon(widget.icon,
                                color: Colors.white, size: 22),
                          ),
                          // Count pill OR lock / open indicator
                          if (widget.badgeText != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                color: Colors.black.withValues(alpha: 0.20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.32),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                widget.badgeText!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            )
                          else if (widget.showLock)
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.black.withValues(alpha: 0.18),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.30),
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                widget.isUnlocked
                                    ? Icons.lock_open_rounded
                                    : Icons.lock_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                        ],
                      ),
                      const Spacer(),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: -0.5,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Text(
                              cleanSubtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.8,
                                height: 1.25,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.22),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              color: widget.secondaryColor,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
//  SECTION TITLE (small accent bar + title + optional subtitle)
// =============================================================================

class HomeSectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool isLight;
  final Widget? trailing;

  const HomeSectionTitle({
    super.key,
    required this.title,
    required this.isLight,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 5,
          height: subtitle == null ? 22 : 36,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            gradient: const LinearGradient(
              colors: [Color(0xFF38BDF8), Color(0xFF2563EB)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.3,
                  color: isLight ? const Color(0xFF0F172A) : Colors.white,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 1),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isLight
                        ? const Color(0xFF64748B)
                        : const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
