import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Sleek Animated Login Banner for Home Screen.
/// Matches the clean horizontal architecture of `HowToStartBanner`
/// enhanced with smooth gradient glow, subtle shimmer sweep, and interactive motion.
class AnimatedLoginBanner extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final bool isLoggedIn;
  final bool hasUnlockedPackages;
  final String userName;
  final VoidCallback onPressed;

  const AnimatedLoginBanner({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    required this.onPressed,
    this.isLoggedIn = false,
    this.hasUnlockedPackages = false,
    this.userName = '',
  });

  @override
  State<AnimatedLoginBanner> createState() => _AnimatedLoginBannerState();
}

class _AnimatedLoginBannerState extends State<AnimatedLoginBanner>
    with TickerProviderStateMixin {
  late final AnimationController _shimmerController;
  late final AnimationController _pulseController;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final bool isLight = !widget.isDarkMode;

    final String titleText;
    final String subtitleText;
    final String buttonText;

    if (widget.isLoggedIn && widget.hasUnlockedPackages) {
      titleText = isAm ? 'የተረጋገጠ መለያ' : 'Account Verified';
      subtitleText = widget.userName.isNotEmpty
          ? (isAm ? '${widget.userName} • ፓኬጆችዎ ክፍት ናቸው' : '${widget.userName} • Packages unlocked')
          : (isAm ? 'መለያዎ ንቁ ነው • ፈቃድ ያድሱ' : 'Your learning access is active');
      buttonText = isAm ? 'መለያ' : 'Account';
    } else if (widget.isLoggedIn) {
      titleText = isAm ? 'መለያ ይግቡ / ያረጋግጡ' : 'Login & Verify Access';
      subtitleText = isAm
          ? 'የክፍያ ፈቃድዎን ያረጋግጡና ሙሉ ይዘቶችን ይክፈቱ'
          : 'Verify your upgrade & unlock all units';
      buttonText = isAm ? 'ይግቡ' : 'Login';
    } else {
      titleText = isAm ? 'ወደ መለያዎ ይግቡ (Login)' : 'Login to Your Account';
      subtitleText = isAm
          ? 'ቀድመው ተመዝግበዋል? በስልክ ቁጥርዎ ይግቡ'
          : 'Already have an account? Sign in to sync progress';
      buttonText = isAm ? 'ይግቡ' : 'Login';
    }

    final Color textColor = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subTextColor =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    const Color primaryIndigo = Color(0xFF2563EB);
    const Color accentCyan = Color(0xFF0EA5E9);
    const Color accentViolet = Color(0xFF6366F1);

    return AnimatedScale(
      scale: _isPressed ? 0.975 : 1.0,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      child: AnimatedBuilder(
        animation: Listenable.merge([_shimmerController, _pulseController]),
        builder: (context, child) {
          final double pulse = _pulseController.value;
          final double shimmer = _shimmerController.value;
          final double glowAlpha = isLight
              ? (0.10 + 0.08 * math.sin(pulse * math.pi))
              : (0.24 + 0.12 * math.sin(pulse * math.pi));

          return Container(
            margin: const EdgeInsets.symmetric(vertical: 4.0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.0),
              gradient: LinearGradient(
                colors: [
                  primaryIndigo.withValues(alpha: 0.45 + 0.35 * pulse),
                  accentCyan.withValues(alpha: 0.55),
                  accentViolet.withValues(alpha: 0.45 + 0.35 * (1 - pulse)),
                ],
                begin: Alignment(-1.0 + 2.0 * shimmer, -1.0),
                end: Alignment(1.0 + 2.0 * shimmer, 1.0),
              ),
              boxShadow: [
                BoxShadow(
                  color: primaryIndigo.withValues(alpha: glowAlpha),
                  blurRadius: 14 + 4 * pulse,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            padding: const EdgeInsets.all(1.5),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14.5),
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isLight
                            ? [Colors.white, const Color(0xFFF8FAFF)]
                            : [const Color(0xFF1E293B), const Color(0xFF172033)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTapDown: (_) => setState(() => _isPressed = true),
                        onTapCancel: () => setState(() => _isPressed = false),
                        onTapUp: (_) => setState(() => _isPressed = false),
                        onTap: widget.onPressed,
                        borderRadius: BorderRadius.circular(14.5),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14.0,
                            vertical: 12.5,
                          ),
                          child: Row(
                            children: [
                              Transform.scale(
                                scale: 1.0 + 0.04 * math.sin(pulse * math.pi),
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [primaryIndigo, accentViolet],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: primaryIndigo.withValues(
                                          alpha: 0.25 + 0.15 * pulse,
                                        ),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Center(
                                    child: Icon(
                                      widget.hasUnlockedPackages
                                          ? Icons.verified_user_rounded
                                          : Icons.login_rounded,
                                      color: Colors.white,
                                      size: 22,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      titleText,
                                      style: isAm
                                          ? GoogleFonts.notoSansEthiopic(
                                              color: textColor,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
                                            )
                                          : GoogleFonts.plusJakartaSans(
                                              color: textColor,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.2,
                                            ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      subtitleText,
                                      style: isAm
                                          ? GoogleFonts.notoSansEthiopic(
                                              color: subTextColor,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                            )
                                          : GoogleFonts.plusJakartaSans(
                                              color: subTextColor,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                            ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [primaryIndigo, accentCyan],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: [
                                    BoxShadow(
                                      color: primaryIndigo.withValues(alpha: 0.28),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      buttonText,
                                      style: isAm
                                          ? GoogleFonts.notoSansEthiopic(
                                              color: Colors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                            )
                                          : GoogleFonts.plusJakartaSans(
                                              color: Colors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                    ),
                                    const SizedBox(width: 4),
                                    Transform.translate(
                                      offset: Offset(2.0 * pulse, 0),
                                      child: const Icon(
                                        Icons.arrow_forward_rounded,
                                        color: Colors.white,
                                        size: 13.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: FractionalTranslation(
                        translation: Offset(-1.5 + 3.0 * shimmer, 0),
                        child: Transform.rotate(
                          angle: 0.25,
                          child: Container(
                            width: 60,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0.0),
                                  (isLight ? primaryIndigo : Colors.white)
                                      .withValues(alpha: isLight ? 0.04 : 0.06),
                                  Colors.white.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
