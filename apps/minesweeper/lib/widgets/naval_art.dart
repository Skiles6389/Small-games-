import 'dart:math' as math;

import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// The sea colors, worked out from the player's color theme so the board
/// always matches the rest of the game.
@immutable
class NavalPalette {
  const NavalPalette({
    required this.abyss,
    required this.deepWater,
    required this.shallowWater,
    required this.line,
    required this.frame,
    required this.sonar,
    required this.text,
    required this.hull,
    required this.deck,
    required this.mine,
    required this.mineSpike,
    required this.buoy,
    required this.pennant,
    required this.danger,
    required this.ember,
  });

  factory NavalPalette.of(CalmColors c) => NavalPalette(
    abyss: Color.lerp(c.background, Colors.black, 0.25)!,
    deepWater: Color.lerp(c.surface, c.surfaceHigh, 0.8)!,
    shallowWater: Color.alphaBlend(
      c.accent.withValues(alpha: 0.22),
      Color.lerp(c.surfaceHigh, c.boxLine, 0.35)!,
    ),
    line: c.gridLine,
    frame: c.boxLine,
    sonar: c.accent,
    text: c.text,
    hull: Color.lerp(c.text, c.boxLine, 0.25)!,
    deck: Color.lerp(c.textMuted, c.boxLine, 0.35)!,
    mine: Color.lerp(c.background, Colors.black, 0.35)!,
    mineSpike: c.textMuted,
    buoy: c.error,
    pennant: const Color(0xFFE8C36A),
    danger: c.error,
    ember: const Color(0xFFF2A65A),
  );

  /// The gaps between tiles of deep water.
  final Color abyss;

  /// Water nobody has swept yet.
  final Color deepWater;

  /// Cleared water.
  final Color shallowWater;
  final Color line;
  final Color frame;

  /// Sonar rings and pings.
  final Color sonar;
  final Color text;
  final Color hull;
  final Color deck;
  final Color mine;
  final Color mineSpike;
  final Color buoy;
  final Color pennant;
  final Color danger;
  final Color ember;

  /// The color of a sonar number. Each number has its own, and they stay
  /// readable on cleared water; the digit itself carries the meaning, so
  /// nothing depends on telling the colors apart.
  Color number(int n) => switch (n) {
    1 => sonar,
    2 => const Color(0xFFA8DC8F),
    3 => pennant,
    4 => const Color(0xFFF0A07A),
    5 => const Color(0xFFE59AD8),
    6 => const Color(0xFF8CC4F2),
    7 => text,
    _ => const Color(0xFFC3CAD8),
  };
}

/// Draws the game's pieces. Everything is simple shapes made here: there
/// are no image files.
class NavalArt {
  const NavalArt._();

