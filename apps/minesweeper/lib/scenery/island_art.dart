import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Vertices, VertexMode;

import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/naval_art.dart';
import 'archipelago.dart';

/// Draws the islands around the board, seen from above in soft sunlight:
/// turquoise lagoons, sand, palms, a lighthouse, a hut with its dock, surf
/// and gulls. Everything is made here from simple shapes: there are no
/// image files.
///
/// It is drawn in two parts. [paintStill] is everything that never moves
/// (nearly all of it); it is meant to be drawn once and kept as a picture.
/// [paintLive] is the little that moves, and is cheap enough to draw on
/// every frame.
class IslandArt {
  const IslandArt._();

  /// How many times [paintStill] has run. Tests use it to check that the
  /// islands are not drawn afresh while the surf moves.
  @visibleForTesting
  static int stillPaintings = 0;

  // The same in every color theme: sunlit water, sand and green.
  static const _lagoon = Color(0xFF74E0D2);
  static const _shallows = Color(0xFF3FC3C4);
  static const _reef = Color(0xFF2AA3B4);
  static const _coral = Color(0xFF1C7F8E);
  static const _wetSand = Color(0xFFDCCB98);
  static const _sand = Color(0xFFF3E4B8);
  static const _drySand = Color(0xFFFCF3D6);
  static const _grass = Color(0xFF49AC6E);
  static const _jungle = Color(0xFF2F8C5A);
  static const _jungleDeep = Color(0xFF236F49);
  static const _leaf = Color(0xFF7BD08C);
  static const _trunk = Color(0xFF7B5B3B);
  static const _thatch = Color(0xFFCFA263);
  static const _thatchDark = Color(0xFFA67A42);
  static const _wood = Color(0xFF9B754A);
  static const _white = Color(0xFFF6F3EC);
  static const _red = Color(0xFFDB5750);
  static const _shadow = Color(0xFF04202C);
  static const _lamp = Color(0xFFFFE9A6);

  /// The sun is to the top left (as it is for the ship and the mines), so
  /// shadows fall this way, in units of the thing's height.
  static const _shadowFall = Offset(0.55, 0.75);

  /// The open sea, and on it every island of [plan] with all that stands
  /// still.
  static void paintStill(
    Canvas canvas,
    Size size,
    Archipelago plan,
    NavalPalette p,
  ) {
    stillPaintings++;
    canvas.drawRect(Offset.zero & size, Paint()..color = p.openSea);
    _paintSwell(canvas, size, plan, p);

    // All the lagoons first, so that those that touch run together under
    // the land: the water gets lighter in three steps towards the beach.
    for (final (step, color, wobble) in [
      (1.0, Color.lerp(p.openSea, _reef, 0.55)!, 0.3),
      (0.64, Color.lerp(_reef, _shallows, 0.75)!, 0.55),
      (0.34, _lagoon, 0.8),
    ]) {
      for (final islet in plan.islets) {
        final share = islet.landShare + (1 - islet.landShare) * step;
        canvas.drawPath(
          islet.outline(
            islet.reachX * share,
            islet.reachY * share,
            wobble: wobble,
          ),
          Paint()..color = color,
        );
      }
    }
    for (final islet in plan.islets) {
      _paintReef(canvas, islet);
    }
    for (final islet in plan.islets) {
      _paintLand(canvas, islet);
    }
  }

  /// Small wave marks on the open sea, like the ones on the board's deep
  /// water but fewer. None under anything kept clear: text may be there.
  static void _paintSwell(
    Canvas canvas,
    Size size,
    Archipelago plan,
    NavalPalette p,
  ) {
    final random = SeededRandom(stableHash('${plan.seed}/swell'));
    final marks = Path();
    final count = (size.width * size.height / 2400).round().clamp(0, 600);
    for (var k = 0; k < count; k++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final length = 7 + 5 * random.nextDouble();
      final mark = Rect.fromLTRB(x - 1, y - 3, x + length + 1, y + 3);
      if (plan.keepClear.any((rect) => rect.overlaps(mark))) continue;
      marks
        ..moveTo(x, y)
        ..quadraticBezierTo(x + length * 0.25, y - 2, x + length * 0.5, y)
        ..quadraticBezierTo(x + length * 0.75, y + 2, x + length, y);
    }
    canvas.drawPath(
      marks,
      Paint()
        ..color = p.deepMark.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round,
    );
  }

