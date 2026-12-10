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
    this.fill = false,
    this.framed = true,
  });

  final double width;
  final double height;

  /// True for the picture after a win: every mine has its buoy above it
  /// and the ship fires signal flares.
  final bool victory;

  /// True fills the parent (full-bleed home scene).
  final bool fill;

  /// False drops the rounded card frame for edge-to-edge home.
  final bool framed;

  @override
  State<HeroSea> createState() => _HeroSeaState();
}

class _HeroSeaState extends State<HeroSea> with SingleTickerProviderStateMixin {
  late final SeaClock _sea = SeaClock(this);
  ValueNotifier<double> get _time => _sea.time;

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
    _backdrop?.dispose();
    super.dispose();
  }

  // The sky, the islands and the water never change: they are drawn once
  // and kept as a picture.
  ui.Image? _backdrop;
  List<Object> _backdropFor = const [];

  ui.Image _backdropPicture(Size size, NavalPalette palette, int paletteId) {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final wanted = <Object>[size, pixelRatio, paletteId];
    final kept = _backdrop;
    if (kept != null &&
        wanted.length == _backdropFor.length &&
        [for (var i = 0; i < wanted.length; i++) wanted[i] == _backdropFor[i]]
            .every((same) => same)) {
      return kept;
    }
    final recorder = ui.PictureRecorder();
    _paintBackdrop(
      Canvas(recorder)..scale(pixelRatio),
      size,
      palette,
      framed: widget.framed,
    );
    final recorded = recorder.endRecording();
    final image = recorded.toImageSync(
      (size.width * pixelRatio).ceil(),
      (size.height * pixelRatio).ceil(),
    );
    recorded.dispose();
    kept?.dispose();
    _backdropFor = wanted;
    return _backdrop = image;
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final palette = NavalPalette.of(colors);
    Widget seaAt(Size size) {
      final backdrop = _backdropPicture(
        size,
        palette,
        Object.hash(
          colors.background,
          colors.surface,
          colors.accent,
          widget.framed,
        ),
      );
      return SizedBox.fromSize(
        size: size,
        child: Stack(
          children: [
            RawImage(
              image: backdrop,
              width: size.width,
              height: size.height,
              fit: BoxFit.fill,
            ),
            RepaintBoundary(
              child: CustomPaint(
                size: size,
                painter: _HeroPainter(
                  palette,
                  _time,
                  victory: widget.victory,
                  framed: widget.framed,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final picture = widget.fill
        ? LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              return seaAt(
                Size(
                  w.isFinite && w > 0 ? w : widget.width,
                  h.isFinite && h > 0 ? h : widget.height,
                ),
              );
            },
          )
        : seaAt(Size(widget.width, widget.height));
    return Semantics(
      label: widget.victory
          ? 'The warship firing flares among the islands, with every mine '
                'marked by a buoy'
          : 'A warship at sea among the islands, with mines below the '
                'surface',
      image: true,
      child: picture,
    );
  }
}

/// The night sky, the islands on the horizon and the water: everything in
/// the picture that stands still.
void _paintBackdrop(
  Canvas canvas,
  Size size,
  NavalPalette p, {
  required bool framed,
}) => _Backdrop(p, framed: framed).paint(canvas, size);

class _Backdrop {
  _Backdrop(this.p, {required this.framed});

  final NavalPalette p;
  final bool framed;

  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sea = h * _seaLevel;
    canvas.save();
    canvas.clipRRect(_frame(size, framed: framed));

    // ---- Twilight sky (same layout as before: moon and stars stay) --------
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, sea + 4),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, sea),
          [
            Color.lerp(p.abyss, p.deepWater, 0.35)!,
            Color.lerp(p.deepWater, p.shallowWater, 0.55)!,
            Color.lerp(p.shallowWater, p.shallowLight, 0.35)!,
          ],
          const [0, 0.55, 1],
        ),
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

    _paintIslands(canvas, size);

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

  /// The islands round the minefield, far off on the horizon to either
  /// side: low hills with a pale line of beach, palms, and a lighthouse
  /// on the right-hand one (its lamp is lit by [_HeroPainter]).
  void _paintIslands(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sea = h * _seaLevel;
    // At night they are dark shapes against the sky, a little lighter
    // towards the moon.
    final hill = Color.lerp(p.abyss, const Color(0xFF2F8C5A), 0.3)!;
    final lit = Color.lerp(hill, p.shallowLight, 0.28)!;
    final beach = Color.lerp(p.abyss, const Color(0xFFF3E4B8), 0.55)!;
    final tree = Color.lerp(p.abyss, const Color(0xFF236F49), 0.22)!;

    void island(double from, double to, double height, double peak) {
      final left = w * from;
      final right = w * to;
      final top = sea - h * height;
      final crest = _lerp(left, right, peak);
      final outline = Path()
        ..moveTo(left, sea + 2)
        ..quadraticBezierTo(_lerp(left, crest, 0.45), top, crest, top)
        ..quadraticBezierTo(_lerp(crest, right, 0.55), top, right, sea + 2)
        ..close();
      canvas.drawPath(
        outline,
        Paint()
          ..shader = ui.Gradient.linear(Offset(left, 0), Offset(right, 0), [
            hill,
            lit,
          ]),
      );
      // The beach: a pale line where the island meets the water.
      canvas.drawLine(
        Offset(left + (right - left) * 0.04, sea - h * 0.006),
        Offset(right - (right - left) * 0.04, sea - h * 0.006),
        Paint()
          ..color = beach
          ..strokeWidth = h * 0.014
          ..strokeCap = StrokeCap.round,
      );
    }

    // A palm from the side: a leaning trunk and a crown of drooping
    // fronds.
    void palm(double at, double foot, double height, double lean) {
      final base = Offset(w * at, sea - h * foot);
      final crown = base + Offset(h * height * lean, -h * height);
      final line = Paint()
        ..color = tree
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(
        Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(
            base.dx + h * height * lean * 0.15,
            base.dy - h * height * 0.6,
            crown.dx,
            crown.dy,
          ),
        line..strokeWidth = h * 0.011,
      );
      final reach = h * height * 0.5;
      final fronds = Path();
      for (final angle in const [-2.9, -2.35, -1.75, -1.2, -0.65, -0.2]) {
        final tip = crown + Offset.fromDirection(angle, reach);
        fronds
          ..moveTo(crown.dx, crown.dy)
          ..quadraticBezierTo(
            _lerp(crown.dx, tip.dx, 0.55),
            math.min(crown.dy, tip.dy) - reach * 0.3,
            tip.dx,
            tip.dy + reach * 0.42,
          );
      }
      canvas.drawPath(fronds, line..strokeWidth = h * 0.012);
    }

    island(-0.06, 0.27, 0.075, 0.42);
    palm(0.035, 0.035, 0.12, 0.25);
    palm(0.075, 0.06, 0.15, -0.2);
    palm(0.2, 0.035, 0.1, 0.3);

    island(0.7, 1.08, 0.07, 0.62);
    palm(0.775, 0.03, 0.1, -0.3);
    palm(0.985, 0.03, 0.115, 0.22);
    // The lighthouse: a pale tower with a dark gallery.
    final foot = _lighthouse(size);
    canvas.drawPath(
      Path()
        ..moveTo(foot.dx - h * 0.014, sea - h * 0.05)
        ..lineTo(foot.dx - h * 0.009, foot.dy + h * 0.012)
        ..lineTo(foot.dx + h * 0.009, foot.dy + h * 0.012)
        ..lineTo(foot.dx + h * 0.014, sea - h * 0.05)
        ..close(),
      Paint()..color = Color.lerp(p.abyss, p.text, 0.62)!,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: foot + Offset(0, h * 0.008),
        width: h * 0.034,
        height: h * 0.012,
      ),
      Paint()..color = tree,
    );
  }
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// Where the lamp of the lighthouse on the right-hand island is.
Offset _lighthouse(Size size) =>
    Offset(size.width * 0.945, size.height * (_seaLevel - 0.2));

/// Where the waterline is, as a share of the picture's height.
const _seaLevel = 0.47;

RRect _frame(Size size, {required bool framed}) => framed
    ? RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18))
    : RRect.fromRectAndRadius(Offset.zero & size, Radius.zero);