  /// The ship from above, bow up, filling [rect] (one cell wide, three
  /// long). [damage] runs from 0 (afloat) to 1 (wrecked).
  static void paintShip(
    Canvas canvas,
    Rect rect,
    NavalPalette p, {
    double damage = 0,
  }) {
    final w = rect.width;
    final h = rect.height;
    final cx = rect.center.dx;
    final half = w * 0.33;
    final top = rect.top + h * 0.035;
    final bottom = rect.bottom - h * 0.035;

    Path hullPath(double inset) {
      final hw = half - inset;
      final t = top + inset * 1.6;
      final b = bottom - inset;
      return Path()
        ..moveTo(cx, t)
        ..cubicTo(
          cx + hw * 0.55,
          t + h * 0.07,
          cx + hw,
          t + h * 0.17,
          cx + hw,
          t + h * 0.30,
        )
        ..lineTo(cx + hw, b - h * 0.10)
        ..cubicTo(cx + hw, b - h * 0.02, cx + hw * 0.6, b, cx, b)
        ..cubicTo(
          cx - hw * 0.6,
          b,
          cx - hw,
          b - h * 0.02,
          cx - hw,
          b - h * 0.10,
        )
        ..lineTo(cx - hw, t + h * 0.30)
        ..cubicTo(cx - hw, t + h * 0.17, cx - hw * 0.55, t + h * 0.07, cx, t)
        ..close();
    }

    Color worn(Color c) => Color.lerp(c, p.mine, damage * 0.72)!;
    final hull = Paint()..color = worn(p.hull);
    final deck = Paint()..color = worn(p.deck);
    final dark = Paint()..color = worn(Color.lerp(p.deck, p.mine, 0.55)!);
    final light = Paint()..color = worn(p.text);

    void drawHalf(Rect clip, Offset shift, double turn) {
      canvas.save();
      canvas.clipRect(clip);
      canvas.translate(cx + shift.dx, rect.center.dy + shift.dy);
      canvas.rotate(turn);
      canvas.translate(-cx, -rect.center.dy);
      // A soft shadow on the water under the hull.
      canvas.drawPath(
        hullPath(-w * 0.03),
        Paint()..color = Colors.black.withValues(alpha: 0.28 * (1 - damage)),
      );
      canvas.drawPath(hullPath(0), hull);
      canvas.drawPath(hullPath(w * 0.075), deck);

      // Fore and aft gun turrets.
      for (final (y, direction) in [(0.27, -1.0), (0.76, 1.0)]) {
        final c = Offset(cx, rect.top + h * y);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: c + Offset(0, direction * w * 0.14),
              width: w * 0.07,
              height: w * 0.26,
            ),
            Radius.circular(w * 0.03),
          ),
          dark,
        );
        canvas.drawCircle(c, w * 0.125, dark);
        canvas.drawCircle(c, w * 0.06, deck);
      }
      // The bridge, with a mast light.
      final bridge = Rect.fromCenter(
        center: Offset(cx, rect.top + h * 0.5),
        width: w * 0.36,
        height: h * 0.19,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bridge, Radius.circular(w * 0.07)),
        dark,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          bridge.deflate(w * 0.07),
          Radius.circular(w * 0.04),
        ),
        light,
      );
      canvas.drawCircle(
        bridge.center,
        w * 0.045,
        Paint()..color = Color.lerp(p.sonar, p.mine, damage)!,
      );
      canvas.restore();
    }

    if (damage <= 0) {
      drawHalf(rect.inflate(w), Offset.zero, 0);
      return;
    }
    // Broken amidships: the two halves drift and turn apart.
    final gap = damage * w * 0.07;
    final mid = rect.center.dy;
    final wide = rect.inflate(w);
    drawHalf(
      Rect.fromLTRB(wide.left, wide.top, wide.right, mid - gap * 0.3),
      Offset(-gap * 0.9, -gap),
      -0.10 * damage,
    );
    drawHalf(
      Rect.fromLTRB(wide.left, mid + gap * 0.3, wide.right, wide.bottom),
      Offset(gap * 0.9, gap),
      0.12 * damage,
    );
    // Embers along the break.
    final ember = Paint()..color = p.ember.withValues(alpha: 0.85 * damage);
    for (final (dx, r) in [(-0.2, 0.05), (0.02, 0.07), (0.21, 0.045)]) {
      canvas.drawCircle(Offset(cx + w * dx, mid), w * r, ember);
    }
  }

  /// A naval mine: a dark ball with stubby horns. [hot] tints it for the
  /// mine that was hit.
  static void paintMine(
    Canvas canvas,
    Offset center,
    double radius,
    NavalPalette p, {
    bool hot = false,
    double opacity = 1,
  }) {
    final spike = Paint()
      ..color = (hot ? p.danger : p.mineSpike).withValues(alpha: opacity)
      ..strokeWidth = radius * 0.3
      ..strokeCap = StrokeCap.round;
    for (var k = 0; k < 8; k++) {
      final angle = k * math.pi / 4 + math.pi / 8;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * radius * 0.8,
        center + direction * radius * 1.38,
        spike,
      );
    }
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = (hot ? p.danger : p.mineSpike).withValues(alpha: opacity),
    );
    canvas.drawCircle(
      center,
      radius * 0.78,
      Paint()
        ..color = (hot ? Color.lerp(p.danger, p.mine, 0.55)! : p.mine)
            .withValues(alpha: opacity),
    );
    canvas.drawCircle(
      center + Offset(-radius * 0.28, -radius * 0.3),
      radius * 0.2,
      Paint()..color = p.text.withValues(alpha: 0.55 * opacity),
    );
  }

  /// A marker buoy: a float with a pole and a pennant. [size] is the cell
  /// it sits in. [wrong] crosses it out (shown once the game is over).
  static void paintBuoy(
    Canvas canvas,
    Offset center,
    double size,
    NavalPalette p, {
    bool wrong = false,
    double scale = 1,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    final s = size;
    // A ripple on the water.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, s * 0.27),
        width: s * 0.62,
        height: s * 0.16,
      ),
      Paint()
        ..color = p.text.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, s * 0.035),
    );
    // The pole and the pennant.
    final pole = Paint()
      ..color = p.text
      ..strokeWidth = math.max(1.2, s * 0.055)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, s * 0.08), Offset(0, -s * 0.34), pole);
    canvas.drawPath(
      Path()
        ..moveTo(s * 0.02, -s * 0.34)
        ..lineTo(s * 0.27, -s * 0.24)
        ..lineTo(s * 0.02, -s * 0.13)
        ..close(),
      Paint()..color = p.pennant,
    );
    // The float, with a pale band.
    final float = RRect.fromRectAndCorners(
      Rect.fromLTRB(-s * 0.2, s * 0.02, s * 0.2, s * 0.27),
      topLeft: Radius.circular(s * 0.13),
      topRight: Radius.circular(s * 0.13),
      bottomLeft: Radius.circular(s * 0.05),
      bottomRight: Radius.circular(s * 0.05),
    );
    canvas.drawRRect(float, Paint()..color = p.buoy);
    canvas.drawRect(
      Rect.fromLTRB(-s * 0.2, s * 0.13, s * 0.2, s * 0.19),
      Paint()..color = p.text.withValues(alpha: 0.9),
    );
    if (wrong) {
      final cross = Paint()
        ..color = p.text
        ..strokeWidth = math.max(1.5, s * 0.07)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(-s * 0.3, -s * 0.3),
        Offset(s * 0.3, s * 0.3),
        cross,
      );
      canvas.drawLine(
        Offset(s * 0.3, -s * 0.3),
        Offset(-s * 0.3, s * 0.3),
        cross,
      );
    }
    canvas.restore();
  }

  /// One explosion at [center]. [t] runs from 0 (flash) to 1 (gone).
  static void paintBlast(
    Canvas canvas,
    Offset center,
    double size,
    NavalPalette p,
    double t,
  ) {
    if (t <= 0 || t >= 1) return;
    final grow = Curves.easeOutCubic.transform(t);
    final fade = 1 - Curves.easeIn.transform(t);
    // A shock ring on the water.
    canvas.drawCircle(
      center,
      size * (0.4 + 1.5 * grow),
      Paint()
        ..color = p.text.withValues(alpha: 0.35 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size * 0.08 * (1 - grow) + 1,
    );
    // The fireball: white hot, then amber, then coral.
    final radius = size * (0.25 + 0.75 * grow);
    final color = t < 0.25
        ? Color.lerp(Colors.white, p.ember, t / 0.25)!
        : Color.lerp(p.ember, p.danger, (t - 0.25) / 0.75)!;
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = color.withValues(alpha: 0.9 * fade),
    );
    canvas.drawCircle(
      center,
      radius * 0.55,
      Paint()..color = Colors.white.withValues(alpha: 0.75 * fade * (1 - t)),
    );
    // Spray thrown outwards.
    final spray = Paint()..color = p.text.withValues(alpha: 0.7 * fade);
    for (var k = 0; k < 7; k++) {
      final angle = k * 2 * math.pi / 7 + 0.4;
      final reach = size * (0.5 + 1.1 * grow);
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * reach,
        size * 0.07 * (1 - grow * 0.6),
        spray,
      );
    }
  }
}

