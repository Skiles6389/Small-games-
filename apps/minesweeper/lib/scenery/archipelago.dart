import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:game_core/game_core.dart';

/// What stands on an island besides palms.
enum IsletFeature { none, lighthouse, hut }

/// One island of the scenery: sand, green and palms in the middle, a
/// turquoise lagoon around it.
class Islet {
  Islet({
    required this.center,
    required this.reachX,
    required this.reachY,
    required this.seed,
    this.feature = IsletFeature.none,
  });

  final Offset center;

  /// Half the width and half the height of everything that belongs to the
  /// island: land, beach, surf, lagoon, and whatever is on or over it.
  final double reachX;
  final double reachY;

  /// Gives this island its own outline, palms and timing.
  final int seed;
  final IsletFeature feature;

  /// How much of the reach is land; the rest is lagoon. Small islands
  /// get less lagoon, or there would be nothing of them but rings.
  late final double landShare =
      0.8 - 0.16 * ((math.min(reachX, reachY) - 14) / 40).clamp(0.0, 1.0);

  /// The box nothing of this island is drawn outside of.
  Rect get bounds =>
      Rect.fromCenter(center: center, width: reachX * 2, height: reachY * 2);

  double get landX => reachX * landShare;
  double get landY => reachY * landShare;

  /// The smaller half-size of the land: what decides how much fits on it.
  double get landSize => math.min(landX, landY);

  /// A repeatable number between 0 and 1 for this island and [salt]: the
  /// same on every phone and in every browser.
  double chance(int salt) => _mixed(stableHash('$seed/$salt')).nextDouble();

  /// When its surf runs in, so that the islands are not all in step.
  late final double surfPhase = chance(7);

  late final double _phase2 = chance(1) * math.pi * 2;
  late final double _phase3 = chance(2) * math.pi * 2;
  late final double _phase5 = chance(3) * math.pi * 2;

  /// How far the coast is from the middle in direction [angle], as a share
  /// of the island's half-size (never more than 1). [wobble] 1 is the
  /// land's own outline; less gives a rounder shape that follows it (the
  /// lagoon).
  double coast(double angle, {double wobble = 1}) {
    final dip =
        0.11 * (1 + math.sin(2 * angle + _phase2)) +
        0.06 * (1 + math.sin(3 * angle + _phase3)) +
        0.035 * (1 + math.sin(5 * angle + _phase5));
    return math.max(0.3, 1 - dip * wobble);
  }

  /// A smooth closed outline round the middle: [radiusX] by [radiusY],
  /// shaped by [coast].
  Path outline(
    double radiusX,
    double radiusY, {
    double wobble = 1,
    Offset shift = Offset.zero,
  }) {
    const points = 18;
    Offset at(int k) {
      final angle = k * math.pi * 2 / points;
      final r = coast(angle, wobble: wobble);
      return center +
          shift +
          Offset(math.cos(angle) * radiusX * r, math.sin(angle) * radiusY * r);
    }

    // A closed curve through the points (Catmull-Rom, as Bezier pieces).
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var k = 0; k < points; k++) {
      final p0 = at(k - 1);
      final p1 = at(k);
      final p2 = at(k + 1);
      final p3 = at(k + 2);
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path..close();
  }

  /// The edge of the land (where the sand meets the water).
  late final Path shore = outline(landX, landY);

  /// Places round the shore where a little wave runs up the beach: where
  /// it lands, which way is out to sea, and when in the round it comes.
  /// More of them on a longer shore.
  late final List<SurfSpot> surf = () {
    final count = ((landX + landY) * 0.5).round().clamp(5, 22);
    Offset at(double angle) =>
        center +
        Offset(math.cos(angle) * landX, math.sin(angle) * landY) * coast(angle);
    return [
      for (var k = 0; k < count; k++)
        () {
          final angle = (k + chance(500 + k)) * math.pi * 2 / count;
          final here = at(angle);
          final along = at(angle + 0.02) - at(angle - 0.02);
          final tangent = along / along.distance;
          // Out to sea is to the right of the way round.
          return SurfSpot(
            shore: here,
            out: Offset(tangent.dy, -tangent.dx),
            along: tangent,
            phase: chance(540 + k),
          );
        }(),
    ];
  }();