Offset _moon(Size size) =>
    Offset(size.width * 0.83, size.height * _seaLevel * 0.34);

/// Everything in the picture that moves: moonlight on the water, the
/// sonar, the mines on their chains, the ship and the waves.
class _HeroPainter extends CustomPainter {
  _HeroPainter(this.p, this.time, {required this.victory, required this.framed})
    : super(repaint: time);

  final NavalPalette p;
  final ValueListenable<double> time;
  final bool victory;
  final bool framed;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width;
    final h = size.height;
    final frame = _frame(size, framed: framed);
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

    // The lighthouse lamp: it swells and dims as the light comes round.
    final lamp = _lighthouse(size);
    final beam = t == 0 ? 0.7 : math.pow(0.5 + 0.5 * math.sin(t * 1.4), 3);
    canvas.drawCircle(
      lamp,
      h * (0.022 + 0.05 * beam),
      Paint()..color = p.lamp.withValues(alpha: 0.28 * beam),
    );
    canvas.drawCircle(
      lamp,
      h * 0.011,
      Paint()..color = p.lamp.withValues(alpha: 0.55 + 0.45 * beam),
    );

    // ---- Sonar reaching down from the keel ---------------------------------
    final bob = t == 0 ? 0.0 : math.sin(t * 1.2) * 1.4;
    final keel = Offset(w * 0.42, sea + h * 0.03 + bob);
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
    canvas.translate(w * 0.42, sea);
    canvas.rotate(t == 0 ? 0 : math.sin(t * 0.9) * 0.008);
    _paintShip(canvas, w * 0.66, h, t);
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
          Offset(w * 0.44, sea - h * 0.2),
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
    if (framed) {
      canvas.drawRRect(
        frame.deflate(1),
        Paint()
          ..color = p.frame
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  /// The ship from the side, drawn around (0, 0) at the middle of her
  /// waterline, [length] long, bow to the right: a destroyer with a raked
  /// stem, a gun on the foredeck, a stepped superstructure, an enclosed
  /// mast, two funnels and a flight deck aft.
  void _paintShip(Canvas canvas, double length, double h, double t) {
    final l = length;
    final u = h * 0.01; // one hundredth of the picture's height
    Paint fill(Color c) => Paint()..color = c;
    Paint stroke(Color c, double width) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * width
      ..strokeCap = StrokeCap.round;
    // Along the ship as a share of her length (bow at +0.5) and up from
    // the waterline in hundredths of the picture's height.
    Offset at(double along, double up) => Offset(l * along, -u * up);
    Path shape(List<(double, double)> points) {
      final path = Path()..moveTo(l * points.first.$1, -u * points.first.$2);
      for (final (along, up) in points.skip(1)) {
        path.lineTo(l * along, -u * up);
      }
      return path..close();
    }

    // The deck is level from the stern to amidships, then sweeps up to
    // the bow.
    double deck(double along) {
      if (along <= 0.05) return 7;
      final rise = (along - 0.05) / 0.45;
      return 7 + 4.2 * rise * rise;
    }

    // ---- Her shadow on the water --------------------------------------------
    canvas.drawOval(
      Rect.fromCenter(center: at(-0.02, -2.2), width: l * 0.98, height: u * 5),
      fill(p.abyss.withValues(alpha: 0.4)),
    );

    // ---- The hull ------------------------------------------------------------
    final hull = Path()..moveTo(-l * 0.5, -u * 7);
    for (var along = 0.05; along < 0.5; along += 0.05) {
      hull.lineTo(l * along, -u * deck(along));
    }
    hull
      ..lineTo(l * 0.5, -u * deck(0.5))
      // The stem rakes aft and flares out towards the deck.
      ..quadraticBezierTo(l * 0.47, -u * 5, l * 0.455, 0)
      ..lineTo(l * 0.447, u * 2.6)
      ..lineTo(-l * 0.474, u * 2.6)
      ..lineTo(-l * 0.487, 0)
      ..close();
    canvas.drawPath(
      hull,
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, -u * 11), Offset(0, u), [
          p.hullLight,
          p.hullDark,
        ]),
    );
    canvas.save();
    canvas.clipPath(hull);
    // Seams between the hull plates.
    final seam = stroke(p.hullEdge.withValues(alpha: 0.2), 0.3);
    for (var along = -0.43; along < 0.46; along += 0.062) {
      canvas.drawLine(at(along, 11.5), at(along, 0), seam);
    }
    // The knuckle where the flare of the bow begins: light above it,
    // a little shade below.
    final knuckle = Path()..moveTo(l * 0.02, -u * 4.6);
    for (var along = 0.1; along <= 0.51; along += 0.05) {
      knuckle.lineTo(l * along, -u * (deck(along) - 2.6));
    }
    canvas.drawPath(
      knuckle.shift(Offset(0, u * 0.55)),
      stroke(p.hullEdge.withValues(alpha: 0.3), 0.5),
    );
    canvas.drawPath(knuckle, stroke(p.hullLight.withValues(alpha: 0.7), 0.4));
    // The black band at the waterline, and red paint below it, seen
    // through the water.
    canvas.drawRect(
      Rect.fromLTRB(-l * 0.5, -u * 1.5, l * 0.5, 0),
      fill(p.bootTop),
    );
    canvas.drawRect(
      Rect.fromLTRB(-l * 0.5, 0, l * 0.5, u * 5),
      fill(p.antifoul),
    );
    canvas.drawRect(
      Rect.fromLTRB(-l * 0.5, 0, l * 0.5, u * 5),
      fill(p.abyss.withValues(alpha: 0.62)),
    );
    canvas.restore();
    // Her number on the bow, and the anchor in its recess.
    NavalArt.paintHullNumber(
      canvas,
      at(0.328, 7.2) + Offset(u * 0.25, u * 0.25),
      u * 3.5,
      stroke(p.hullEdge.withValues(alpha: 0.55), 0.6),
    );
    NavalArt.paintHullNumber(
      canvas,
      at(0.328, 7.2),
      u * 3.5,
      stroke(p.marking, 0.6),
    );
    canvas.drawCircle(at(0.452, 6.6), u * 0.65, fill(p.hullEdge));
    canvas.drawLine(at(0.452, 6.6), at(0.449, 4.9), stroke(p.hullEdge, 0.5));

    // ---- Rails, and the staffs at bow and stern --------------------------------
    final rail = stroke(p.hullLight.withValues(alpha: 0.6), 0.3);
    void railing(double from, double to) {
      final top = Path()..moveTo(l * from, -u * (deck(from) + 1.5));
      for (var along = from; along <= to + 0.001; along += 0.022) {
        top.lineTo(l * along, -u * (deck(along) + 1.5));
        canvas.drawLine(
          at(along, deck(along)),
          at(along, deck(along) + 1.5),
          rail,
        );
      }
      canvas.drawPath(top, rail);
    }

    railing(-0.495, -0.335);
    railing(0.385, 0.495);
    canvas.drawLine(
      at(0.494, deck(0.494)),
      at(0.494, deck(0.494) + 3.2),
      stroke(p.hullLight, 0.4),
    );
    canvas.drawLine(at(-0.49, 7), at(-0.49, 13.5), stroke(p.hullLight, 0.5));
    final wave = t == 0 ? 0.0 : math.sin(t * 4) * 0.9;
    canvas.drawPath(
      shape([(-0.49, 13.5), (-0.56, 12.2 - wave), (-0.49, 10.6)]),
      fill(p.pennant),
    );

    // ---- The gun on the foredeck, and the missile hatches abaft it -----------
    final gunDeck = deck(0.338);
    final muzzle =
        at(0.35, gunDeck + 2.5) + Offset.fromDirection(-0.17, l * 0.09);
    canvas.drawLine(at(0.35, gunDeck + 2.5), muzzle, stroke(p.gun, 0.8));
    canvas.drawPath(
      shape([
        (0.372, gunDeck),
        (0.36, gunDeck + 2.6),
        (0.348, gunDeck + 3.7),
        (0.318, gunDeck + 3.7),
        (0.304, gunDeck),
      ]),
      fill(p.houseTop),
    );
    canvas.drawPath(
      shape([
        (0.372, gunDeck),
        (0.36, gunDeck + 2.6),
        (0.31, gunDeck + 2.6),
        (0.304, gunDeck),
      ]),
      fill(p.house),
    );
    canvas.drawPath(
      shape([
        (0.286, deck(0.286)),
        (0.286, deck(0.286) + 1.2),
        (0.226, deck(0.226) + 1.4),
        (0.226, deck(0.226)),
      ]),
      fill(Color.lerp(p.house, p.hullDark, 0.4)!),
    );

    // ---- Forward superstructure: three levels with sloping faces -------------
    final shadeSide = Color.lerp(p.house, p.hullDark, 0.3)!;
    canvas.drawPath(
      shape([(0.212, deck(0.212)), (0.196, 13.2), (-0.03, 13.2), (-0.03, 7)]),
      fill(p.house),
    );
    // The low deckhouse amidships, and the hangar aft of it.
    canvas.drawPath(
      shape([(-0.03, 7), (-0.03, 11), (-0.15, 11), (-0.15, 7)]),
      fill(shadeSide),
    );
    canvas.drawPath(
      shape([(-0.15, 7), (-0.15, 13), (-0.305, 13), (-0.322, 7)]),
      fill(p.house),
    );
    canvas.drawLine(
      at(-0.15, 13),
      at(-0.305, 13),
      stroke(p.houseTop.withValues(alpha: 0.9), 0.5),
    );
    // The bridge, with its row of lit windows.
    canvas.drawPath(
      shape([(0.18, 13.2), (0.166, 17.6), (0.0, 17.6), (-0.006, 13.2)]),
      fill(p.houseTop),
    );
    canvas.drawPath(
      shape([(0.1712, 15.4), (0.1672, 16.7), (0.062, 16.7), (0.062, 15.4)]),
      fill(p.glass),
    );
    for (var k = 0; k < 5; k++) {
      canvas.drawRect(
        Rect.fromLTRB(
          l * (0.068 + k * 0.02),
          -u * 16.45,
          l * (0.081 + k * 0.02),
          -u * 15.65,
        ),
        fill(p.lamp.withValues(alpha: 0.8)),
      );
    }
    // The radar house above the bridge, with a flat aerial on its face
    // and a dome on its roof.
    canvas.drawPath(
      shape([(0.142, 17.6), (0.128, 21), (0.034, 21), (0.03, 17.6)]),
      fill(p.house),
    );
    canvas.drawPath(
      shape([(0.127, 18.3), (0.119, 20.3), (0.094, 20.3), (0.094, 18.3)]),
      fill(p.houseTop),
    );
    canvas.drawCircle(at(0.116, 22), u * 1.35, fill(p.radome));

    // ---- Funnels, raked aft, with dark caps and a little haze ---------------
    for (final (fore, aft, base, top) in const [
      (-0.035, -0.092, 11.0, 19.6),
      (-0.172, -0.222, 13.0, 18.4),
    ]) {
      canvas.drawPath(
        shape([
          (fore, base),
          (fore - 0.014, top),
          (aft - 0.006, top),
          (aft, base),
        ]),
        fill(p.gun),
      );
      canvas.drawPath(
        shape([
          (fore - 0.012, top - 1.5),
          (fore - 0.014, top),
          (aft - 0.006, top),
          (aft - 0.005, top - 1.5),
        ]),
        fill(p.funnel),
      );
    }
    for (var k = 0; k < 3; k++) {
      final life = t == 0 ? 0.3 + k * 0.25 : (t * 0.22 + k / 3) % 1;
      canvas.drawCircle(
        at(-0.075 - 0.15 * life, 20.5 + 8 * life),
        u * (1.3 + 3 * life),
        fill(p.smoke.withValues(alpha: 0.2 * math.sin(math.pi * life))),
      );
    }

    // ---- A boat under its davit, amidships ------------------------------------
    canvas.drawLine(at(-0.103, 11), at(-0.103, 12.4), stroke(p.hullLight, 0.4));
    canvas.drawLine(
      at(-0.103, 12.4),
      at(-0.128, 12.4),
      stroke(p.hullLight, 0.4),
    );
    canvas.drawLine(
      at(-0.126, 12.4),
      at(-0.126, 10.2),
      stroke(p.hullLight, 0.25),
    );
    canvas.drawPath(
      shape([(-0.1, 10.2), (-0.106, 8.7), (-0.146, 8.7), (-0.149, 10.2)]),
      fill(p.boat),
    );

    // ---- A defence gun under its white dome, on the hangar roof ---------------
    canvas.drawLine(
      at(-0.284, 14.6),
      at(-0.284, 14.6) + Offset.fromDirection(math.pi + 0.35, l * 0.03),
      stroke(p.gun, 0.5),
    );
    canvas.drawRect(
      Rect.fromLTRB(-l * 0.294, -u * 14.2, -l * 0.274, -u * 13),
      fill(p.gun),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(-l * 0.293, -u * 17.2, -l * 0.275, -u * 14),
        Radius.circular(l * 0.009),
      ),
      fill(p.radome),
    );

