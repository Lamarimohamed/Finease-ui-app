import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

/// Multi-stage animated FinEase Splash Screen featuring:
/// - Expanding concentric teal halo ripples
/// - Spring scale + subtle tilt entrance of the FinEase hexagon emblem
/// - Specular light shimmer sweep across the emblem
/// - Staggered fade + slide-up of the brand wordmark and tagline
/// - Animated loading pulse dots
class SplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const SplashScreen({super.key, required this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entranceCtrl;
  late final AnimationController _shimmerCtrl;
  late final Animation<double> _iconScale;
  late final Animation<double> _iconOpacity;
  late final Animation<double> _iconTilt;
  late final Animation<double> _ripple1;
  late final Animation<double> _ripple2;
  late final Animation<double> _wordmarkOpacity;
  late final Animation<Offset> _wordmarkSlide;
  late final Animation<double> _taglineOpacity;

  @override
  void initState() {
    super.initState();
    _entranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    );
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _iconScale = Tween<double>(begin: 0.45, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.0, 0.52, curve: Curves.easeOutBack),
      ),
    );
    _iconOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
      ),
    );
    _iconTilt = Tween<double>(begin: -0.18, end: 0.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    _ripple1 = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.12, 0.85, curve: Curves.easeOutCubic),
    );
    _ripple2 = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.28, 1.0, curve: Curves.easeOutCubic),
    );

    _wordmarkOpacity = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.38, 0.72, curve: Curves.easeOut),
    );
    _wordmarkSlide = Tween<Offset>(
      begin: const Offset(0, 0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.38, 0.74, curve: Curves.easeOutCubic),
      ),
    );
    _taglineOpacity = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.58, 0.92, curve: Curves.easeOut),
    );

    _entranceCtrl.forward();
    Future.delayed(const Duration(milliseconds: 2100), () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _entranceCtrl.dispose();
    _shimmerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // Soft ambient radial teal glow in the background
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _entranceCtrl,
              builder: (_, _) => CustomPaint(
                painter: _SplashGlowPainter(
                  ripple1: _ripple1.value,
                  ripple2: _ripple2.value,
                ),
              ),
            ),
          ),

          // Centered animated brand emblem + wordmark + tagline
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: Listenable.merge([_entranceCtrl, _shimmerCtrl]),
                  builder: (_, child) {
                    return Opacity(
                      opacity: _iconOpacity.value,
                      child: Transform.scale(
                        scale: _iconScale.value,
                        child: Transform.rotate(
                          angle: _iconTilt.value,
                          child: _ShimmerSweep(
                            progress: _shimmerCtrl.value,
                            child: child!,
                          ),
                        ),
                      ),
                    );
                  },
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.28),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset(
                      'assets/figma/common/app_icon.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                SlideTransition(
                  position: _wordmarkSlide,
                  child: FadeTransition(
                    opacity: _wordmarkOpacity,
                    child: const Text(
                      'FinEase',
                      style: TextStyle(
                        fontFamily: 'Satoshi',
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FadeTransition(
                  opacity: _taglineOpacity,
                  child: Text(
                    context.tr('splash_tagline'),
                    style: AppText.footnoteMedium.copyWith(
                      fontSize: 14,
                      color: AppColors.body,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom animated pulse dots
          Positioned(
            left: 0,
            right: 0,
            bottom: 48,
            child: FadeTransition(
              opacity: _taglineOpacity,
              child: AnimatedBuilder(
                animation: _shimmerCtrl,
                builder: (_, _) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (i) {
                      final phase =
                          (_shimmerCtrl.value * 2 * math.pi) - (i * 0.9);
                      final scale = 0.75 + 0.35 * ((math.sin(phase) + 1) / 2);
                      final alpha = 0.3 + 0.7 * ((math.sin(phase) + 1) / 2);
                      return Container(
                        width: 8 * scale,
                        height: 8 * scale,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary.withValues(alpha: alpha),
                        ),
                      );
                    }),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShimmerSweep extends StatelessWidget {
  final double progress;
  final Widget child;

  const _ShimmerSweep({required this.progress, required this.child});

  @override
  Widget build(BuildContext context) {
    final dx = -1.4 + progress * 2.8;
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment(dx - 0.35, -0.6),
        end: Alignment(dx + 0.35, 0.6),
        colors: [
          Colors.transparent,
          Colors.white.withValues(alpha: 0.34),
          Colors.transparent,
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(bounds),
      child: child,
    );
  }
}

class _SplashGlowPainter extends CustomPainter {
  final double ripple1;
  final double ripple2;

  _SplashGlowPainter({required this.ripple1, required this.ripple2});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 - 34);

    // Subtle soft background halo
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.primary.withValues(alpha: 0.14),
          AppColors.primary.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: 190));
    canvas.drawCircle(center, 190, haloPaint);

    void drawRipple(double t) {
      if (t <= 0 || t >= 1) return;
      final radius = 56 + t * 135;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * (1 - t)
        ..color = AppColors.primary.withValues(alpha: (1 - t) * 0.35);
      canvas.drawCircle(center, radius, paint);
    }

    drawRipple(ripple1);
    drawRipple(ripple2);
  }

  @override
  bool shouldRepaint(covariant _SplashGlowPainter old) =>
      old.ripple1 != ripple1 || old.ripple2 != ripple2;
}
