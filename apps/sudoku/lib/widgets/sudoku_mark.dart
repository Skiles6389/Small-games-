import 'dart:math' as math;

import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// The game's mark: a tiny three by three board with a number in each
/// corner and a raindrop on the lit tile in the middle.
///
/// The app icon is the same picture with rain behind it
/// (tool/make_icons.py draws that one).
class SudokuMark extends StatelessWidget {
  const SudokuMark({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    // The tiles must stand out from the page: in the rainy theme that is
    // the darker of the two panel colors, in the others the lighter.
    final surfaceIsDarker =
        colors.surface.computeLuminance() <
        colors.background.computeLuminance();
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _MarkPainter(
          tile: surfaceIsDarker ? colors.surface : colors.surfaceHigh,
          lit: colors.accent,
          digit: colors.text,
          drop: colors.surface,
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter({
    required this.tile,
    required this.lit,
    required this.digit,
    required this.drop,
  });

  final Color tile;
  final Color lit;
  final Color digit;
  final Color drop;

  static const _digits = {0: '5', 2: '3', 6: '7', 8: '9'};

  @override
  void paint(Canvas canvas, Size size) {
    // Three tiles and two gaps; a gap is a fifth of a tile.
    final side = size.shortestSide / 3.4;
    final gap = side * 0.2;
    final paint = Paint();
    for (var i = 0; i < 9; i++) {
      final rect = Rect.fromLTWH(
        (i % 3) * (side + gap),
        (i ~/ 3) * (side + gap),
        side,
        side,
      );
      paint.color = i == 4 ? lit : tile;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(side * 0.2)),
        paint,
      );
      final text = _digits[i];
      if (i == 4) {
        paint.color = drop;
        canvas.drawPath(raindrop(rect.center, side * 0.62), paint);
      } else if (text != null) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              color: digit,
              fontSize: side * 0.62,
              height: 1,
              fontWeight: FontWeight.w500,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(
          canvas,
          rect.center - Offset(painter.width / 2, painter.height / 2),
        );
        painter.dispose();
      }
    }
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.tile != tile ||
      oldDelegate.lit != lit ||
      oldDelegate.digit != digit ||
      oldDelegate.drop != drop;
}

/// A raindrop [height] tall with its middle at [center]: a circle with a
/// point above it.
Path raindrop(Offset center, double height) {
  final radius = height * 0.34;
  final circle = Offset(center.dx, center.dy + height / 2 - radius);
  final tip = Offset(center.dx, center.dy - height / 2);
  // How far round the circle, from straight up, the sides of the point
  // touch it.
  final reach = math.acos(radius / (circle.dy - tip.dy));
  return Path()
    ..moveTo(tip.dx, tip.dy)
    ..arcTo(
      Rect.fromCircle(center: circle, radius: radius),
      -math.pi / 2 + reach,
      2 * math.pi - 2 * reach,
      false,
    )
    ..close();
}
