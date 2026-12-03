import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'naval_art.dart';

/// The picture on the home screen: the warship at night, seen from the
/// side, with moored mines waiting below the surface and her sonar
/// reaching down for them.
///
/// The water, the ship and the mines move gently, unless the player asked
/// for less motion or the screen is not the one being looked at.
class HeroSea extends StatefulWidget {
  const HeroSea({
    super.key,
    this.width = 330,
    this.height = 196,
    this.victory = false,
  });

  final double width;
  final double height;

  /// True for the picture after a win: every mine has its buoy above it
  /// and the ship fires signal flares.
  final bool victory;

  @override
  State<HeroSea> createState() => _HeroSeaState();
}

class _HeroSeaState extends State<HeroSea> with SingleTickerProviderStateMixin {
  late final SeaClock _sea = SeaClock(this);
  ValueNotifier<double> get _time => _sea.time;

  /// The sky and the water never change, so they are drawn once and kept
  /// as a picture; only the things that move are drawn every frame.
  final SnapshotController _backdrop = SnapshotController(
    allowSnapshotting: true,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Only while this screen is on top: no point animating under a game.
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    _sea.run(onTop && !MediaQuery.disableAnimationsOf(context));
  }

  @override
  void dispose() {
    _sea.dispose();
    _backdrop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = NavalPalette.of(CalmColors.of(context));
    final size = Size(widget.width, widget.height);
    // The colors or the size may have changed: draw the backdrop afresh.
    _backdrop.clear();
    return Semantics(
      label: widget.victory
          ? 'The warship firing flares, with every mine marked by a buoy'
          : 'A warship at sea, with mines below the surface',
      image: true,
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          children: [
            SnapshotWidget(
              controller: _backdrop,
              autoresize: true,
              child: CustomPaint(
                size: size,
                painter: _BackdropPainter(palette),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                size: size,
                painter: _HeroPainter(palette, _time, victory: widget.victory),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The night sky and the water: everything in the picture that stands
/// still.
class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.p);

  final NavalPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sea = h * _seaLevel;
    canvas.save();
    canvas.clipRRect(_frame(size));

    // ---- Night sky -------------------------------------------------------
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, sea + 4),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, sea), [
          p.abyss,
          Color.lerp(p.deepWater, p.shallowWater, 0.35)!,
        ]),
    );
    for (var k = 0; k < 26; k++) {
      canvas.drawCircle(
        Offset(w * scatter(k, 1), sea * 0.82 * scatter(k, 2)),
        0.6 + 0.9 * scatter(k, 3),
        Paint()..color = p.text.withValues(alpha: 0.2 + 0.35 * scatter(k, 4)),
      );
    }
    // The moon, low and hazy.
    final moon = _moon(size);
    canvas.drawCircle(
      moon,
      h * 0.16,
      Paint()..color = p.text.withValues(alpha: 0.05),
    );
    canvas.drawCircle(
      moon,
      h * 0.075,
      Paint()..color = p.text.withValues(alpha: 0.82),
    );
    canvas.drawCircle(
      moon + Offset(h * 0.03, -h * 0.018),
      h * 0.068,
      Paint()..color = Color.lerp(p.deepWater, p.shallowWater, 0.2)!,
    );

    // ---- The water, lighter at the surface --------------------------------
    canvas.drawRect(
      Rect.fromLTRB(0, sea, w, h),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, sea),
          Offset(0, h),
          [p.shallowLight, p.shallowWater, p.deepWater, p.abyss],
          const [0, 0.16, 0.55, 1],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => true;
}

/// Where the waterline is, as a share of the picture's height.
const _seaLevel = 0.47;

RRect _frame(Size size) =>
    RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18));

Offset _moon(Size size) =>
    Offset(size.width * 0.83, size.height * _seaLevel * 0.34);

/// Everything in the picture that moves: moonlight on the water, the
/// sonar, the mines on their chains, the ship and the waves.
class _HeroPainter extends CustomPainter {
  _HeroPainter(this.p, this.time, {required this.victory})
    : super(repaint: time);

