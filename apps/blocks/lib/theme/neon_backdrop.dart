import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'neon_arcade.dart';

/// Subtle synthwave sun + faint circuit grid behind Block Drop pages.
///
/// Kept dim so board cells and jelly blocks stay readable.
class NeonArcadeBackdrop extends StatelessWidget {
  const NeonArcadeBackdrop({super.key});

  /// For `CalmThemeOption.backdrop`.
  static Widget create(BuildContext context) => const NeonArcadeBackdrop();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: CustomPaint(
        painter: _NeonArcadePainter(),
        child: SizedBox.expand(),
      ),
    );
  }
}

class _NeonArcadePainter extends CustomPainter {
  const _NeonArcadePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final bg = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF14081F),
          NeonArcade.background,
          Color(0xFF07040E),
        ],
        stops: [0.0, 0.45, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bg);

    // Faint perspective grid under the horizon.
    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = NeonArcade.violet.withValues(alpha: 0.07);
    final horizon = size.height * 0.42;
    for (var i = 0; i < 12; i++) {
      final t = i / 11;
      final y = horizon + (size.height - horizon) * math.pow(t, 1.6);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    final vanishing = Offset(size.width * 0.5, horizon - 8);
    for (var i = -8; i <= 8; i++) {
      final x = size.width * 0.5 + i * size.width * 0.12;
      canvas.drawLine(Offset(x, size.height), vanishing, gridPaint);
    }

    // Soft synthwave sun (upper third).
    final sunCenter = Offset(size.width * 0.5, size.height * 0.22);
    final sunR = size.width * 0.28;
    final sunGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          NeonArcade.hotPink.withValues(alpha: 0.16),
          NeonArcade.orange.withValues(alpha: 0.07),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: sunCenter, radius: sunR * 1.55));
    canvas.drawCircle(sunCenter, sunR * 1.55, sunGlow);

    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: sunCenter, radius: sunR)),
    );
    final sunBody = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.25),
        colors: [
          const Color(0xFFFFB0DC).withValues(alpha: 0.2),
          NeonArcade.hotPink.withValues(alpha: 0.12),
          NeonArcade.orange.withValues(alpha: 0.05),
        ],
      ).createShader(Rect.fromCircle(center: sunCenter, radius: sunR));
    canvas.drawCircle(sunCenter, sunR, sunBody);
    // Stripe cutouts.
    final cut = Paint()..color = NeonArcade.background.withValues(alpha: 0.85);
    for (var i = 0; i < 7; i++) {
      final y = sunCenter.dy + sunR * 0.08 + i * (sunR * 0.17);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(sunCenter.dx, y),
          width: sunR * 2.2,
          height: 2.8 + i * 0.55,
        ),
        cut,
      );
    }
    canvas.restore();

    // Magenta horizon glow.
    final lineY = sunCenter.dy + sunR * 0.55;
    final linePaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.transparent,
          NeonArcade.hotPink.withValues(alpha: 0.32),
          NeonArcade.electricBlue.withValues(alpha: 0.18),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, lineY - 2, size.width, 4));
    canvas.drawRect(Rect.fromLTWH(0, lineY - 1.5, size.width, 3), linePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