  /// Coral heads and patches of sand showing through the lagoon.
  static void _paintReef(Canvas canvas, Islet islet) {
    final count = (islet.landSize / 4).round().clamp(2, 9);
    for (var k = 0; k < count; k++) {
      final angle = islet.chance(100 + k) * math.pi * 2;
      final out =
          islet.landShare +
          (1 - islet.landShare) * (0.42 + 0.4 * islet.chance(120 + k));
      final at =
          islet.center +
          Offset(
                math.cos(angle) * islet.reachX,
                math.sin(angle) * islet.reachY,
              ) *
              (out * islet.coast(angle, wobble: 0.5));
      final r = (islet.landSize * (0.05 + 0.07 * islet.chance(140 + k))).clamp(
        0.9,
        4.5,
      );
      canvas.drawOval(
        Rect.fromCenter(center: at, width: r * 2.6, height: r * 1.7),
        Paint()
          ..color = (k.isEven ? _coral : _drySand).withValues(
            alpha: k.isEven ? 0.5 : 0.4,
          ),
      );
    }
  }

  static void _paintLand(Canvas canvas, Islet islet) {
    final land = islet.landSize;
    // A line of foam where the water meets the sand (the little waves
    // that run up it are drawn live), wet sand at the water's edge, then
    // the beach, then dry sand.
    canvas.drawPath(
      islet.outline(islet.landX * 1.035, islet.landY * 1.035),
      Paint()..color = _white.withValues(alpha: 0.75),
    );
    canvas.drawPath(islet.shore, Paint()..color = _wetSand);
    canvas.drawPath(
      islet.outline(islet.landX * 0.93, islet.landY * 0.93),
      Paint()..color = _sand,
    );
    canvas.drawPath(
      islet.outline(islet.landX * 0.8, islet.landY * 0.8, wobble: 1.1),
      Paint()..color = _drySand,
    );
    // The smallest are bare sandbanks.
    if (land >= 6) {
      // Green in the middle, with its shadow on the sand.
      final lift = _shadowFall * (land * 0.07).clamp(0.8, 3.0);
      canvas.drawPath(
        islet.outline(
          islet.landX * 0.66,
          islet.landY * 0.66,
          wobble: 1.3,
          shift: lift,
        ),
        Paint()..color = _shadow.withValues(alpha: 0.2),
      );
      canvas.drawPath(
        islet.outline(islet.landX * 0.66, islet.landY * 0.66, wobble: 1.3),
        Paint()..color = _grass,
      );
      if (land >= 10) {
        canvas.drawPath(
          islet.outline(
            islet.landX * 0.47,
            islet.landY * 0.47,
            wobble: 1.6,
            shift: lift * 0.6,
          ),
          Paint()..color = _jungle,
        );
        // Clumps of trees, lit from the top left.
        final clumps = (land / 5).round().clamp(2, 10);
        for (var k = 0; k < clumps; k++) {
          final at = islet.onLand(
            islet.chance(200 + k) * math.pi * 2,
            0.1 + 0.34 * islet.chance(220 + k),
          );
          final r = land * (0.1 + 0.08 * islet.chance(240 + k));
          canvas.drawCircle(
            at + lift * 0.5,
            r,
            Paint()..color = _jungleDeep.withValues(alpha: 0.85),
          );
          canvas.drawCircle(at, r, Paint()..color = _jungle);
          canvas.drawCircle(
            at - _shadowFall * r * 0.42,
            r * 0.5,
            Paint()..color = _leaf.withValues(alpha: 0.6),
          );
        }
      }
    }

    // Where something is built, and how much room it takes.
    final built = <(Offset, double)>[
      if (islet.feature == IsletFeature.lighthouse)
        (_lighthouse(islet).$1, _lighthouse(islet).$2 * 2.2),
      if (islet.feature == IsletFeature.hut) (_hut(islet).$1, _hut(islet).$2),
    ];

    // Palms along the edge of the green, leaning out over the beach.
    final palms = land < 4.5 ? 0 : (land / 4.2).round().clamp(1, 10);
    final size = (land * 0.5).clamp(5.0, 13.0);
    for (var k = 0; k < palms; k++) {
      final angle =
          (k + 0.2 + 0.6 * islet.chance(300 + k)) * math.pi * 2 / palms +
          islet.chance(299) * math.pi * 2;
      final along = land < 6 ? 0.25 : 0.55 + 0.25 * islet.chance(320 + k);
      final foot = islet.onLand(angle, along);
      // Not over the hut or the lighthouse.
      if (built.any(
        (spot) => (spot.$1 - foot).distance < spot.$2 + size * 0.5,
      )) {
        continue;
      }
      _paintPalm(
        canvas,
        foot,
        size * (0.8 + 0.4 * islet.chance(340 + k)),
        islet.chance(360 + k) * math.pi * 2,
      );
    }

    switch (islet.feature) {
      case IsletFeature.hut:
        _paintHut(canvas, islet);
      case IsletFeature.lighthouse:
        _paintLighthouse(canvas, islet);
      case IsletFeature.none:
        break;
    }
  }