  final NavalPalette p;
  final ValueListenable<double> time;
  final bool victory;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width;
    final h = size.height;
    final frame = _frame(size);
    final sea = h * _seaLevel;
    final moon = _moon(size);
    canvas.save();
    canvas.clipRRect(frame);

    // Moonlight on the water.
    for (var k = 0; k < 5; k++) {
      final shimmer = t == 0 ? 0.0 : math.sin(t * 1.6 + k * 1.9) * w * 0.012;
      canvas.drawLine(
        Offset(moon.dx - w * (0.05 - k * 0.006) + shimmer, sea + 5.0 + k * 5),
        Offset(moon.dx + w * (0.05 - k * 0.006) + shimmer, sea + 5.0 + k * 5),
        Paint()
          ..color = p.text.withValues(alpha: 0.22 - k * 0.035)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );
    }

    // ---- Sonar reaching down from the keel ---------------------------------
    final bob = t == 0 ? 0.0 : math.sin(t * 1.2) * 1.4;
    final keel = Offset(w * 0.4, sea + h * 0.045 + bob);
    final sonar = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    // (After a win there is nothing left to look for.)
    for (var k = 0; k < (victory ? 0 : 4); k++) {
      final phase = t == 0 ? (k + 0.6) / 4 : (t * 0.28 + k / 4) % 1;
      canvas.drawArc(
        Rect.fromCircle(center: keel, radius: h * (0.08 + 0.52 * phase)),
        0.42,
        math.pi - 0.84,
        false,
        sonar..color = p.sonar.withValues(alpha: 0.5 * (1 - phase)),
      );
    }

