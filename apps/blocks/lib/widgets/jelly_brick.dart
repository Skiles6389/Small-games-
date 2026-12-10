import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Glossy translucent candy-jelly cell. Drawn with a [CustomPainter] (no
/// shaders) so it stays smooth on phones and on web.
class JellyBrick extends StatelessWidget {
  const JellyBrick({
    super.key,
    required this.color,
    this.opacity = 1,
    this.radiusFactor = 0.32,
    this.showHighlight = true,
    this.depth = 1,
  });

  final Color color;
  final double opacity;
  final double radiusFactor;
  final bool showHighlight;

  /// 0 = flat ghost, 1 = normal jelly, >1 = extra juicy for tray/logo.
  final double depth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: JellyBrickPainter(
        color: color,
        opacity: opacity,
        radiusFactor: radiusFactor,
        showHighlight: showHighlight,
        depth: depth,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class JellyBrickPainter extends CustomPainter {
  JellyBrickPainter({
    required this.color,
    this.opacity = 1,
    this.radiusFactor = 0.32,
    this.showHighlight = true,
    this.depth = 1,
  });

  final Color color;
  final double opacity;
  final double radiusFactor;
  final bool showHighlight;
  final double depth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final radius = math.min(w, h) * radiusFactor;
    final rect = Rect.fromLTWH(0, 0, w, h);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // Soft neon outer glow (no MaskFilter — stays fast on phones/web and
    // doesn't hang headless golden captures).
    if (depth > 0.2 && opacity > 0.2) {
      final glowRect = Rect.fromLTWH(
        -w * 0.12,
        -h * 0.08,
        w * 1.24,
        h * 1.24,
      );
      final neonGlow = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: 0.38 * opacity * depth.clamp(0.4, 1.3)),
            color.withValues(alpha: 0.12 * opacity),
            Colors.transparent,
          ],
          stops: const [0.35, 0.65, 1.0],
        ).createShader(glowRect);
      canvas.drawOval(glowRect, neonGlow);

      final shadowRect = Rect.fromLTWH(
        w * 0.08,
        h * 0.78,
        w * 0.84,
        h * 0.28 * depth.clamp(0.5, 1.3),
      );
      final shadow = Paint()
        ..shader = RadialGradient(
          colors: [
            Color.fromRGBO(0, 0, 0, 0.32 * opacity * depth.clamp(0.0, 1.2)),
            Colors.transparent,
          ],
        ).createShader(shadowRect);
      canvas.drawOval(shadowRect, shadow);
    }

    // Translucent body: bright top → richer bottom.
    final top = Color.lerp(Colors.white, color, 0.35)!;
    final mid = color;
    final bottom = Color.lerp(color, const Color(0xFF1A1020), 0.28)!;
    final body = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          top.withValues(alpha: 0.92 * opacity),
          mid.withValues(alpha: 0.88 * opacity),
          bottom.withValues(alpha: 0.95 * opacity),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, body);

    // Soft inner glow (lighter core).
    final glowRect = Rect.fromLTWH(
      w * 0.12,
      h * 0.14,
      w * 0.76,
      h * 0.55,
    );
    final glowR = RRect.fromRectAndRadius(
      glowRect,
      Radius.circular(radius * 0.85),
    );
    final glow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.35),
        radius: 0.95,
        colors: [
          Colors.white.withValues(alpha: 0.42 * opacity * depth.clamp(0.4, 1.2)),
          color.withValues(alpha: 0.08 * opacity),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(glowRect);
    canvas.drawRRect(glowR, glow);

    // Darker jelly rim.
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, math.min(w, h) * 0.07)
      ..color = Color.lerp(color, const Color(0xFF120818), 0.45)!
          .withValues(alpha: 0.55 * opacity);
    canvas.drawRRect(rrect.deflate(rim.strokeWidth * 0.35), rim);

    // Specular highlight blob on top.
    if (showHighlight && opacity > 0.15) {
      final hl = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.85 * opacity),
            Colors.white.withValues(alpha: 0.15 * opacity),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, w, h * 0.55));
      final hlRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.1, w * 0.58, h * 0.28),
        Radius.circular(radius * 0.9),
      );
      canvas.drawRRect(hlRect, hl);

      // Tiny secondary speck.
      canvas.drawCircle(
        Offset(w * 0.72, h * 0.22),
        math.min(w, h) * 0.07,
        Paint()..color = Colors.white.withValues(alpha: 0.55 * opacity),
      );
    }
  }

  @override
  bool shouldRepaint(covariant JellyBrickPainter old) =>
      old.color != color ||
      old.opacity != opacity ||
      old.radiusFactor != radiusFactor ||
      old.showHighlight != showHighlight ||
      old.depth != depth;
}

/// Tiny droplet used in clear-splat bursts.
class JellyDroplet extends StatelessWidget {
  const JellyDroplet({
    super.key,
    required this.color,
    required this.size,
    this.opacity = 1,
  });

  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: JellyBrick(
        color: color,
        opacity: opacity,
        radiusFactor: 0.48,
        depth: 0.7,
      ),
    );
  }
}
