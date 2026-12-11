import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'gem_merge.dart';

/// Soft velvet vignette with a faint warm wood grain wash.
class VelvetBackdrop extends StatelessWidget {
  const VelvetBackdrop({super.key});

  static Widget create(BuildContext context) => const VelvetBackdrop();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: CustomPaint(
        painter: _VelvetPainter(),
        child: SizedBox.expand(),
      ),
    );
  }
}

class _VelvetPainter extends CustomPainter {
  const _VelvetPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final base = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF241610),
          GemMerge.background,
          Color(0xFF120A08),
        ],
        stops: [0.0, 0.45, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, base);

    // Warm side glow — like light on a jewelry case lid.
    final glow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.2, -0.55),
        radius: 1.1,
        colors: [
          GemMerge.gold.withValues(alpha: 0.12),
          GemMerge.velvet.withValues(alpha: 0.08),
          Colors.transparent,
        ],
        stops: const [0.0, 0.35, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, glow);

    // Subtle grain lines.
    final grain = Paint()
      ..color = const Color(0x14C9A227)
      ..strokeWidth = 1;
    final rng = math.Random(7);
    for (var i = 0; i < 28; i++) {
      final y = size.height * (0.08 + rng.nextDouble() * 0.84);
      final wobble = (rng.nextDouble() - 0.5) * 8;
      canvas.drawLine(
        Offset(0, y + wobble),
        Offset(size.width, y - wobble),
        grain,
      );
    }

    // Edge vignette.
    final vignette = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.95,
        colors: [
          Colors.transparent,
          Colors.black.withValues(alpha: 0.45),
        ],
        stops: const [0.55, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, vignette);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