  /// A palm from above: a star of fronds over its own shadow.
  static void _paintPalm(Canvas canvas, Offset foot, double size, double turn) {
    final crown = foot - _shadowFall * size * 0.12;
    final frond = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    Path fronds(Offset middle) {
      final path = Path();
      for (var k = 0; k < 7; k++) {
        final angle = turn + k * math.pi * 2 / 7;
        final tip = middle + Offset.fromDirection(angle, size * 0.5);
        // Each frond arches a little to one side.
        final bend = middle + Offset.fromDirection(angle + 0.45, size * 0.3);
        path
          ..moveTo(middle.dx, middle.dy)
          ..quadraticBezierTo(bend.dx, bend.dy, tip.dx, tip.dy);
      }
      return path;
    }

    canvas.drawPath(
      fronds(crown + _shadowFall * size * 0.34),
      frond
        ..color = _shadow.withValues(alpha: 0.22)
        ..strokeWidth = size * 0.17,
    );
    canvas.drawLine(
      foot,
      crown,
      Paint()
        ..color = _trunk
        ..strokeWidth = math.max(0.8, size * 0.1)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      fronds(crown),
      frond
        ..color = _jungleDeep
        ..strokeWidth = size * 0.19,
    );
    canvas.drawPath(
      fronds(crown),
      frond
        ..color = _grass
        ..strokeWidth = size * 0.11,
    );
    canvas.drawCircle(
      crown - _shadowFall * size * 0.05,
      size * 0.07,
      Paint()..color = _leaf,
    );
  }

  /// A thatched hut, a wooden dock out into the lagoon and a boat tied up
  /// at it.
  static void _paintHut(Canvas canvas, Islet islet) {
    final land = islet.landSize;
    // The dock runs out from the beach where the island is nearest the
    // viewer's bottom right, and stops well inside the lagoon.
    final out = _dockBearing(islet);
    final from = islet.onLand(out, 0.9);
    final to =
        islet.center +
        Offset(math.cos(out) * islet.landX, math.sin(out) * islet.landY) *
            (islet.coast(out) * 1.2);
    final plank = math.max(1.4, land * 0.09);
    canvas.drawLine(
      from + _shadowFall * plank * 0.5,
      to + _shadowFall * plank * 0.5,
      Paint()
        ..color = _shadow.withValues(alpha: 0.25)
        ..strokeWidth = plank,
    );
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = _wood
        ..strokeWidth = plank,
    );
    final post = Paint()..color = _trunk;
    for (final share in const [0.45, 0.72, 1.0]) {
      final at = Offset.lerp(from, to, share)!;
      final across = Offset.fromDirection((to - from).direction + math.pi / 2);
      canvas.drawCircle(at + across * plank * 0.5, plank * 0.24, post);
      canvas.drawCircle(at - across * plank * 0.5, plank * 0.24, post);
    }
    // The boat, alongside the end of the dock.
    final heading = (to - from).direction;
    final berth =
        Offset.lerp(from, to, 0.82)! +
        Offset.fromDirection(heading + math.pi / 2, plank * 1.5);
    canvas.save();
    canvas.translate(berth.dx, berth.dy);
    canvas.rotate(heading);
    final hull = Rect.fromCenter(
      center: Offset.zero,
      width: plank * 2.6,
      height: plank * 1.15,
    );
    canvas.drawOval(
      hull.shift(_shadowFall * plank * 0.3),
      Paint()..color = _shadow.withValues(alpha: 0.22),
    );
    canvas.drawOval(hull, Paint()..color = _white);
    canvas.drawOval(hull.deflate(plank * 0.24), Paint()..color = _red);
    canvas.restore();

