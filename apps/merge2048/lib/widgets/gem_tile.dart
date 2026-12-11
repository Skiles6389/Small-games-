import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/gem_merge.dart';
import 'gem_palette.dart';

/// A faceted gemstone tile with a readable value.
class GemTile extends StatelessWidget {
  const GemTile({
    super.key,
    required this.value,
    this.size = 64,
    this.pop = 0,
    this.opacity = 1,
  });

  final int value;
  final double size;
  final double pop;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final style = GemPalette.styleFor(value);
    final scale = 1.0 + 0.18 * pop;
    final fontSize = size * (value >= 1000 ? 0.28 : value >= 100 ? 0.34 : 0.42);

    return Opacity(
      opacity: opacity,
      child: Transform.scale(
        scale: scale,
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _GemPainter(style: style),
            child: Center(
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: GemMerge.display(
                  fontSize: fontSize,
                  weight: FontWeight.w700,
                  color: style.numberColor,
                  letterSpacing: 0.5,
                  shadows: [
                    Shadow(
                      color: style.shade.withValues(alpha: 0.35),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GemPainter extends CustomPainter {
  _GemPainter({required this.style});

  final GemStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width, size.height) * 0.14;
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(r),
    );

    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [style.highlight, style.base, style.shade],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(rect, fill);

    // Facet lines.
    final facet = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(size.width * 0.12, size.height * 0.22)
      ..lineTo(size.width * 0.5, size.height * 0.08)
      ..lineTo(size.width * 0.88, size.height * 0.22)
      ..lineTo(size.width * 0.72, size.height * 0.55)
      ..lineTo(size.width * 0.28, size.height * 0.55)
      ..close();
    canvas.save();
    canvas.clipRRect(rect);
    canvas.drawPath(path, facet);

    final gloss = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.center,
        colors: [
          Colors.white.withValues(alpha: 0.45),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height * 0.45),
        Radius.circular(r),
      ),
      gloss,
    );
    canvas.restore();

    final border = Paint()
      ..color = style.shade.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(rect.deflate(0.75), border);

    // Soft gold rim for rarer gems.
    if (style.name == 'Diamond' || style.name == 'Crown jewel') {
      final gold = Paint()
        ..color = GemMerge.gold.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawRRect(rect.deflate(2), gold);
    }
  }

  @override
  bool shouldRepaint(covariant _GemPainter oldDelegate) =>
      oldDelegate.style != style;
}