  /// A point on the land: [along] the way from the middle (0) to the
  /// coast (1) in direction [angle].
  Offset onLand(double angle, double along) =>
      center +
      Offset(math.cos(angle) * landX, math.sin(angle) * landY) *
          (coast(angle) * along);
}

/// One place on an island's shore where surf runs in (see [Islet.surf]).
class SurfSpot {
  const SurfSpot({
    required this.shore,
    required this.out,
    required this.along,
    required this.phase,
  });

  final Offset shore;
  final Offset out;
  final Offset along;
  final double phase;
}

/// A gull wheeling over an island. It stays inside the island's [Islet.bounds].
class Gull {
  const Gull({
    required this.center,
    required this.radiusX,
    required this.radiusY,
    required this.start,
    required this.speed,
    required this.span,
  });

  final Offset center;
  final double radiusX;
  final double radiusY;

  /// Where on its circle it is when nothing moves, and how fast it goes
  /// round (radians a second; the sign is the direction).
  final double start;
  final double speed;

  /// Wing tip to wing tip.
  final double span;

  /// Where it is and which way it is heading at [time] seconds.
  ({Offset position, double heading}) at(double time) {
    final angle = start + speed * time;
    final position =
        center + Offset(math.cos(angle) * radiusX, math.sin(angle) * radiusY);
    final along = Offset(
      -math.sin(angle) * radiusX * speed.sign,
      math.cos(angle) * radiusY * speed.sign,
    );
    return (position: position, heading: along.direction);
  }
}

/// The islands around a board: where each one is, worked out from the
/// space the screen has left over.
///
/// The same [seed], screen and layout always give the same islands, on
/// every phone and in every browser (the daily board has the same scenery
/// for everyone). Nothing is ever placed over a rectangle that has to be
/// kept clear.
class Archipelago {
  Archipelago._({
    required this.size,
    required this.seed,
    required this.islets,
    required this.gulls,
    required this.free,
    required this.keepClear,
  });

  /// No islands at all.
  Archipelago.empty(this.size)
    : seed = 0,
      islets = const [],
      gulls = const [],
      free = const [],
      keepClear = const [];

  final Size size;
  final int seed;
  final List<Islet> islets;
  final List<Gull> gulls;

  /// The open stretches the islands were placed in (for tests).
  final List<Rect> free;

  /// What the islands were planned around.
  final List<Rect> keepClear;

  /// Water left between an island's lagoon and anything kept clear.
  static const margin = 3.0;

  /// The narrowest visible strip worth putting an island in.
  static const narrowest = 24.0;

  /// The smallest and the largest an island can be (see [Islet.reachX]).
  static const smallestReach = 12.0;
  static const largestReach = 130.0;

  /// The most islands on one screen. (A scene much bigger than a screen,
  /// the strip of sea round an Admiral board for one, asks for more.)
  static const most = 14;