    // The hut: a thatched roof seen from above, with a ridge.
    final (at, side) = _hut(islet);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(islet.chance(401) * 0.8 - 0.4);
    final roof = Rect.fromCenter(
      center: Offset.zero,
      width: side * 1.25,
      height: side,
    );
    canvas.drawRect(
      roof.shift(_shadowFall * side * 0.26),
      Paint()..color = _shadow.withValues(alpha: 0.28),
    );
    canvas.drawRect(roof, Paint()..color = _thatchDark);
    canvas.drawRect(
      Rect.fromLTRB(roof.left, roof.top, roof.right, 0),
      Paint()..color = _thatch,
    );
    canvas.drawLine(
      roof.centerLeft,
      roof.centerRight,
      Paint()
        ..color = _drySand.withValues(alpha: 0.8)
        ..strokeWidth = math.max(0.7, side * 0.07),
    );
    canvas.restore();
  }

  /// The direction the dock of [islet] runs out in: towards the bottom
  /// right, where its shadow does not fall across it.
  static double _dockBearing(Islet islet) => 0.5 + islet.chance(400) * 0.9;

  /// Where the hut of [islet] stands, and the length of its roof.
  static (Offset, double) _hut(Islet islet) => (
    islet.onLand(_dockBearing(islet) + 0.5, 0.42),
    (islet.landSize * 0.36).clamp(5.0, 12.0),
  );

  /// Where the lighthouse of [islet] stands, and how big it is.
  static (Offset, double) _lighthouse(Islet islet) => (
    islet.onLand(3.6 + islet.chance(410) * 1.2, 0.6),
    (islet.landSize * 0.17).clamp(2.6, 5.5),
  );

  /// A small lighthouse from above: a white tower with a red band, and
  /// its long shadow.
  static void _paintLighthouse(Canvas canvas, Islet islet) {
    final (at, r) = _lighthouse(islet);
    final tip = at + _shadowFall * r * 3.4;
    canvas.drawPath(
      Path()
        ..moveTo(at.dx - r * 0.75, at.dy + r * 0.55)
        ..lineTo(tip.dx - r * 0.3, tip.dy + r * 0.2)
        ..lineTo(tip.dx + r * 0.2, tip.dy - r * 0.3)
        ..lineTo(at.dx + r * 0.55, at.dy - r * 0.75)
        ..close(),
      Paint()..color = _shadow.withValues(alpha: 0.26),
    );
    canvas.drawCircle(at, r * 1.25, Paint()..color = _wetSand);
    canvas.drawCircle(at, r, Paint()..color = _white);
    canvas.drawCircle(
      at,
      r * 0.72,
      Paint()
        ..color = _red
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.3,
    );
    canvas.drawCircle(at, r * 0.36, Paint()..color = _shadow);
  }

  /// What moves: little waves running up each beach, the lighthouse lamp
  /// and the gulls. [time] is in seconds; 0 draws it all at rest.
  ///
  /// This runs on every frame, so it has to cost next to nothing. All of
  /// its short strokes (a hundred or so little waves, the gulls' wings)
  /// go to the screen as one batch of triangles in a single call.
  /// Drawing them one by one, or as outlines of whole islands, took up
  /// to a quarter of the frames away where pictures are drawn without a
  /// graphics chip.
  static void paintLive(
    Canvas canvas,
    Archipelago plan,
    NavalPalette p,
    double time,
  ) {
    var strokes = plan.gulls.length * 9;
    for (final islet in plan.islets) {
      strokes += islet.surf.length;
    }
    if (strokes == 0) return;
    final batch = _Strokes(strokes);
    final foam = p.foam;
    for (final islet in plan.islets) {
      final far = (islet.landSize * 0.11).clamp(1.6, 5.0);
      final width = (islet.landSize * 0.06).clamp(1.0, 1.9);
      for (final spot in islet.surf) {
        final life = time == 0 ? spot.phase : (time * 0.2 + spot.phase) % 1;
        // A wave comes in quickly, spreads along the sand and fades.
        final run = Curves.easeOutCubic.transform(life);
        final at = spot.shore + spot.out * (far * (1 - run) + width * 0.5);
        final half = spot.along * (far * (0.5 + 0.9 * run));
        batch.add(
          at - half,
          at + half,
          width,
          foam,
          0.9 * math.sin(math.pi * life),
        );
      }
    }
    for (final gull in plan.gulls) {
      _addGull(batch, gull, time);
    }
    batch.draw(canvas);

    for (final islet in plan.islets) {
      if (islet.feature != IsletFeature.lighthouse) continue;
      final (at, r) = _lighthouse(islet);
      final glow = time == 0 ? 0.6 : 0.5 + 0.5 * math.sin(time * 1.7);
      canvas.drawCircle(
        at,
        r * (0.9 + 0.5 * glow),
        Paint()..color = _lamp.withValues(alpha: 0.3 * glow),
      );
      canvas.drawCircle(at, r * 0.3, Paint()..color = _lamp);
    }
  }

  /// A gull from above, gliding with the odd beat of its wings, and its
  /// shadow on whatever is below: nine strokes.
  static void _addGull(_Strokes batch, Gull gull, double time) {
    final (:position, :heading) = gull.at(time);
    final beat = time == 0 ? 0.0 : math.sin(time * 4.2 + gull.start * 3);
    // Seen from above: wings out to each side, bent back at the elbow,
    // and further back on the beat.
    final half = gull.span / 2;
    final ahead = Offset.fromDirection(heading);
    final side = Offset(-ahead.dy, ahead.dx);
    final sweep = half * (0.34 + 0.12 * beat);
    final width = math.max(0.9, gull.span * 0.12);
    void bird(Offset at, Color color, double alpha) {
      for (final hand in const [-1.0, 1.0]) {
        final elbow = at + ahead * (half * 0.16) + side * (hand * half * 0.42);
        batch.add(at, elbow, width, color, alpha);
        batch.add(
          elbow,
          at - ahead * sweep + side * (hand * half),
          width,
          color,
          alpha,
        );
      }
    }

    bird(position + _shadowFall * gull.span * 0.5, _shadow, 0.2);
    bird(position, _white, 1);
    // The body.
    batch.add(
      position + ahead * (half * 0.12),
      position - ahead * (half * 0.34),
      width * 1.5,
      _white,
      1,
    );
  }
}