    // ---- Moored mines: each on a chain from the sea bed --------------------
    for (final (k, x, depth, radius) in const [
      (0, 0.13, 0.62, 0.072),
      (1, 0.62, 0.72, 0.085),
      (2, 0.86, 0.6, 0.066),
    ]) {
      final sway = t == 0 ? 0.0 : math.sin(t * 0.8 + k * 2.1) * w * 0.008;
      final at = Offset(w * x + sway, sea + (h - sea) * depth);
      final r = h * radius;
      // The chain, link by link, down to the bottom.
      final link = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = p.chain.withValues(alpha: 0.75);
      var y = at.dy + r * 1.05;
      var index = 0;
      while (y < h + 4) {
        final upright = index.isEven;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(
              ui.lerpDouble(at.dx, w * x, (y - at.dy) / (h - at.dy))!,
              y,
            ),
            width: upright ? 2.6 : 4.4,
            height: upright ? 5.4 : 3,
          ),
          link,
        );
        y += upright ? 4.6 : 3.4;
        index++;
      }
      NavalArt.paintMine(canvas, at, r, p, chain: false);
    }

    // ---- The warship, side on ------------------------------------------------
    canvas.save();
    canvas.translate(0, bob);
    canvas.translate(w * 0.4, sea);
    canvas.rotate(t == 0 ? 0 : math.sin(t * 0.9) * 0.008);
    _paintShip(canvas, w * 0.6, h, t);
    canvas.restore();

    // Signal flares over the ship.
    if (victory) {
      final colors = [p.pennant, p.sonar, p.buoyRed];
      for (final (k, x, height) in const [
        (0, 0.14, 0.24),
        (1, 0.61, 0.18),
        (2, 0.33, 0.13),
      ]) {
        // Still, they are shown at full burst; moving, one after another.
        final life = t == 0 ? 0.56 : (t * 0.36 + k * 0.37) % 1.25;
        NavalArt.paintFlare(
          canvas,
          Offset(w * 0.42, sea - h * 0.2),
          Offset(w * x, h * height),
          h * 0.26,
          colors[k],
          p,
          life,
          seed: k + 3,
        );
      }
    }

    // ---- The surface: wave crests and foam at the bow ---------------------
    final crest = Path()..moveTo(0, sea);
    for (var x = 0.0; x <= w + 6; x += 6) {
      crest.lineTo(
        x,
        sea +
            math.sin(x * 0.055 + t * 1.4) * 1.5 +
            math.sin(x * 0.021 - t * 0.9) * 1.3,
      );
    }
    canvas.drawPath(
      crest,
      Paint()
        ..color = p.foam.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    for (var k = 0; k < 9; k++) {
      final x = (w * scatter(k, 7) + t * 5) % w;
      canvas.drawLine(
        Offset(x, sea + 8 + 34 * scatter(k, 8)),
        Offset(x + 10 + 12 * scatter(k, 9), sea + 8 + 34 * scatter(k, 8)),
        Paint()
          ..color = p.foam.withValues(alpha: 0.13)
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round,
      );
    }

    if (victory) {
      // Found and marked: a buoy floats above every mine, on the near side
      // of the ship.
      for (final (k, x) in const [(0, 0.13), (1, 0.62), (2, 0.86)]) {
        NavalArt.paintBuoy(
          canvas,
          Offset(w * x, sea + h * 0.035),
          h * 0.2,
          p,
          time: t,
          phase: k * 1.9,
        );
      }
    } else {
      // A marker buoy on the surface.
      NavalArt.paintBuoy(
        canvas,
        Offset(w * 0.9, sea - h * 0.035),
        h * 0.2,
        p,
        time: t,
        phase: 1.3,
      );
    }

    canvas.restore();
    canvas.drawRRect(
      frame.deflate(1),
      Paint()
        ..color = p.frame
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  /// The ship from the side, drawn around (0, 0) at the middle of her
  /// waterline, [length] long, bow to the right.
  void _paintShip(Canvas canvas, double length, double h, double t) {
    final l = length;
    final u = h * 0.01; // one hundredth of the picture's height
    Paint fill(Color c) => Paint()..color = c;

    // The hull: a raked bow, a long sheer, a squared stern.
    final hull = Path()
      ..moveTo(-l * 0.5, -u * 7.5)
      ..lineTo(l * 0.37, -u * 8.5)
      ..lineTo(l * 0.52, -u * 12)
      ..lineTo(l * 0.44, u * 5)
      ..lineTo(-l * 0.47, u * 5)
      ..close();
    canvas.drawPath(
      hull,
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, -u * 12), Offset(0, u * 5), [
          p.hullLight,
          p.hullDark,
        ]),
    );
    // Below the waterline she is in shadow.
    canvas.drawPath(
      Path()
        ..moveTo(-l * 0.49, 0)
        ..lineTo(l * 0.465, 0)
        ..lineTo(l * 0.44, u * 5)
        ..lineTo(-l * 0.47, u * 5)
        ..close(),
      fill(p.hullEdge.withValues(alpha: 0.75)),
    );
    // Portholes.
    for (var k = 0; k < 9; k++) {
      canvas.drawCircle(
        Offset(-l * 0.4 + k * l * 0.09, -u * 4),
        u * 0.75,
        fill(p.lamp.withValues(alpha: 0.85)),
      );
    }

    // The deckhouse and the bridge, with lit windows.
    RRect block(double left, double right, double top, double bottom) =>
        RRect.fromLTRBAndCorners(
          l * left,
          -u * top,
          l * right,
          -u * bottom,
          topLeft: Radius.circular(u * 1.2),
          topRight: Radius.circular(u * 1.2),
        );
    canvas.drawRRect(block(-0.24, 0.2, 13.5, 7.9), fill(p.house));
    canvas.drawRRect(block(-0.02, 0.17, 19.5, 13.3), fill(p.houseTop));
    canvas.drawRRect(block(0.0, 0.15, 22.5, 19.3), fill(p.house));
    canvas.drawRect(
      Rect.fromLTRB(l * 0.035, -u * 18.2, l * 0.165, -u * 16.2),
      fill(p.glass),
    );
    for (var k = 0; k < 4; k++) {
      canvas.drawRect(
        Rect.fromLTWH(-l * 0.2 + k * l * 0.05, -u * 11.6, l * 0.025, u * 1.6),
        fill(p.lamp.withValues(alpha: 0.75)),
      );
    }
    // The funnel, raked aft, with a thread of smoke.
    canvas.drawPath(
      Path()
        ..moveTo(-l * 0.13, -u * 13.3)
        ..lineTo(-l * 0.15, -u * 21.5)
        ..lineTo(-l * 0.085, -u * 21.5)
        ..lineTo(-l * 0.055, -u * 13.3)
        ..close(),
      fill(p.gun),
    );
    canvas.drawRect(
      Rect.fromLTRB(-l * 0.152, -u * 21.5, -l * 0.083, -u * 19.8),
      fill(p.funnel),
    );
    for (var k = 0; k < 3; k++) {
      final life = t == 0 ? 0.3 + k * 0.25 : (t * 0.22 + k / 3) % 1;
      canvas.drawCircle(
        Offset(-l * (0.118 + 0.16 * life), -u * (22.5 + 9 * life)),
        u * (1.4 + 3.2 * life),
        fill(p.smoke.withValues(alpha: 0.42 * math.sin(math.pi * life))),
      );
    }

    // The mast, its yard, and the radar turning on top.
    final steel = Paint()
      ..color = p.hullLight
      ..strokeWidth = u * 0.9
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(l * 0.075, -u * 22.5),
      Offset(l * 0.075, -u * 33),
      steel,
    );
    canvas.drawLine(
      Offset(l * 0.035, -u * 28.5),
      Offset(l * 0.115, -u * 28.5),
      steel,
    );
    // Seen from the side a turning radar looks as if it widens and narrows.
    final turn = t == 0 ? 0.8 : math.cos(t * 1.5).abs();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(l * 0.075, -u * 34),
          width: l * 0.085 * (0.25 + 0.75 * turn),
          height: u * 2.2,
        ),
        Radius.circular(u),
      ),
      fill(p.houseTop),
    );
    final blink = t == 0 ? 1.0 : (math.sin(t * 2.4) > 0.2 ? 1.0 : 0.25);
    canvas.drawCircle(
      Offset(l * 0.075, -u * 36.2),
      u * 1.1,
      fill(p.portLight.withValues(alpha: blink)),
    );

    // Gun turrets fore and aft, barrels raised.
    for (final (x, direction, size) in const [
      (0.3, 1.0, 1.0),
      (-0.36, -1.0, 0.85),
    ]) {
      final base = Offset(l * x, -u * 8);
      canvas.save();
      canvas.translate(base.dx, base.dy - u * 2.2 * size);
      canvas.rotate(-direction * 0.2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            direction > 0 ? 0 : -l * 0.13 * size,
            -u * 0.8,
            l * 0.13 * size,
            u * 1.6,
          ),
          Radius.circular(u * 0.6),
        ),
        fill(p.gun),
      );
      canvas.restore();
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromCenter(
            center: base - Offset(0, u * 2.2 * size),
            width: l * 0.085 * size,
            height: u * 4.6 * size,
          ),
          topLeft: Radius.circular(u * 2),
          topRight: Radius.circular(u * 2),
        ),
        fill(p.houseTop),
      );
    }

    // The ensign staff at the stern, with a pennant.
    canvas.drawLine(
      Offset(-l * 0.475, -u * 7.5),
      Offset(-l * 0.475, -u * 15),
      steel..strokeWidth = u * 0.7,
    );
    final wave = t == 0 ? 0.0 : math.sin(t * 4) * u * 0.9;
    canvas.drawPath(
      Path()
        ..moveTo(-l * 0.475, -u * 15)
        ..lineTo(-l * 0.56, -u * 13.4 + wave)
        ..lineTo(-l * 0.475, -u * 11.6)
        ..close(),
      fill(p.pennant),
    );

    // Foam where the bow meets the water.
    for (final (x, r) in const [(0.47, 2.2), (0.5, 1.6), (0.44, 1.5)]) {
      canvas.drawCircle(
        Offset(l * x, u * 0.3),
        u * r,
        fill(p.foam.withValues(alpha: 0.7)),
      );
    }
  }

  @override
  bool shouldRepaint(_HeroPainter old) => true;
}
