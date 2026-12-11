import 'package:material_ui/material_ui.dart';

import '../engine/card.dart';
import '../theme/vintage_casino.dart';

/// Ivory face or ornate burgundy back.
class PlayingCardView extends StatelessWidget {
  const PlayingCardView({
    super.key,
    required this.card,
    required this.width,
    this.highlighted = false,
    this.selected = false,
    this.dimmed = false,
  });

  final PlayingCard card;
  final double width;
  final bool highlighted;
  final bool selected;
  final bool dimmed;

  double get height => width * 1.4;

  @override
  Widget build(BuildContext context) {
    final child = card.faceUp
        ? _Face(card: card, width: width, height: height)
        : _Back(width: width, height: height);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: dimmed ? 0.45 : 1,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 160),
        scale: selected ? 1.04 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(width * 0.08),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: selected ? 0.45 : 0.28),
                blurRadius: selected ? 14 : 8,
                offset: Offset(0, selected ? 6 : 3),
              ),
              if (highlighted)
                BoxShadow(
                  color: VintageCasino.gold.withValues(alpha: 0.85),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({required this.card, required this.width, required this.height});

  final PlayingCard card;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final color = card.isRed ? VintageCasino.suitRed : VintageCasino.suitBlack;
    final indexSize = width * 0.28;
    final suitSize = width * 0.42;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.08),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [VintageCasino.ivory, Color(0xFFEEE4D2)],
        ),
        border: Border.all(color: VintageCasino.ivoryEdge, width: 1),
      ),
      child: Stack(
        children: [
          Positioned(
            left: width * 0.06,
            top: height * 0.04,
            child: _Corner(card: card, color: color, size: indexSize),
          ),
          Positioned(
            right: width * 0.06,
            bottom: height * 0.04,
            child: Transform.rotate(
              angle: 3.14159,
              child: _Corner(card: card, color: color, size: indexSize),
            ),
          ),
          Center(
            child: Text(
              card.suit.symbol,
              style: TextStyle(
                fontSize: suitSize,
                color: color,
                height: 1,
                fontFamily: VintageCasino.displayFont,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Corner extends StatelessWidget {
  const _Corner({required this.card, required this.color, required this.size});

  final PlayingCard card;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          card.rank.label,
          style: TextStyle(
            fontFamily: VintageCasino.displayFont,
            fontSize: size,
            fontWeight: FontWeight.w700,
            color: color,
            height: 1,
          ),
        ),
        Text(
          card.suit.symbol,
          style: TextStyle(
            fontSize: size * 0.85,
            color: color,
            height: 1,
          ),
        ),
      ],
    );
  }
}

class _Back extends StatelessWidget {
  const _Back({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final radius = width * 0.08;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [VintageCasino.burgundy, VintageCasino.burgundyDeep],
        ),
        border: Border.all(color: VintageCasino.gold, width: width * 0.045),
      ),
      child: Padding(
        padding: EdgeInsets.all(width * 0.1),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius * 0.6),
            border: Border.all(
              color: VintageCasino.goldSoft.withValues(alpha: 0.85),
              width: 1.2,
            ),
          ),
          child: CustomPaint(painter: _OrnateBackPainter()),
        ),
      ),
    );
  }
}

class _OrnateBackPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = VintageCasino.gold.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.drawCircle(Offset(cx, cy), size.shortestSide * 0.22, paint);
    canvas.drawCircle(Offset(cx, cy), size.shortestSide * 0.34, paint);
    final diamond = Path()
      ..moveTo(cx, cy - size.height * 0.28)
      ..lineTo(cx + size.width * 0.22, cy)
      ..lineTo(cx, cy + size.height * 0.28)
      ..lineTo(cx - size.width * 0.22, cy)
      ..close();
    canvas.drawPath(diamond, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Empty pile outline on the felt.
class EmptyPileSlot extends StatelessWidget {
  const EmptyPileSlot({
    super.key,
    required this.width,
    this.label,
    this.highlighted = false,
  });

  final double width;
  final String? label;
  final bool highlighted;

  double get height => width * 1.4;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.08),
        border: Border.all(
          color: highlighted
              ? VintageCasino.gold
              : VintageCasino.gold.withValues(alpha: 0.35),
          width: highlighted ? 2 : 1.2,
        ),
        color: Colors.black.withValues(alpha: 0.12),
      ),
      child: label == null
          ? null
          : Text(
              label!,
              style: VintageCasino.display(
                fontSize: width * 0.28,
                color: VintageCasino.gold.withValues(alpha: 0.55),
                letterSpacing: 0.5,
              ),
            ),
    );
  }
}