  /// Plans the islands for a screen of [size].
  ///
  /// [keepClear] are the rectangles nothing may be drawn over: the board,
  /// the counter, the buttons. [spill] is how far islands may reach past
  /// each edge of the screen (so that some lie half out of the picture);
  /// it should be zero on any side that is not the edge of the window.
  /// [most] is the most islands there may be.
  factory Archipelago.plan({
    required Size size,
    required List<Rect> keepClear,
    required int seed,
    EdgeInsets spill = EdgeInsets.zero,
    int most = Archipelago.most,
  }) {
    // A scene that may hold more islands than a screen is a long shore:
    // it gets more tries per stretch as well, so that they are not few
    // and far between.
    final crowd = most / Archipelago.most;
    if (size.isEmpty) return Archipelago.empty(size);
    final screen = Offset.zero & size;
    final domain = Rect.fromLTRB(
      -spill.left,
      -spill.top,
      size.width + spill.right,
      size.height + spill.bottom,
    );
    final keep = [
      for (final rect in keepClear)
        if (!rect.isEmpty && rect.inflate(margin).overlaps(domain))
          rect.inflate(margin),
    ];
    final free =
        [
          for (final area in freeRects(domain, keep))
            if (_shortSide(area.intersect(screen)) >= narrowest) area,
        ]..sort(
          (a, b) => _visibleArea(b, screen).compareTo(_visibleArea(a, screen)),
        );

    final islets = <Islet>[];
    for (final (index, area) in free.indexed) {
      // Each stretch of open water has its own run of random numbers, so
      // that a change in one does not reshuffle the islands in the others.
      final random = _mixed(stableHash('$seed/$index'));
      final short = math.min(area.width, area.height);
      final long = math.max(area.width, area.height);
      final cap = math.min(largestReach, short / 2);
      if (cap < smallestReach) continue;
      // A narrow strip takes a row of long cays; a wide stretch takes a
      // few big islands and then smaller ones in between.
      final strip = long > short * 3;
      final tries = strip
          ? (long / (cap * 3.4) * crowd).round().clamp(2, (10 * crowd).round())
          : (area.width * area.height / (cap * cap * 1.3)).round().clamp(3, 14);
      // Tries to put an island of this size at this place; false if it
      // would not show, or would run into another.
      bool place(Offset center, double reachX, double reachY, int isletSeed) {
        final islet = Islet(
          center: center,
          reachX: reachX,
          reachY: reachY,
          seed: isletSeed,
        );
        // Enough of its land has to be in the picture to read as an island.
        final land = Rect.fromCenter(
          center: center,
          width: islet.landX * 2,
          height: islet.landY * 2,
        );
        final seen = land.intersect(screen);
        if (seen.width < math.min(land.width, 18) ||
            seen.height < math.min(land.height, 18)) {
          return false;
        }
        // Lagoons may touch; islands keep apart.
        final own = islet.bounds.deflate(math.min(reachX, reachY) * 0.12);
        if (islets.any((other) => other.bounds.overlaps(own))) return false;
        islets.add(islet);
        return true;
      }

      var placed = 0;
      for (var t = 0; t < tries && islets.length < most; t++) {
        // Every try draws the same count of random numbers, whether or not
        // its island is kept: a small change in the layout then moves the
        // islands a little instead of reshuffling them.
        final shrink =
            _lerp(1, strip ? 0.82 : 0.34, t / tries) *
            ((strip ? 0.9 : 0.8) + (strip ? 0.1 : 0.2) * random.nextDouble());
        final stretch =
            (strip ? 1.5 : 1.05) + (strip ? 2.3 : 1.1) * random.nextDouble();
        final u = random.nextDouble();
        final v = random.nextDouble();
        final isletSeed = random.nextInt(1 << 16);

        final across = math.max(smallestReach, cap * shrink);
        final along = math.min(
          math.min(across * stretch, long / 2),
          largestReach * 1.25,
        );
        final wide = area.width >= area.height;
        final reachX = wide ? along : across;
        final reachY = wide ? across : along;
        final center = Offset(
          _lerp(area.left + reachX, area.right - reachX, u),
          _lerp(area.top + reachY, area.bottom - reachY, v),
        );
        if (place(center, reachX, reachY, isletSeed)) placed++;
      }
      // Chance should not leave a stretch of open water empty: if it has,
      // one island goes in the middle of the part that can be seen.
      final visible = area.intersect(screen);
      for (final size in const [0.9, 0.62]) {
        if (placed > 0 || islets.length >= most) break;
        final across = math.max(smallestReach, cap * size);
        final wide = visible.width >= visible.height;
        final along = math.min(
          across * 1.8,
          (wide ? visible.width : visible.height) / 2,
        );
        if (along < across) continue;
        final reachX = wide ? along : across;
        final reachY = wide ? across : along;
        // (In the middle of what shows, but wholly inside the stretch.)
        final center = Offset(
          visible.center.dx.clamp(area.left + reachX, area.right - reachX),
          visible.center.dy.clamp(area.top + reachY, area.bottom - reachY),
        );
        if (place(center, reachX, reachY, random.nextInt(1 << 16))) placed++;
      }
    }

    // The biggest islands that are well in view get the lighthouse and
    // the hut; gulls wheel over the biggest.
    final bySize = [...islets]
      ..sort((a, b) => _showing(b, screen).compareTo(_showing(a, screen)));
    final featured = <Islet, IsletFeature>{};
    final wanted = [IsletFeature.lighthouse, IsletFeature.hut];
    for (final islet in bySize) {
      if (wanted.isEmpty) break;
      if (islet.landSize < 13 || !screen.contains(islet.center)) continue;
      featured[islet] = wanted.removeAt(0);
    }
    final finished = [
      for (final islet in islets)
        Islet(
          center: islet.center,
          reachX: islet.reachX,
          reachY: islet.reachY,
          seed: islet.seed,
          feature: featured[islet] ?? IsletFeature.none,
        ),
    ];
    final gulls = <Gull>[];
    for (final islet in bySize.take(3)) {
      if (islet.landSize < 8 || !screen.overlaps(islet.bounds.deflate(4))) {
        continue;
      }
      final span = (islet.landSize * 0.36).clamp(5.5, 9.5);
      for (var k = 0; k < (islet.landSize > 22 ? 2 : 1); k++) {
        final room = 0.82 - 0.2 * k;
        gulls.add(
          Gull(
            center: islet.center,
            radiusX: math.max(0, islet.reachX * room - span),
            radiusY: math.max(0, islet.reachY * room - span),
            start: islet.chance(40 + k) * math.pi * 2,
            speed: (0.22 + 0.16 * islet.chance(50 + k)) * (k.isEven ? 1 : -1),
            span: span,
          ),
        );
      }
    }
    return Archipelago._(
      size: size,
      seed: seed,
      islets: finished,
      gulls: gulls,
      free: free,
      keepClear: List.unmodifiable(keepClear),
    );
  }