    // ---- The mast: enclosed, tapering, with yards, aerials and radars --------
    canvas.drawPath(
      shape([(0.096, 21), (0.084, 30.5), (0.068, 30.5), (0.052, 21)]),
      fill(shadeSide),
    );
    final spar = stroke(p.hullLight, 0.45);
    canvas.drawLine(at(0.034, 26), at(0.118, 26), spar);
    canvas.drawLine(at(0.05, 28.8), at(0.102, 28.8), spar);
    final whip = stroke(p.hullLight.withValues(alpha: 0.8), 0.25);
    for (final along in const [0.036, 0.116]) {
      canvas.drawLine(at(along, 26), at(along, 29.2), whip);
    }
    canvas.drawLine(at(0.012, 17.6), at(-0.012, 24.5), whip);
    canvas.drawLine(at(-0.16, 13), at(-0.168, 18.6), whip);
    canvas.drawLine(at(0.076, 30.5), at(0.076, 34.2), spar);
    // Seen from the side a turning radar looks as if it widens and narrows.
    final turn = t == 0 ? 0.8 : math.cos(t * 1.5).abs();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: at(0.076, 32),
          width: l * 0.075 * (0.25 + 0.75 * turn),
          height: u * 1.9,
        ),
        Radius.circular(u),
      ),
      fill(p.marking),
    );
    canvas.drawRect(
      Rect.fromCenter(center: at(0.104, 24), width: l * 0.022, height: u * 1.3),
      fill(p.houseTop),
    );
    // Lights: one at the masthead that blinks, a steaming light, and one
    // at the stern.
    final blink = t == 0 ? 1.0 : (math.sin(t * 2.4) > 0.2 ? 1.0 : 0.25);
    canvas.drawCircle(
      at(0.076, 35),
      u * 0.95,
      fill(p.portLight.withValues(alpha: blink)),
    );
    canvas.drawCircle(at(0.099, 27.2), u * 0.6, fill(p.lamp));
    canvas.drawCircle(at(-0.478, 8), u * 0.55, fill(p.lamp));

    // ---- White water: the bow wave, the wash along her side, the wake --------
    final lap = t == 0 ? 0.0 : math.sin(t * 2.1) * 0.5;
    canvas.drawPath(
      Path()
        ..moveTo(l * 0.46, u * 0.6)
        ..quadraticBezierTo(
          l * 0.482,
          -u * (2.2 + lap),
          l * 0.468,
          -u * (3.5 + lap),
        )
        ..quadraticBezierTo(
          l * 0.452,
          -u * 1.6,
          l * 0.4,
          -u * (0.9 + lap * 0.4),
        )
        ..quadraticBezierTo(l * 0.33, -u * 0.2, l * 0.2, u * 0.5)
        ..lineTo(l * 0.38, u * 1.1)
        ..close(),
      fill(p.foam.withValues(alpha: 0.88)),
    );
    for (final (along, up, r) in const [
      (0.487, 1.2, 0.9),
      (0.478, 4.3, 0.6),
      (0.494, 2.8, 0.5),
    ]) {
      canvas.drawCircle(
        at(along, up + lap),
        u * r,
        fill(p.foam.withValues(alpha: 0.7)),
      );
    }
    canvas.drawPath(
      shape([(0.3, 0.3), (-0.48, -0.1), (-0.48, -0.9), (0.3, -0.7)]),
      fill(p.foam.withValues(alpha: 0.28)),
    );
    canvas.drawPath(
      shape([(-0.47, 0.5), (-0.8, -0.3), (-0.8, -1.2), (-0.47, -1.6)]),
      fill(p.foam.withValues(alpha: 0.4)),
    );
    for (var k = 0; k < 4; k++) {
      final life = t == 0 ? 0.25 + k * 0.2 : (t * 0.4 + k / 4) % 1;
      canvas.drawCircle(
        at(-0.49 - 0.1 * life, -0.3),
        u * (1.1 + 1.2 * life),
        fill(p.foam.withValues(alpha: 0.6 * math.sin(math.pi * life))),
      );
    }
  }

  @override
  bool shouldRepaint(_HeroPainter old) => true;
}
