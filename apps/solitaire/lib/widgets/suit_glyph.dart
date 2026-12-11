import 'package:material_ui/material_ui.dart';

import '../engine/card.dart';
import '../theme/vintage_casino.dart';

/// Classic French playing-card suit pip, drawn from real DejaVu Sans Bold
/// glyph outlines (not a geometric approximation).
class SuitGlyph extends StatelessWidget {
  const SuitGlyph({
    super.key,
    required this.suit,
    required this.size,
    this.color,
  });

  final Suit suit;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final paintColor = color ??
        (suit.isRed ? VintageCasino.suitRed : VintageCasino.suitBlack);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SuitPainter(suit: suit, color: paintColor),
      ),
    );
  }
}

class _SuitPainter extends CustomPainter {
  const _SuitPainter({required this.suit, required this.color});

  final Suit suit;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(SuitPaths.pathFor(suit, size), paint);
  }

  @override
  bool shouldRepaint(covariant _SuitPainter oldDelegate) =>
      oldDelegate.suit != suit || oldDelegate.color != color;
}

/// Unit paths for the four suits, scaled into [size]×[size].
///
/// Outlines extracted from DejaVu Sans Bold U+2660–U+2663, normalized to a
/// 0–100 box — pointed spade with flared stem, three-lobed club, etc.
abstract final class SuitPaths {
  static Path pathFor(Suit suit, Size size) {
    final path = switch (suit) {
      Suit.spades => _spade(),
      Suit.hearts => _heart(),
      Suit.diamonds => _diamond(),
      Suit.clubs => _club(),
    };
    final m = Matrix4.diagonal3Values(
      size.width / 100,
      size.height / 100,
      1,
    );
    return path.transform(m.storage);
  }

  static Path _spade() {
    final p = Path();
    p.moveTo(50.19, 4.0);
    p.quadraticBezierTo(57.47, 14.3, 74.18, 31.32);
    p.quadraticBezierTo(92.52, 48.46, 92.98, 51.97);
    p.quadraticBezierTo(96.0, 57.21, 96.0, 62.15);
    p.lineTo(96.0, 64.61);
    p.quadraticBezierTo(96.0, 74.91, 83.47, 80.83);
    p.quadraticBezierTo(79.36, 82.19, 74.41, 82.19);
    p.quadraticBezierTo(62.5, 82.19, 55.15, 68.56);
    p.lineTo(51.9, 68.56);
    p.lineTo(51.9, 69.3);
    p.quadraticBezierTo(51.9, 86.75, 58.32, 96.0);
    p.lineTo(41.68, 96.0);
    p.lineTo(41.68, 95.63);
    p.quadraticBezierTo(48.26, 86.32, 48.26, 68.75);
    p.lineTo(48.03, 68.56);
    p.lineTo(45.09, 68.56);
    p.lineTo(41.45, 73.99);
    p.quadraticBezierTo(34.87, 82.19, 25.05, 82.19);
    p.quadraticBezierTo(10.58, 82.19, 4.7, 69.3);
    p.lineTo(4.0, 64.8);
    p.lineTo(4.0, 61.96);
    p.quadraticBezierTo(4.0, 50.68, 18.47, 38.16);
    p.quadraticBezierTo(42.84, 14.36, 49.73, 4.18);
    p.lineTo(49.96, 4.0);
    p.close();
    return p;
  }

  static Path _heart() {
    final p = Path();
    p.moveTo(27.11, 4.0);
    p.quadraticBezierTo(39.79, 4.0, 47.03, 18.49);
    p.quadraticBezierTo(49.66, 24.23, 49.78, 27.25);
    p.lineTo(49.97, 27.25);
    p.quadraticBezierTo(52.15, 17.26, 57.9, 10.66);
    p.quadraticBezierTo(64.65, 4.0, 73.08, 4.0);
    p.quadraticBezierTo(86.13, 4.0, 94.0, 17.81);
    p.quadraticBezierTo(96.0, 22.93, 96.0, 27.43);
    p.quadraticBezierTo(96.0, 42.85, 83.01, 56.84);
    p.lineTo(49.97, 96.0);
    p.lineTo(49.59, 96.0);
    p.lineTo(14.49, 53.51);
    p.quadraticBezierTo(4.0, 40.87, 4.0, 27.43);
    p.quadraticBezierTo(4.0, 14.42, 16.43, 6.77);
    p.quadraticBezierTo(21.68, 4.0, 27.11, 4.0);
    p.close();
    return p;
  }

  static Path _diamond() {
    final p = Path();
    p.moveTo(50.08, 4.0);
    p.lineTo(90.46, 44.27);
    p.quadraticBezierTo(96.0, 49.51, 96.0, 50.31);
    p.lineTo(50.08, 96.0);
    p.quadraticBezierTo(49.12, 95.51, 4.0, 50.31);
    p.quadraticBezierTo(4.0, 49.45, 12.91, 40.94);
    p.close();
    return p;
  }

  static Path _club() {
    final p = Path();
    p.moveTo(50.1, 4.0);
    p.quadraticBezierTo(64.38, 4.0, 71.12, 18.0);
    p.quadraticBezierTo(71.98, 21.2, 72.18, 24.66);
    p.quadraticBezierTo(72.18, 31.87, 64.18, 41.74);
    p.lineTo(60.17, 45.44);
    p.lineTo(60.37, 45.44);
    p.quadraticBezierTo(65.31, 43.71, 70.92, 43.71);
    p.lineTo(72.18, 43.71);
    p.quadraticBezierTo(88.06, 43.71, 94.47, 56.17);
    p.quadraticBezierTo(96.0, 60.24, 96.0, 63.94);
    p.quadraticBezierTo(96.0, 76.58, 82.06, 82.99);
    p.quadraticBezierTo(79.39, 83.73, 74.65, 84.1);
    p.quadraticBezierTo(58.51, 84.1, 51.77, 67.2);
    p.lineTo(51.57, 67.2);
    p.lineTo(51.57, 67.76);
    p.quadraticBezierTo(51.57, 88.91, 57.04, 95.63);
    p.lineTo(57.04, 96.0);
    p.lineTo(43.16, 96.0);
    p.lineTo(42.76, 95.63);
    p.quadraticBezierTo(48.43, 87.74, 48.43, 67.2);
    p.lineTo(48.43, 67.02);
    p.lineTo(48.23, 67.02);
    p.quadraticBezierTo(41.56, 84.1, 25.22, 84.1);
    p.quadraticBezierTo(12.47, 84.1, 5.67, 71.71);
    p.quadraticBezierTo(4.0, 67.51, 4.0, 63.94);
    p.quadraticBezierTo(4.0, 49.57, 20.41, 44.45);
    p.quadraticBezierTo(24.82, 43.71, 28.22, 43.71);
    p.lineTo(28.82, 43.71);
    p.quadraticBezierTo(34.56, 43.71, 39.76, 45.44);
    p.lineTo(39.96, 45.44);
    p.lineTo(39.96, 45.25);
    p.quadraticBezierTo(34.36, 40.87, 32.42, 36.62);
    p.quadraticBezierTo(28.42, 29.84, 28.42, 24.84);
    p.lineTo(28.42, 23.98);
    p.quadraticBezierTo(28.42, 11.58, 42.76, 5.17);
    p.quadraticBezierTo(47.5, 4.0, 50.1, 4.0);
    p.close();
    return p;
  }
}