/// Many short straight strokes, drawn together as one batch of triangles.
/// Each stroke is soft at its sides (it fades out over a fraction of a
/// pixel), so that thin strokes do not look jagged.
class _Strokes {
  _Strokes(int most)
    : _points = Float32List(most * 16),
      _colors = Int32List(most * 8),
      _corners = Uint16List(most * 18);

  final Float32List _points;
  final Int32List _colors;
  final Uint16List _corners;
  int _count = 0;

  /// How far a stroke's edge takes to fade out.
  static const _soft = 0.6;

  /// A stroke from [from] to [to], [width] wide.
  void add(Offset from, Offset to, double width, Color color, double alpha) {
    if (alpha <= 0.01) return;
    final along = to - from;
    final length = along.distance;
    if (length == 0) return;
    final across = Offset(-along.dy, along.dx) / length;
    final solid =
        (color.toARGB32() & 0x00FFFFFF) |
        ((alpha.clamp(0.0, 1.0) * 255).round() << 24);
    final clear = color.toARGB32() & 0x00FFFFFF;
    // Four rows of two points from one side of the stroke to the other:
    // clear, solid, solid, clear.
    final first = _count * 8;
    var p = _count * 16;
    var c = first;
    for (final (reach, tint) in [
      (-width / 2 - _soft, clear),
      (-width / 2, solid),
      (width / 2, solid),
      (width / 2 + _soft, clear),
    ]) {
      final a = from + across * reach;
      final b = to + across * reach;
      _points[p++] = a.dx;
      _points[p++] = a.dy;
      _points[p++] = b.dx;
      _points[p++] = b.dy;
      _colors[c++] = tint;
      _colors[c++] = tint;
    }
    var i = _count * 18;
    for (var row = 0; row < 3; row++) {
      final corner = first + row * 2;
      _corners[i++] = corner;
      _corners[i++] = corner + 1;
      _corners[i++] = corner + 2;
      _corners[i++] = corner + 1;
      _corners[i++] = corner + 3;
      _corners[i++] = corner + 2;
    }
    _count++;
  }

  void draw(Canvas canvas) {
    if (_count == 0) return;
    final vertices = Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_points, 0, _count * 16),
      colors: Int32List.sublistView(_colors, 0, _count * 8),
      indices: Uint16List.sublistView(_corners, 0, _count * 18),
    );
    // (The triangles' own colors, not the paint's.)
    canvas.drawVertices(vertices, BlendMode.dst, Paint());
    vertices.dispose();
  }
}