/// The ship as a small picture (home screen logo, tutorial).
class ShipPicture extends StatelessWidget {
  const ShipPicture({super.key, this.width = 34, this.damage = 0});

  final double width;
  final double damage;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, width * 3),
      painter: _PiecePainter(
        NavalPalette.of(CalmColors.of(context)),
        (canvas, size, p) =>
            NavalArt.paintShip(canvas, Offset.zero & size, p, damage: damage),
        damage,
      ),
    );
  }
}

/// A sea mine as a small picture.
class MinePicture extends StatelessWidget {
  const MinePicture({super.key, this.size = 40, this.hot = false});

  final double size;
  final bool hot;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _PiecePainter(
        NavalPalette.of(CalmColors.of(context)),
        (canvas, s, p) => NavalArt.paintMine(
          canvas,
          s.center(Offset.zero),
          s.width * 0.3,
          p,
          hot: hot,
        ),
        hot,
      ),
    );
  }
}

/// A marker buoy as a small picture.
class BuoyPicture extends StatelessWidget {
  const BuoyPicture({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _PiecePainter(
        NavalPalette.of(CalmColors.of(context)),
        (canvas, s, p) =>
            NavalArt.paintBuoy(canvas, s.center(Offset.zero), s.width, p),
        null,
      ),
    );
  }
}

class _PiecePainter extends CustomPainter {
  _PiecePainter(this.palette, this.draw, this.variant);

  final NavalPalette palette;
  final void Function(Canvas canvas, Size size, NavalPalette palette) draw;
  final Object? variant;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size, palette);

  @override
  bool shouldRepaint(_PiecePainter old) =>
      old.palette != palette || old.variant != variant;
}