  /// Every largest rectangle inside [domain] that touches none of [keep]
  /// (rectangles that only share an edge do not count as touching).
  static List<Rect> freeRects(Rect domain, List<Rect> keep) {
    final blocks = [
      for (final rect in keep)
        if (rect.overlaps(domain)) rect.intersect(domain),
    ];
    final xs = <double>{domain.left, domain.right};
    final ys = <double>{domain.top, domain.bottom};
    for (final block in blocks) {
      xs
        ..add(block.left)
        ..add(block.right);
      ys
        ..add(block.top)
        ..add(block.bottom);
    }
    final across = xs.toList()..sort();
    final down = ys.toList()..sort();
    bool open(Rect rect) => !blocks.any((block) => block.overlaps(rect));
    const nudge = 0.01;
    final found = <Rect>[];
    for (var l = 0; l < across.length; l++) {
      for (var r = l + 1; r < across.length; r++) {
        for (var t = 0; t < down.length; t++) {
          for (var b = t + 1; b < down.length; b++) {
            final rect = Rect.fromLTRB(across[l], down[t], across[r], down[b]);
            if (!open(rect)) continue;
            // The largest of its kind: it can not grow on any side.
            final grows =
                (rect.left > domain.left &&
                    open(
                      Rect.fromLTRB(
                        rect.left - nudge,
                        rect.top,
                        rect.left,
                        rect.bottom,
                      ),
                    )) ||
                (rect.right < domain.right &&
                    open(
                      Rect.fromLTRB(
                        rect.right,
                        rect.top,
                        rect.right + nudge,
                        rect.bottom,
                      ),
                    )) ||
                (rect.top > domain.top &&
                    open(
                      Rect.fromLTRB(
                        rect.left,
                        rect.top - nudge,
                        rect.right,
                        rect.top,
                      ),
                    )) ||
                (rect.bottom < domain.bottom &&
                    open(
                      Rect.fromLTRB(
                        rect.left,
                        rect.bottom,
                        rect.right,
                        rect.bottom + nudge,
                      ),
                    ));
            if (!grows) found.add(rect);
          }
        }
      }
    }
    return found;
  }

  static double _shortSide(Rect rect) => rect.width <= 0 || rect.height <= 0
      ? 0
      : math.min(rect.width, rect.height);

  static double _visibleArea(Rect rect, Rect screen) {
    final seen = rect.intersect(screen);
    return seen.width <= 0 || seen.height <= 0 ? 0 : seen.width * seen.height;
  }

  static double _showing(Islet islet, Rect screen) =>
      _visibleArea(islet.bounds, screen);
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// A run of random numbers for [seed], the same everywhere. The first few
/// are thrown away: seeds that are close together start out alike.
SeededRandom _mixed(int seed) {
  final random = SeededRandom(seed);
  for (var k = 0; k < 4; k++) {
    random.nextUint32();
  }
  return random;
}
