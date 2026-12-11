import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'vintage_casino.dart';

/// Deep green felt with a soft vignette and a faint woven texture.
class FeltBackdrop extends StatelessWidget {
  const FeltBackdrop({super.key});

  /// For `CalmThemeOption.backdrop`.
  static Widget create(BuildContext context) => const FeltBackdrop();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.15),
                radius: 1.15,
                colors: [
                  VintageCasino.feltHighlight,
                  VintageCasino.felt,
                  VintageCasino.feltDeep,
                ],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
          ),
          CustomPaint(painter: _FeltTexturePainter(), child: SizedBox.expand()),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 1.05,
                colors: [
                  Color(0x00000000),
                  Color(0x66000000),
                ],
                stops: [0.55, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeltTexturePainter extends CustomPainter {
  const _FeltTexturePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x14FFFFFF)
      ..strokeWidth = 1;
    final rng = math.Random(42);
    for (var i = 0; i < 140; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final len = 4.0 + rng.nextDouble() * 10;
      final angle = rng.nextDouble() * math.pi;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + math.cos(angle) * len, y + math.sin(angle) * len),
        paint,
      );
    }
    final dark = Paint()
      ..color = const Color(0x10000000)
      ..strokeWidth = 1;
    for (var i = 0; i < 90; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      canvas.drawCircle(Offset(x, y), 0.8 + rng.nextDouble(), dark);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
