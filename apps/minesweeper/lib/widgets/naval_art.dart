import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the sea moves on its own (waves, bobbing, the radar turning).
///
/// It is on in the real game. The automated tests switch it off (see
/// `test/flutter_test_config.dart`), because a sea that never stops moving
/// never lets a test "wait until nothing moves". Players who ask for less
/// motion get a still sea whatever this says.
/// The layout of the picture `NavalArt.paintBlastSheet` draws: four
/// square tiles in a row.
abstract final class BlastSheet {
  /// The side of each tile, in pixels.
  static const tile = 96;
  static const count = 4;
  static const fire = 0;
  static const ring = 1;
  static const smoke = 2;
  static const spray = 3;

  /// How thick the shock ring is drawn, as a share of its tile.
  static const ringWidth = 0.03;
}

class NavalMotion {
  const NavalMotion._();

  static bool ambient = true;
}

/// The clock behind everything that moves on its own: it counts the
/// seconds the sea has been moving, and whoever draws the sea listens to
/// [time].
///
/// It looks after the phone as well:
///
/// * It only asks for about thirty pictures a second. Waves are slow, and
///   that is half the work of sixty. Every clock moves on at the same
///   moments (they share the phone's own time), so two things that move
///   on one screen are drawn together, not on alternate frames.
/// * It watches how long the pictures really take. On a phone that can not
///   keep up (fewer than about twenty a second, for a few seconds running)
///   it stops the sea for good, so the game itself stays quick to the
///   touch. Explosions and the like do not depend on it.
class SeaClock {
  SeaClock(TickerProvider vsync) {
    _ticker = vsync.createTicker(_onTick);
  }

  /// Seconds of motion so far. 0 means the sea has never moved (and is
  /// drawn still).
  final ValueNotifier<double> time = ValueNotifier(0);

  /// The longest a picture may take, on average, before the sea is
  /// stopped.
  static const slowestFrame = 0.05;

  /// How many pictures are watched before deciding.
  static const patience = 90;

  late final Ticker _ticker;
  double _before = 0;
  double _lastTick = 0;
  int _lastBeat = -1;

  /// A beat is a thirtieth of a second of the phone's own time.
  static const _beat = 33333;
  double _typicalFrame = 0.02;
  int _watched = 0;
  bool _gaveUp = false;

  /// True once this phone has proved too slow for a moving sea.
  bool get gaveUp => _gaveUp;
  bool get isRunning => _ticker.isActive;

  /// Starts or stops the motion. Starting again carries on from where it
  /// stopped.
  void run(bool on) {
    if (on && !_gaveUp && NavalMotion.ambient) {
      if (_ticker.isActive) return;
      _lastTick = 0;
      _lastBeat = -1;
      _watched = 0;
      _ticker.start();
    } else if (_ticker.isActive) {
      _before = time.value;
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / 1e6;
    final gap = seconds - _lastTick;
    _lastTick = seconds;
    if (gap > 0 && gap < 1) {
      _typicalFrame = _typicalFrame * 0.94 + gap * 0.06;
      if (++_watched > patience && _typicalFrame > slowestFrame) {
        // This phone is struggling: leave the sea still from here on.
        _gaveUp = true;
        _before = time.value;
        _ticker.stop();
        return;
      }
    }
    final beat =
        SchedulerBinding.instance.currentFrameTimeStamp.inMicroseconds ~/ _beat;
    if (beat == _lastBeat) return;
    _lastBeat = beat;
    time.value = _before + seconds + 0.01;
  }

  void dispose() {
    _ticker.dispose();
    time.dispose();
  }
}

/// The colors of the sea and everything on it. The water is sea blue with
/// a tint of the player's color theme, so the board still matches the rest
/// of the game; steel, fire and foam are the same in every theme.
class NavalPalette {
  NavalPalette.of(CalmColors c)
    : abyss = _sea(c.background, _oceanAbyss),
      deepWater = _sea(Color.lerp(c.surface, c.surfaceHigh, 0.8)!, _oceanDeep),
      deepWaterLow = _sea(
        Color.lerp(c.surface, c.surfaceHigh, 0.3)!,
        _oceanDeepLow,
      ),
      deepMark = _sea(Color.lerp(c.surfaceHigh, c.boxLine, 0.6)!, _oceanMark),
      shallowWater = _sea(
        Color.alphaBlend(
          c.accent.withValues(alpha: 0.22),
          Color.lerp(c.surfaceHigh, c.boxLine, 0.35)!,
        ),
        _oceanShallow,
      ),
      shallowLight = _sea(
        Color.alphaBlend(
          c.accent.withValues(alpha: 0.34),
          Color.lerp(c.surfaceHigh, c.boxLine, 0.6)!,
        ),
        _oceanShallowLight,
      ),
      line = _sea(c.gridLine, _oceanDeep),
      frame = c.boxLine,
      plate = Color.lerp(c.surface, c.surfaceHigh, 0.55)!,
      plateLight = Color.lerp(c.surfaceHigh, c.boxLine, 0.35)!,
      plateDark = Color.lerp(c.surface, c.background, 0.5)!,
      rivet = Color.lerp(c.boxLine, c.textMuted, 0.4)!,
      sonar = c.accent,
      text = c.text,
      textMuted = c.textMuted,
      background = c.background,
      danger = c.error;

  // ---- Water ---------------------------------------------------------------

  // Caribbean turquoise. The theme still tints it, but the water stays
  // sunny aqua rather than navy.
  static const _oceanAbyss = Color(0xFF0A6A78);
  static const _oceanDeep = Color(0xFF0E8A9A);
  static const _oceanDeepLow = Color(0xFF0C7C8A);
  static const _oceanMark = Color(0xFF6ED4D0);
  static const _oceanShallow = Color(0xFF1FB8B4);
  static const _oceanShallowLight = Color(0xFF5EDCD4);

  /// How much of the sea's color is sea blue rather than the theme's.
  static const _oceanShare = 0.74;

  static Color _sea(Color fromTheme, Color ocean) =>
      Color.lerp(fromTheme, ocean, _oceanShare)!;

  /// The brightest that cleared water gets (next to the ship, where the
  /// sea is lit). Numbers have to be readable on this.
  late final Color litWater = Color.alphaBlend(
    shallowLight.withValues(alpha: seaLight),
    shallowWater,
  );

  /// How strongly the water is lit around the ship, and how much it
  /// darkens towards the edges of the board.
  static const seaLight = 0.22;
  static const seaShade = 0.12;

  /// The gaps between tiles of deep water.
  final Color abyss;

  /// The sea around the board, out to the islands.
  late final Color openSea = Color.lerp(abyss, deepWater, 0.72)!;

  /// Water nobody has swept yet (the top of the gradient).
  final Color deepWater;

  /// The same, further down the board.
  final Color deepWaterLow;

  /// The small wave marks on deep water.
  final Color deepMark;

  /// Cleared water.
  final Color shallowWater;

  /// Cleared water where the light catches it.
  final Color shallowLight;
  final Color line;
  final Color frame;

  // ---- Panels ("hull plate") ----------------------------------------------

  final Color plate;
  final Color plateLight;
  final Color plateDark;
  final Color rivet;

  /// Sonar rings, pings and the radar.
  final Color sonar;
  final Color text;
  final Color textMuted;
  final Color background;
  final Color danger;

  // ---- Steel, paint, fire: the same in every theme --------------------------

  // Naval grey: a light hull, a darker deck, lighter upperworks.
  final Color hullLight = const Color(0xFFCAD1D9);
  final Color hullMid = const Color(0xFFA0A9B3);
  final Color hullDark = const Color(0xFF6F7985);
  final Color hullEdge = const Color(0xFF2C343F);
  final Color deck = const Color(0xFF7D8792);
  final Color deckLine = const Color(0xFF58626E);
  final Color flightDeck = const Color(0xFF68727E);
  final Color house = const Color(0xFFADB6C0);
  final Color houseTop = const Color(0xFFD0D6DC);
  final Color glass = const Color(0xFF14202F);
  final Color gun = const Color(0xFF434D5A);
  final Color funnel = const Color(0xFF1C232C);
  final Color primer = const Color(0xFFC6A65E);

  /// White paint: deck markings and the ship's number.
  final Color marking = const Color(0xFFF1F3F5);
  final Color radome = const Color(0xFFEEF1F4);

  /// The ship's boats.
  final Color boat = const Color(0xFFE58A3C);

  /// The black band at the waterline and the red paint below it.
  final Color bootTop = const Color(0xFF12171E);
  final Color antifoul = const Color(0xFF7A3230);

  final Color mineLight = const Color(0xFF9AA5B8);
  final Color mineDark = const Color(0xFF0E1420);
  final Color mineHorn = const Color(0xFFA9B3C4);
  final Color chain = const Color(0xFF6A768C);

  final Color buoyRed = const Color(0xFFE2635C);
  final Color buoyWhite = const Color(0xFFF4F0E9);
  final Color pennant = const Color(0xFFE8C36A);
  final Color lamp = const Color(0xFFFFE9A6);

  final Color foam = const Color(0xFFEAF5F7);
  final Color fireCore = const Color(0xFFFFF6DC);
  final Color fireMid = const Color(0xFFFFC76E);
  final Color fireOuter = const Color(0xFFF07A45);
  final Color ember = const Color(0xFFF2A65A);
  final Color smoke = const Color(0xFF3F4757);
  final Color portLight = const Color(0xFFF2675F);
  final Color starboardLight = const Color(0xFF7FE0A0);

  /// A steel ball lit from the top left, drawn in a circle of radius 1
  /// (the canvas is scaled to the mine's size).
  late final Paint mineBall = Paint()
    ..shader = ui.Gradient.radial(
      const Offset(-0.34, -0.38),
      1.45,
      [mineLight, const Color(0xFF3A4458), mineDark],
      const [0, 0.5, 1],
    );

  /// The same for the mine that was hit: glowing.
  late final Paint mineBallHot = Paint()
    ..shader = ui.Gradient.radial(
      const Offset(-0.3, -0.34),
      1.45,
      [fireMid, fireOuter, const Color(0xFF5A1F1C)],
      const [0, 0.45, 1],
    );

  Rect? _hullRect;
  Paint? _hullPaint;

  /// Grey paint for the hull's sides in the cell [rect]: lit on the port
  /// side and in shade to starboard.
  Paint hullPaint(Rect rect) {
    if (_hullRect != rect) {
      _hullRect = rect;
      _hullPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(rect.center.dx - rect.width * 0.27, rect.center.dy),
          Offset(rect.center.dx + rect.width * 0.27, rect.center.dy),
          [hullLight, hullMid, hullDark],
          const [0, 0.5, 1],
        );
    }
    return _hullPaint!;
  }

  /// The least contrast a sonar number has against the brightest cleared
  /// water ([litWater]), as a WCAG contrast ratio.
  static const numberContrast = 3.6;

  final Map<int, Color> _numbers = {};

  /// The color of a sonar number. Each number has its own; the digit
  /// itself carries the meaning, so nothing depends on telling the colors
  /// apart. Each is lightened as far as it takes to stand out from the
  /// water by [numberContrast].
  Color number(int n) => _numbers[n] ??= () {
    final base = switch (n) {
      1 => sonar,
      2 => const Color(0xFFA8DC8F),
      3 => pennant,
      4 => const Color(0xFFF0A07A),
      5 => const Color(0xFFE59AD8),
      6 => const Color(0xFF8CC4F2),
      7 => text,
      _ => const Color(0xFFC3CAD8),
    };
    Color towards(Color target) {
      var color = base;
      for (var k = 1; k <= 20; k++) {
        if (contrast(color, litWater) >= numberContrast) return color;
        color = Color.lerp(base, target, k / 20)!;
      }
      return color;
    }

    final light = towards(Colors.white);
    if (contrast(light, litWater) >= numberContrast) return light;
    // Bright tropical water needs dark digits, not paler ones.
    return towards(const Color(0xFF102028));
  }();

  /// The WCAG contrast ratio between two colors (1 = none, 21 = black on
  /// white).
  static double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }
}

/// A cheap, repeatable "random" number between 0 and 1 for [seed] and
/// [salt]. Explosions and waves use it so they look scattered but are the
/// same every time (and need no state).
double scatter(int seed, int salt) {
  var x = (seed * 374761393 + salt * 668265263) & 0x7FFFFFFF;
  x = ((x ^ (x >> 13)) * 1274126177) & 0x7FFFFFFF;
  return ((x ^ (x >> 16)) & 0xFFFF) / 0xFFFF;
}

/// Draws the game's pieces. Everything is made here from simple shapes:
/// there are no image files.
class NavalArt {
  const NavalArt._();

  // ---- The ship --------------------------------------------------------------

  /// The warship from above, bow up, filling [rect] (one cell wide, three
  /// long): a destroyer with a fine bow, a gun forward, missile hatches,
  /// a stepped superstructure with mast and funnels, boats amidships and
  /// a flight deck aft.
  ///
  /// [time] (seconds) makes it bob, turns the radar and moves the foam; 0
  /// draws it still. [damage] runs from 0 (afloat) to 1 (wrecked, with
  /// smoke). [patched] adds the repair plate it carries after an extra
  /// life. [sail] (0-1) moves it ahead with a wake, for the all-clear.
  ///
  /// She has a lot of detail, and on a board she is drawn on every frame
  /// as she bobs. [still] and [wreck] are pictures of her made ahead of
  /// time with [paintShipStill] (afloat, and wrecked); given them, a
  /// frame costs one picture instead of some eighty shapes.
  static void paintShip(
    Canvas canvas,
    Rect rect,
    NavalPalette p, {
    double time = 0,
    double damage = 0,
    bool patched = false,
    double sail = 0,
    ui.Image? still,
    ui.Image? wreck,
  }) {
    final w = rect.width;
    final cx = rect.center.dx;
    final cy = rect.center.dy;
    final moving = time != 0 && damage <= 0;

    canvas.save();
    if (sail > 0) canvas.translate(0, -sail * w * 0.42);
    if (moving) {
      // A gentle roll on the swell.
      canvas.translate(cx, cy + math.sin(time * 1.3) * w * 0.018);
      canvas.rotate(math.sin(time * 0.9) * 0.012);
      final swell = 1 + math.sin(time * 1.1 + 1) * 0.007;
      canvas.scale(swell);
      canvas.translate(-cx, -cy);
    }

    final hull = _hullPath(rect);
    void body({required double time, double wear = 0}) {
      final ready = wear <= 0 ? still : (wear >= 1 ? wreck : null);
      if (ready != null) {
        canvas.drawImageRect(
          ready,
          Rect.fromLTWH(0, 0, ready.width.toDouble(), ready.height.toDouble()),
          rect,
          Paint()..filterQuality = FilterQuality.medium,
        );
      } else {
        _paintShipStill(
          canvas,
          rect,
          p,
          hull,
          wear: wear,
          patched: patched && wear <= 0,
        );
      }
      _paintShipLive(canvas, rect, p, time: time, wear: wear);
    }

    if (damage < 1) {
      _paintWash(canvas, rect, p, hull, time: time, strength: 1 - damage);
    }
    // Under way: the wake opens out behind the stern.
    if (sail > 0) {
      final stern = rect.top + rect.height * _sternAt;
      final wake = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.2, w * 0.05);
      for (final side in const [-1.0, 1.0]) {
        for (var k = 0; k < 3; k++) {
          final reach = w * (0.5 + 0.42 * k) * sail;
          canvas.drawLine(
            Offset(cx + side * w * 0.19, stern),
            Offset(cx + side * (w * 0.19 + reach * 0.75), stern + reach * 0.9),
            wake..color = p.foam.withValues(alpha: (0.5 - 0.13 * k) * sail),
          );
        }
      }
    }

    if (damage <= 0) {
      body(time: time);
    } else {
      // Broken amidships: the two halves drift and turn apart.
      final gap = damage * w * 0.075;
      final wide = rect.inflate(w);
      for (final (clip, shift, turn) in [
        (
          Rect.fromLTRB(wide.left, wide.top, wide.right, cy - gap * 0.25),
          Offset(-gap * 0.9, -gap),
          -0.10 * damage,
        ),
        (
          Rect.fromLTRB(wide.left, cy + gap * 0.25, wide.right, wide.bottom),
          Offset(gap * 0.9, gap),
          0.13 * damage,
        ),
      ]) {
        canvas.save();
        canvas.clipRect(clip);
        canvas.translate(cx + shift.dx, cy + shift.dy);
        canvas.rotate(turn);
        canvas.translate(-cx, -cy);
        body(time: 0, wear: damage);
        canvas.restore();
      }
      // Fire along the break, flickering.
      for (final (k, dx, r) in [
        (0, -0.15, 0.06),
        (1, 0.0, 0.085),
        (2, 0.15, 0.055),
      ]) {
        final flicker = time == 0
            ? 1.0
            : 0.75 + 0.25 * math.sin(time * 11 + k * 2.1);
        canvas.drawCircle(
          Offset(cx + w * dx, cy),
          w * r * flicker,
          Paint()..color = p.fireOuter.withValues(alpha: 0.9 * damage),
        );
        canvas.drawCircle(
          Offset(cx + w * dx, cy),
          w * r * 0.55 * flicker,
          Paint()..color = p.fireMid.withValues(alpha: 0.95 * damage),
        );
      }
      paintSmoke(
        canvas,
        Offset(cx, cy),
        w,
        p,
        time: time,
        strength: damage,
        seed: 7,
      );
    }
    canvas.restore();
  }

  /// Half the ship's beam, as a share of the width of her cell. She is
  /// four and a half times as long as she is wide. A real destroyer is
  /// nearer nine, but she has three cells to fill, and a truer hull would
  /// be a sliver on the smallest boards.
  static const _halfBeam = 0.3;

  /// Everything on deck is laid out across a hull 0.52 cells wide and
  /// stretched to the beam she has.
  static const _acrossScale = _halfBeam / 0.26;

  /// Where the stem and the transom are, as shares of the cell's length.
  /// The room left over at each end is for the bow wave and the wake.
  static const _stemAt = 0.03;
  static const _sternAt = 0.925;

  /// The outline of the hull from above: a sharp stem, a long fine entry
  /// that reaches full beam a little forward of amidships, and a transom
  /// stern. [inset] shrinks it evenly and [bow] draws the bow back
  /// further: together they give the deck that lies inside the flared
  /// bow.
  static Path _hullPath(Rect rect, {double inset = 0, double bow = 0}) {
    final w = rect.width;
    final h = rect.height;
    final cx = rect.center.dx;
    final hb = w * _halfBeam - inset;
    final top = rect.top + h * _stemAt + inset * 2 + bow;
    final bottom = rect.top + h * _sternAt - inset;
    final full = rect.top + h * 0.4;
    final entry = full - top;
    final run = bottom - full;
    return Path()
      ..moveTo(cx, top)
      ..cubicTo(
        cx + hb * 0.3,
        top + entry * 0.3,
        cx + hb,
        top + entry * 0.55,
        cx + hb,
        full,
      )
      ..cubicTo(
        cx + hb,
        full + run * 0.55,
        cx + hb * 0.97,
        bottom - run * 0.12,
        cx + hb * 0.8,
        bottom,
      )
      ..lineTo(cx - hb * 0.8, bottom)
      ..cubicTo(
        cx - hb * 0.97,
        bottom - run * 0.12,
        cx - hb,
        full + run * 0.55,
        cx - hb,
        full,
      )
      ..cubicTo(
        cx - hb,
        top + entry * 0.55,
        cx - hb * 0.3,
        top + entry * 0.3,
        cx,
        top,
      )
      ..close();
  }

  /// White water round the hull: the bow wave peeling away from the stem
  /// on both sides, a thin wash along her sides and the churn astern.
  static void _paintWash(
    Canvas canvas,
    Rect rect,
    NavalPalette p,
    Path hull, {
    required double time,
    required double strength,
  }) {
    final w = rect.width;
    final h = rect.height;
    final cx = rect.center.dx;
    final hb = w * _halfBeam;
    final stem = rect.top + h * _stemAt;
    final stern = rect.top + h * _sternAt;
    final foam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // The wash along her sides.
    canvas.drawPath(
      hull,
      foam
        ..color = p.foam.withValues(alpha: 0.26 * strength)
        ..strokeWidth = math.max(1, w * 0.05),
    );
    // The bow wave: white water piled up against the bow, an arm of
    // foam trailing away from each shoulder, and a crest that spreads out
    // from it and fades.
    final spread = time == 0 ? 0.4 : (time * 0.33) % 1;
    final entry = h * (0.4 - _stemAt);
    canvas.drawPath(
      Path()
        ..moveTo(cx, stem - h * 0.012)
        ..cubicTo(
          cx + hb * 0.3 + w * 0.075,
          stem + entry * 0.26,
          cx + hb + w * 0.06,
          stem + entry * 0.55,
          cx + hb,
          stem + entry * 0.92,
        )
        ..lineTo(cx - hb, stem + entry * 0.92)
        ..cubicTo(
          cx - hb - w * 0.06,
          stem + entry * 0.55,
          cx - hb * 0.3 - w * 0.075,
          stem + entry * 0.26,
          cx,
          stem - h * 0.012,
        )
        ..close(),
      Paint()..color = p.foam.withValues(alpha: 0.55 * strength),
    );
    for (final side in const [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(cx + side * hb * 0.72, stem + h * 0.13)
          ..quadraticBezierTo(
            cx + side * (hb + w * 0.03),
            stem + h * 0.2,
            cx + side * (hb + w * 0.1),
            stem + h * 0.31,
          ),
        foam
          ..color = p.foam.withValues(alpha: 0.42 * strength)
          ..strokeWidth = math.max(1, w * 0.036),
      );
      canvas.drawPath(
        Path()
          ..moveTo(cx + side * hb * 0.5, stem + h * 0.07)
          ..quadraticBezierTo(
            cx + side * (hb + w * 0.04 * spread),
            stem + h * 0.16,
            cx + side * (hb + w * (0.13 + 0.09 * spread)),
            stem + h * (0.3 + 0.08 * spread),
          ),
        foam
          ..color = p.foam.withValues(alpha: 0.34 * (1 - spread) * strength)
          ..strokeWidth = math.max(0.8, w * 0.026),
      );
    }
    // The churn astern, and the two edges of the wake.
    final churn = Paint();
    for (var k = 0; k < 5; k++) {
      final life = time == 0 ? 0.15 + k * 0.17 : (time * 0.45 + k / 5) % 1;
      canvas.drawCircle(
        Offset(
          cx + w * (scatter(k, 31) - 0.5) * 0.3,
          stern + h * (0.002 + 0.065 * life),
        ),
        w * (0.035 + 0.04 * life),
        churn
          ..color = p.foam.withValues(
            alpha: 0.5 * math.sin(math.pi * life) * strength,
          ),
      );
    }
    for (final side in const [-1.0, 1.0]) {
      canvas.drawLine(
        Offset(cx + side * hb * 0.82, stern - h * 0.004),
        Offset(cx + side * (hb + w * 0.05), stern + h * 0.068),
        foam
          ..color = p.foam.withValues(alpha: 0.3 * strength)
          ..strokeWidth = math.max(0.8, w * 0.028),
      );
    }
  }

  /// The ship's number, "71", as painted on her side and on the flight
  /// deck: [height] tall with its top left corner at [at].
  static void paintHullNumber(
    Canvas canvas,
    Offset at,
    double height,
    Paint stroke,
  ) {
    Offset point(double x, double y) => at + Offset(x, y) * height;
    canvas.drawPath(
      Path()
        ..moveTo(point(0, 0).dx, point(0, 0).dy)
        ..lineTo(point(0.52, 0).dx, point(0.52, 0).dy)
        ..lineTo(point(0.18, 1).dx, point(0.18, 1).dy)
        ..moveTo(point(0.74, 0.3).dx, point(0.74, 0.3).dy)
        ..lineTo(point(1.02, 0).dx, point(1.02, 0).dy)
        ..lineTo(point(1.02, 1).dx, point(1.02, 1).dy),
      stroke,
    );
  }

  /// Everything about the ship that never moves (all but her radar and
  /// her lights), filling [rect], for keeping as a picture: see
  /// [paintShip]. [wrecked] draws her burnt out.
  static void paintShipStill(
    Canvas canvas,
    Rect rect,
    NavalPalette p, {
    bool patched = false,
    bool wrecked = false,
  }) => _paintShipStill(
    canvas,
    rect,
    p,
    _hullPath(rect),
    wear: wrecked ? 1 : 0,
    patched: patched && !wrecked,
  );

  /// How many times the ship has been drawn shape by shape (rather than
  /// from a ready-made picture). Tests use it to check that a bobbing
  /// ship is not drawn afresh on every frame.
  @visibleForTesting
  static int shipsDrawnInFull = 0;

  /// Hull, deck and everything on it, bow to stern. [wear] (0-1) darkens
  /// it all for the wreck.
  static void _paintShipStill(
    Canvas canvas,
    Rect rect,
    NavalPalette p,
    Path hull, {
    double wear = 0,
    bool patched = false,
  }) {
    shipsDrawnInFull++;
    final w = rect.width;
    final h = rect.height;
    final cx = rect.center.dx;
    final hb = w * _halfBeam;
    // Across the ship in cell widths from her centre line, and along her
    // as a share of the cell's length.
    double x(double across) => cx + w * across * _acrossScale;
    double y(double along) => rect.top + h * along;
    Color worn(Color c) =>
        wear <= 0 ? c : Color.lerp(c, p.mineDark, wear * 0.74)!;
    Paint fill(Color c) => Paint()..color = worn(c);
    Paint stroke(Color c, double width, {double alpha = 1}) => Paint()
      ..color = worn(c).withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, w * width)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // A shape given by its starboard side from forward to aft; the port
    // side mirrors it.
    Path mirrored(List<(double, double)> starboard) {
      final path = Path()..moveTo(x(starboard.first.$1), y(starboard.first.$2));
      for (final (across, along) in starboard.skip(1)) {
        path.lineTo(x(across), y(along));
      }
      for (final (across, along) in starboard.reversed) {
        path.lineTo(x(-across), y(along));
      }
      return path..close();
    }

    // Anything that stands up from the deck throws a short shadow, away
    // from the light (which comes from the top left, as on the mines).
    final lift = Offset(w * 0.03, w * 0.04);
    final shade = Paint()..color = Colors.black.withValues(alpha: 0.3);
    void raised(Path shape, Color color) {
      if (wear <= 0) canvas.drawPath(shape.shift(lift), shade);
      canvas.drawPath(shape, fill(color));
    }

    // ---- Her shadow on the water, soft at the edge -------------------------
    if (wear <= 0) {
      final cy = rect.center.dy;
      for (final (grow, alpha) in const [(1.0, 0.2), (1.1, 0.1)]) {
        canvas.save();
        canvas.translate(cx + w * 0.06, cy + w * 0.085);
        canvas.scale(grow, 1 + (grow - 1) * 0.4);
        canvas.translate(-cx, -cy);
        canvas.drawPath(
          hull,
          Paint()..color = const Color(0xFF02101E).withValues(alpha: alpha),
        );
        canvas.restore();
      }
    }

    // ---- Hull: grey paint, lit from port ----------------------------------
    canvas.drawPath(hull, wear <= 0 ? p.hullPaint(rect) : fill(p.hullDark));
    canvas.drawPath(hull, stroke(p.hullEdge, 0.02));

    // ---- The weather deck, inside the flare of the bow ---------------------
    final deck = _hullPath(rect, inset: w * 0.03, bow: w * 0.05);
    canvas.drawPath(deck, fill(p.deck));
    canvas.save();
    canvas.clipPath(deck);
    // The flight deck aft, in darker non-slip paint.
    canvas.drawRect(
      Rect.fromLTRB(cx - hb, y(0.805), cx + hb, y(1)),
      fill(p.flightDeck),
    );
    // Seams between the deck plates.
    final seam = stroke(p.deckLine, 0.012, alpha: 0.75);
    for (final along in const [0.105, 0.235, 0.318, 0.58, 0.645, 0.805]) {
      canvas.drawLine(
        Offset(cx - hb, y(along)),
        Offset(cx + hb, y(along)),
        seam,
      );
    }
    // Flight deck markings: the landing circle, the line up the middle
    // and her number.
    final marking = stroke(p.marking, 0.016, alpha: 0.85);
    canvas.drawCircle(Offset(cx, y(0.853)), w * 0.1, marking);
    canvas.drawLine(Offset(cx, y(0.812)), Offset(cx, y(0.893)), marking);
    canvas.drawLine(
      Offset(x(-0.05), y(0.853)),
      Offset(x(0.05), y(0.853)),
      marking,
    );
    paintHullNumber(
      canvas,
      Offset(x(-0.05), y(0.897)),
      w * 0.065,
      stroke(p.marking, 0.014, alpha: 0.9),
    );
    canvas.restore();
    // Safety nets folded out along the flight deck.
    final net = stroke(p.houseTop, 0.014, alpha: 0.7);
    for (final along in const [0.825, 0.85, 0.875, 0.9]) {
      for (final side in const [-1.0, 1.0]) {
        canvas.drawLine(
          Offset(x(side * 0.225), y(along)),
          Offset(x(side * 0.248), y(along)),
          net,
        );
      }
    }

    // ---- Foredeck: anchor chains, capstans, breakwater ---------------------
    final chain = stroke(p.hullEdge, 0.014, alpha: 0.85);
    for (final side in const [-1.0, 1.0]) {
      canvas.drawLine(
        Offset(x(side * 0.012), y(0.082)),
        Offset(x(side * 0.036), y(0.126)),
        chain,
      );
      canvas.drawCircle(
        Offset(x(side * 0.04), y(0.132)),
        w * 0.014,
        fill(p.gun),
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(x(-0.095), y(0.162))
        ..lineTo(cx, y(0.144))
        ..lineTo(x(0.095), y(0.162)),
      stroke(p.houseTop, 0.02),
    );

    // ---- The gun: a faceted mount and one long barrel ----------------------
    canvas.drawLine(
      Offset(cx, y(0.2)),
      Offset(cx, y(0.098)),
      stroke(p.gun, 0.036),
    );
    raised(
      mirrored(const [
        (0.028, 0.166),
        (0.075, 0.186),
        (0.075, 0.222),
        (0.045, 0.238),
      ]),
      p.house,
    );
    canvas.drawPath(
      mirrored(const [
        (0.016, 0.178),
        (0.045, 0.191),
        (0.045, 0.217),
        (0.026, 0.227),
      ]),
      fill(p.houseTop),
    );

    // ---- Missile hatches forward of the bridge -----------------------------
    void hatches(double from, double to, double halfWidth, int columns) {
      final cells = Rect.fromLTRB(x(-halfWidth), y(from), x(halfWidth), y(to));
      canvas.drawRect(cells.inflate(w * 0.012), fill(p.house));
      canvas.drawRect(cells, fill(p.gun));
      final grid = stroke(p.house, 0.012, alpha: 0.9);
      for (var k = 1; k < columns; k++) {
        final across = cells.left + cells.width * k / columns;
        canvas.drawLine(
          Offset(across, cells.top),
          Offset(across, cells.bottom),
          grid,
        );
      }
      canvas.drawLine(cells.centerLeft, cells.centerRight, grid);
    }

    hatches(0.256, 0.308, 0.1, 4);

    // ---- Forward superstructure: three levels, each smaller ----------------
    raised(
      mirrored(const [
        (0.1, 0.326),
        (0.186, 0.354),
        (0.186, 0.548),
        (0.14, 0.566),
      ]),
      p.house,
    );
    // The bridge, with wings out to the ship's side and a band of
    // windows round the front.
    raised(
      mirrored(const [
        (0.09, 0.336),
        (0.205, 0.368),
        (0.205, 0.398),
        (0.13, 0.412),
      ]),
      p.houseTop,
    );
    canvas.drawPath(
      Path()
        ..moveTo(x(-0.175), y(0.37))
        ..lineTo(x(-0.082), y(0.3445))
        ..lineTo(x(0.082), y(0.3445))
        ..lineTo(x(0.175), y(0.37)),
      stroke(p.glass, 0.024),
    );
    raised(
      mirrored(const [
        (0.06, 0.402),
        (0.105, 0.42),
        (0.105, 0.468),
        (0.065, 0.484),
      ]),
      Color.lerp(p.house, p.houseTop, 0.45)!,
    );
    // The forward funnel, with its two uptakes.
    raised(
      mirrored(const [
        (0.062, 0.494),
        (0.084, 0.502),
        (0.084, 0.536),
        (0.058, 0.546),
      ]),
      p.gun,
    );
    for (final side in const [-1.0, 1.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x(side * 0.036), y(0.52)),
            width: w * 0.042,
            height: w * 0.078,
          ),
          Radius.circular(w * 0.014),
        ),
        fill(p.funnel),
      );
    }

    // ---- Amidships: missile canisters and the ship's boats -----------------
    final canister = stroke(p.house, 0.036);
    canvas.drawLine(
      Offset(x(-0.085), y(0.588)),
      Offset(x(0.03), y(0.606)),
      canister,
    );
    canvas.drawLine(
      Offset(x(0.085), y(0.588)),
      Offset(x(-0.03), y(0.606)),
      canister,
    );
    for (final side in const [-1.0, 1.0]) {
      // An orange boat in its cradle, and two white life raft canisters.
      final boat = Rect.fromCenter(
        center: Offset(x(side * 0.152), y(0.622)),
        width: w * 0.066,
        height: w * 0.17,
      );
      raised(
        Path()..addRRect(
          RRect.fromRectAndCorners(
            boat,
            topLeft: Radius.circular(w * 0.033),
            topRight: Radius.circular(w * 0.033),
            bottomLeft: Radius.circular(w * 0.012),
            bottomRight: Radius.circular(w * 0.012),
          ),
        ),
        p.boat,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          boat.deflate(w * 0.017),
          Radius.circular(w * 0.02),
        ),
        fill(p.gun),
      );
      for (final along in const [0.578, 0.59]) {
        canvas.drawCircle(
          Offset(x(side * 0.172), y(along)),
          w * 0.013,
          fill(p.radome),
        );
      }
    }

    // ---- Aft superstructure: hangar, funnel, hatches, a defence gun --------
    raised(
      mirrored(const [(0.14, 0.652), (0.182, 0.668), (0.182, 0.798)]),
      p.house,
    );
    canvas.drawPath(
      mirrored(const [(0.115, 0.668), (0.152, 0.68), (0.152, 0.786)]),
      fill(Color.lerp(p.house, p.houseTop, 0.45)!),
    );
    raised(
      mirrored(const [
        (0.05, 0.676),
        (0.07, 0.684),
        (0.07, 0.714),
        (0.048, 0.722),
      ]),
      p.gun,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, y(0.699)),
          width: w * 0.072,
          height: w * 0.066,
        ),
        Radius.circular(w * 0.014),
      ),
      fill(p.funnel),
    );
    hatches(0.734, 0.758, 0.07, 3);
    canvas.drawLine(
      Offset(cx, y(0.778)),
      Offset(cx, y(0.794)),
      stroke(p.gun, 0.02),
    );
    raised(
      Path()..addOval(
        Rect.fromCircle(center: Offset(cx, y(0.776)), radius: w * 0.034),
      ),
      p.radome,
    );

    // The repair plate from the extra life: primer paint and rivets.
    if (patched && wear <= 0) {
      final plate = Rect.fromLTWH(x(-0.262), y(0.568), w * 0.17, h * 0.05);
      canvas.drawRRect(
        RRect.fromRectAndRadius(plate, Radius.circular(w * 0.02)),
        Paint()..color = p.primer,
      );
      final rivet = Paint()..color = p.hullEdge.withValues(alpha: 0.8);
      for (final corner in [
        plate.topLeft,
        plate.topRight,
        plate.bottomLeft,
        plate.bottomRight,
      ]) {
        canvas.drawCircle(
          Offset.lerp(corner, plate.center, 0.28)!,
          w * 0.014,
          rivet,
        );
      }
    }

    // ---- The mast: its yard, aerials and a dome ----------------------------
    final mast = Offset(cx, y(_mastAt));
    canvas.drawLine(
      mast + Offset(-w * 0.17, 0),
      mast + Offset(w * 0.17, 0),
      stroke(p.gun, 0.022),
    );
    final aerial = stroke(p.gun, 0.012, alpha: 0.9);
    for (final side in const [-1.0, 1.0]) {
      canvas.drawLine(
        mast + Offset(side * w * 0.17, 0),
        mast + Offset(side * w * 0.2, w * 0.09),
        aerial,
      );
      canvas.drawLine(
        mast + Offset(side * w * 0.09, 0),
        mast + Offset(side * w * 0.11, -w * 0.06),
        aerial,
      );
    }
    canvas.drawCircle(Offset(cx, y(0.418)), w * 0.03, fill(p.radome));
  }

  /// Where the mast stands, as a share of the cell's length.
  static const _mastAt = 0.444;

  /// The parts of the ship that move: the radar turning at the masthead
  /// and the running lights on the bridge wings.
  static void _paintShipLive(
    Canvas canvas,
    Rect rect,
    NavalPalette p, {
    required double time,
    double wear = 0,
  }) {
    final w = rect.width;
    final cx = rect.center.dx;
    Color worn(Color c) =>
        wear <= 0 ? c : Color.lerp(c, p.mineDark, wear * 0.74)!;
    final mast = Offset(cx, rect.top + rect.height * _mastAt);
    final sweep = time * 1.5 + 0.6;
    final arm = Offset(math.cos(sweep), math.sin(sweep)) * w * 0.13;
    canvas.drawLine(
      mast - arm,
      mast + arm,
      Paint()
        ..color = worn(p.marking)
        ..strokeWidth = math.max(0.6, w * 0.04)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(mast, w * 0.04, Paint()..color = worn(p.gun));
    canvas.drawCircle(
      mast,
      w * 0.02,
      Paint()..color = Color.lerp(p.sonar, p.mineDark, wear)!,
    );

    // Red to port, green to starboard.
    if (wear <= 0) {
      final glow = time == 0 ? 1.0 : 0.75 + 0.25 * math.sin(time * 2.2);
      final wing = w * 0.2 * _acrossScale;
      final at = rect.top + rect.height * 0.385;
      canvas.drawCircle(
        Offset(cx - wing, at),
        w * 0.022,
        Paint()..color = p.portLight.withValues(alpha: glow),
      );
      canvas.drawCircle(
        Offset(cx + wing, at),
        w * 0.022,
        Paint()..color = p.starboardLight.withValues(alpha: glow),
      );
    }
  }

  /// Smoke rising from [center]: puffs that swell, drift and thin out.
  /// [time] of 0 draws a still plume.
  static void paintSmoke(
    Canvas canvas,
    Offset center,
    double size,
    NavalPalette p, {
    required double time,
    double strength = 1,
    int seed = 0,
    int puffs = 6,
  }) {
    for (var k = 0; k < puffs; k++) {
      final offset = scatter(seed, k);
      final life = time == 0
          ? (offset * 0.8 + k / puffs * 0.9) % 1
          : (time * 0.42 + offset + k / puffs) % 1;
      final drift = Offset(
        size * (0.25 + 0.55 * life + (scatter(seed, k + 20) - 0.5) * 0.35),
        -size * (0.2 + 1.25 * life),
      );
      canvas.drawCircle(
        center + drift,
        size * (0.16 + 0.34 * life),
        Paint()
          ..color = p.smoke.withValues(
            alpha: 0.62 * strength * math.sin(math.pi * life),
          ),
      );
    }
  }

  // ---- Mines -----------------------------------------------------------------

  /// A sea mine: a steel ball with contact horns, on a mooring chain that
  /// runs down into the dark. [hot] is the one that was hit.
  static void paintMine(
    Canvas canvas,
    Offset center,
    double radius,
    NavalPalette p, {
    bool hot = false,
    bool chain = true,
  }) {
    final r = radius;
    // The mooring chain: links that shrink and fade as they go down.
    if (chain) {
      final link = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, r * 0.13);
      for (var k = 0; k < 4; k++) {
        final at = center + Offset(r * (0.12 + 0.1 * k), r * (1.02 + 0.36 * k));
        final upright = k.isEven;
        canvas.drawOval(
          Rect.fromCenter(
            center: at,
            width: r * (upright ? 0.2 : 0.34) * (1 - k * 0.1),
            height: r * (upright ? 0.38 : 0.22) * (1 - k * 0.1),
          ),
          link..color = p.chain.withValues(alpha: 0.85 - k * 0.2),
        );
      }
    }
    // The horns: stubby rods with a lighter cap.
    final rod = Paint()
      ..color = hot ? p.fireOuter : const Color(0xFF596479)
      ..strokeWidth = r * 0.3
      ..strokeCap = StrokeCap.round;
    final cap = Paint()..color = hot ? p.fireMid : p.mineHorn;
    for (var k = 0; k < 8; k++) {
      final angle = k * math.pi / 4 + math.pi / 8;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * r * 0.8,
        center + direction * r * 1.34,
        rod,
      );
      canvas.drawCircle(center + direction * r * 1.38, r * 0.13, cap);
    }
    // The ball itself, shaded as a sphere.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(r);
    canvas.drawCircle(Offset.zero, 1, hot ? p.mineBallHot : p.mineBall);
    canvas.restore();
    // The seam round the middle, with its bolts, and the horn that
    // points straight up at us.
    final seam = Paint()
      ..color = (hot ? p.fireCore : p.mineHorn).withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, r * 0.07);
    canvas.drawArc(
      Rect.fromCenter(
        center: center + Offset(0, r * 0.1),
        width: r * 1.94,
        height: r * 0.7,
      ),
      0.12,
      math.pi - 0.24,
      false,
      seam,
    );
    canvas.drawCircle(
      center + Offset(r * 0.12, r * 0.02),
      r * 0.2,
      Paint()..color = hot ? p.fireMid : const Color(0xFF596479),
    );
    canvas.drawCircle(center + Offset(r * 0.1, 0), r * 0.1, cap);
    // The shine.
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(-r * 0.4, -r * 0.45),
        width: r * 0.42,
        height: r * 0.26,
      ),
      Paint()..color = Colors.white.withValues(alpha: hot ? 0.75 : 0.5),
    );
  }

  // ---- Buoys -----------------------------------------------------------------

  /// A red-and-white marker buoy with a lamp and a small flag, bobbing on
  /// its own ripple. [size] is the cell it sits in; [time] and [phase]
  /// (which differs from buoy to buoy) make it bob. [wrong] crosses it out
  /// (shown once the game is lost). [pop] (0-1) makes it jump, for the
  /// all-clear.
  static void paintBuoy(
    Canvas canvas,
    Offset center,
    double size,
    NavalPalette p, {
    double time = 0,
    double phase = 0,
    bool wrong = false,
    double pop = 0,
  }) {
    final s = size;
    final swing = time == 0 ? 0.0 : math.sin(time * 1.7 + phase);
    final lift = time == 0 ? 0.0 : math.sin(time * 1.25 + phase * 1.3);

    // The ripple it sits in.
    final spread = time == 0 ? 0.5 : (time * 0.45 + phase) % 1;
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(0, s * 0.27),
        width: s * (0.5 + 0.28 * spread),
        height: s * (0.13 + 0.07 * spread),
      ),
      Paint()
        ..color = p.foam.withValues(alpha: 0.4 * (1 - spread * 0.75))
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.9, s * 0.03),
    );

    canvas.save();
    // It rocks about the point where it meets the water.
    canvas.translate(center.dx, center.dy + s * 0.27);
    canvas.rotate(swing * 0.09);
    final jump = math.sin(pop.clamp(0.0, 1.0) * math.pi);
    canvas.scale(1 + 0.3 * jump);
    canvas.translate(0, -s * 0.27 + lift * s * 0.022 - jump * s * 0.12);

    // The float: three bands, red, white, red, narrowing to the top.
    Path band(double top, double bottom) {
      double half(double yShare) => s * (0.105 + 0.14 * (yShare + 0.06) / 0.34);
      return Path()
        ..moveTo(-half(top), s * top)
        ..lineTo(half(top), s * top)
        ..lineTo(half(bottom), s * bottom)
        ..lineTo(-half(bottom), s * bottom)
        ..close();
    }

    canvas.drawPath(band(-0.06, 0.045), Paint()..color = p.buoyRed);
    canvas.drawPath(band(0.045, 0.16), Paint()..color = p.buoyWhite);
    canvas.drawPath(band(0.16, 0.28), Paint()..color = p.buoyRed);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(-s * 0.115, -s * 0.1, s * 0.115, -s * 0.05),
        Radius.circular(s * 0.03),
      ),
      Paint()..color = p.buoyWhite,
    );
    // A shadow down one side, so it looks round.
    canvas.drawPath(
      Path()
        ..moveTo(s * 0.04, -s * 0.06)
        ..lineTo(s * 0.105, -s * 0.06)
        ..lineTo(s * 0.245, s * 0.28)
        ..lineTo(s * 0.11, s * 0.28)
        ..close(),
      Paint()..color = Colors.black.withValues(alpha: 0.14),
    );

    // The mast, the lamp and the flag (which flutters).
    canvas.drawLine(
      Offset(0, -s * 0.09),
      Offset(0, -s * 0.37),
      Paint()
        ..color = p.buoyWhite
        ..strokeWidth = math.max(1, s * 0.045)
        ..strokeCap = StrokeCap.round,
    );
    final flutter = time == 0 ? 0.0 : math.sin(time * 5 + phase) * s * 0.022;
    canvas.drawPath(
      Path()
        ..moveTo(s * 0.02, -s * 0.37)
        ..lineTo(s * 0.26, -s * 0.3 + flutter)
        ..lineTo(s * 0.02, -s * 0.2)
        ..close(),
      Paint()..color = p.pennant,
    );
    canvas.drawCircle(Offset(0, -s * 0.125), s * 0.04, Paint()..color = p.lamp);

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

  // ---- Explosions ------------------------------------------------------------

  /// Counts the explosions [paintBlast] has drawn (for tests: a big sea
  /// must not draw two hundred of them in full every frame).
  @visibleForTesting
  static int blastsPaintedInFull = 0;

  /// One mine going up at [center]. [t] runs from 0 to 1: a flash and a
  /// fireball, a shock ring racing out over the water, spray and debris
  /// thrown clear, then smoke. [seed] scatters the pieces differently for
  /// each mine.
  static void paintBlast(
    Canvas canvas,
    Offset center,
    double size,
    NavalPalette p,
    double t, {
    int seed = 0,
  }) {
    if (t <= 0 || t >= 1) return;
    blastsPaintedInFull++;
    final out = Curves.easeOutCubic.transform(t);

    // Smoke first, so the fire sits on top of it.
    if (t > 0.3) {
      final s = (t - 0.3) / 0.7;
      for (var k = 0; k < 3; k++) {
        final side = scatter(seed, 40 + k) - 0.5;
        canvas.drawCircle(
          center + Offset(size * (side * 0.9 + 0.3 * s), -size * 0.75 * s),
          size * (0.3 + 0.45 * s) * (0.7 + 0.5 * scatter(seed, 50 + k)),
          Paint()
            ..color = p.smoke.withValues(alpha: 0.5 * math.sin(math.pi * s)),
        );
      }
    }

    // The shock ring on the water, with a fainter one behind it.
    final ring = Paint()..style = PaintingStyle.stroke;
    canvas.drawCircle(
      center,
      size * (0.35 + 1.9 * out),
      ring
        ..color = p.foam.withValues(alpha: 0.55 * (1 - t))
        ..strokeWidth = size * 0.11 * (1 - out) + 1,
    );
    canvas.drawCircle(
      center,
      size * (0.25 + 1.25 * out),
      ring
        ..color = p.foam.withValues(alpha: 0.28 * (1 - t))
        ..strokeWidth = size * 0.06 * (1 - out) + 0.8,
    );

    // The fireball: outer flame, hot middle, white core.
    if (t < 0.62) {
      final f = t / 0.62;
      final grow = Curves.easeOutCubic.transform(f);
      final fade = 1 - Curves.easeInQuad.transform(f);
      final radius = size * (0.28 + 0.78 * grow);
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = p.fireOuter.withValues(alpha: 0.9 * fade),
      );
      canvas.drawCircle(
        center,
        radius * 0.72,
        Paint()..color = p.fireMid.withValues(alpha: 0.95 * fade),
      );
      canvas.drawCircle(
        center,
        radius * 0.42,
        Paint()..color = p.fireCore.withValues(alpha: fade),
      );
    }

    // Spray: white water thrown outwards, slowing as it goes.
    final spray = Paint();
    for (var k = 0; k < 8; k++) {
      final angle = (k + scatter(seed, k)) * 2 * math.pi / 8;
      final reach = size * (0.45 + (0.9 + scatter(seed, k + 11)) * out);
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * reach,
        size * (0.045 + 0.06 * scatter(seed, k + 22)) * (1 - t * 0.7),
        spray..color = p.foam.withValues(alpha: 0.85 * (1 - t)),
      );
    }

    // Debris: dark fragments tumbling away.
    final chunk = Paint()..color = p.mineDark.withValues(alpha: 1 - t * t);
    for (var k = 0; k < 4; k++) {
      final angle = (k + scatter(seed, k + 60)) * 2 * math.pi / 4 + 0.5;
      final reach = size * (0.3 + (0.7 + 1.1 * scatter(seed, k + 70)) * out);
      final at = center + Offset(math.cos(angle), math.sin(angle)) * reach;
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(t * 9 + k);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: size * 0.13,
          height: size * 0.07,
        ),
        chunk,
      );
      canvas.restore();
    }
  }

  /// The four pictures [paintBlasts] is made of, side by side (see
  /// [BlastSheet]): the fireball, a shock ring, a puff of smoke and a
  /// drop of spray. Each is drawn as big as its tile allows.
  static void paintBlastSheet(Canvas canvas, NavalPalette p) {
    const tile = BlastSheet.tile * 1.0;
    Offset middle(int index) => Offset(tile * (index + 0.5), tile / 2);
    const radius = tile / 2 - 2;
    // The fireball: outer flame, hot middle, white core.
    canvas.drawCircle(
      middle(BlastSheet.fire),
      radius,
      Paint()..color = p.fireOuter.withValues(alpha: 0.9),
    );
    canvas.drawCircle(
      middle(BlastSheet.fire),
      radius * 0.72,
      Paint()..color = p.fireMid.withValues(alpha: 0.95),
    );
    canvas.drawCircle(
      middle(BlastSheet.fire),
      radius * 0.42,
      Paint()..color = p.fireCore,
    );
    canvas.drawCircle(
      middle(BlastSheet.ring),
      radius - BlastSheet.ringWidth * tile / 2,
      Paint()
        ..color = p.foam
        ..style = PaintingStyle.stroke
        ..strokeWidth = BlastSheet.ringWidth * tile,
    );
    canvas.drawCircle(
      middle(BlastSheet.smoke),
      radius,
      Paint()..color = p.smoke,
    );
    canvas.drawCircle(
      middle(BlastSheet.spray),
      radius,
      Paint()..color = p.foam,
    );
  }

  /// Many mines going up at once, drawn from the pictures of
  /// [paintBlastSheet] in a single call: the same smoke, shock ring,
  /// fireball and spray as [paintBlast], without the debris and with
  /// less spray. For each one: where it is, how far along (0 to 1) and a
  /// number to tell it from the others.
  static void paintBlasts(
    Canvas canvas,
    ui.Image sheet,
    List<(Offset, double, int)> blasts,
    double size,
  ) {
    final transforms = <RSTransform>[];
    final sources = <Rect>[];
    final colors = <Color>[];
    const tile = BlastSheet.tile * 1.0;
    void add(int picture, Offset center, double radius, double alpha) {
      if (alpha <= 0.01 || radius <= 0) return;
      final scale = radius / (tile / 2 - 2);
      transforms.add(
        RSTransform(
          scale,
          0,
          center.dx - scale * tile / 2,
          center.dy - scale * tile / 2,
        ),
      );
      sources.add(Rect.fromLTWH(tile * picture, 0, tile, tile));
      colors.add(Colors.white.withValues(alpha: alpha.clamp(0.0, 1.0)));
    }

    // Layer by layer, so that all the smoke lies under all the fire.
    for (final (center, t, seed) in blasts) {
      if (t <= 0.3) continue;
      final s = (t - 0.3) / 0.7;
      for (var k = 0; k < 2; k++) {
        final side = scatter(seed, 40 + k) - 0.5;
        add(
          BlastSheet.smoke,
          center + Offset(size * (side * 0.9 + 0.3 * s), -size * 0.75 * s),
          size * (0.3 + 0.45 * s) * (0.7 + 0.5 * scatter(seed, 50 + k)),
          0.5 * math.sin(math.pi * s),
        );
      }
    }
    for (final (center, t, _) in blasts) {
      final out = Curves.easeOutCubic.transform(t);
      add(BlastSheet.ring, center, size * (0.35 + 1.9 * out), 0.5 * (1 - t));
    }
    for (final (center, t, _) in blasts) {
      if (t >= 0.62) continue;
      final f = t / 0.62;
      add(
        BlastSheet.fire,
        center,
        size * (0.28 + 0.78 * Curves.easeOutCubic.transform(f)),
        1 - Curves.easeInQuad.transform(f),
      );
    }
    for (final (center, t, seed) in blasts) {
      final out = Curves.easeOutCubic.transform(t);
      for (var k = 0; k < 4; k++) {
        final angle = (k + scatter(seed, k)) * 2 * math.pi / 4;
        final reach = size * (0.45 + (0.9 + scatter(seed, k + 11)) * out);
        add(
          BlastSheet.spray,
          center + Offset(math.cos(angle), math.sin(angle)) * reach,
          size * (0.045 + 0.06 * scatter(seed, k + 22)) * (1 - t * 0.7),
          0.85 * (1 - t),
        );
      }
    }
    if (transforms.isEmpty) return;
    canvas.drawAtlas(
      sheet,
      transforms,
      sources,
      colors,
      // Each picture, faded by its color's opacity.
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  // ---- The all-clear ---------------------------------------------------------

  /// A signal flare: it climbs from [from] to [to], then bursts into a
  /// star of sparks that drift down and fade. [t] runs from 0 to 1.
  static void paintFlare(
    Canvas canvas,
    Offset from,
    Offset to,
    double size,
    Color color,
    NavalPalette p,
    double t, {
    int seed = 0,
  }) {
    if (t <= 0 || t >= 1) return;
    const climb = 0.38;
    if (t < climb) {
      final f = Curves.easeOutCubic.transform(t / climb);
      final head = Offset.lerp(from, to, f)!;
      final tail = Offset.lerp(from, to, math.max(0, f - 0.22))!;
      canvas.drawLine(
        tail,
        head,
        Paint()
          ..color = p.foam.withValues(alpha: 0.7)
          ..strokeWidth = math.max(1.2, size * 0.06)
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(head, size * 0.09, Paint()..color = color);
      return;
    }
    final b = (t - climb) / (1 - climb);
    final out = Curves.easeOutCubic.transform(b);
    final fade = 1 - Curves.easeInQuad.transform(b);
    // The glow of the burst, brightest in the middle.
    canvas.drawCircle(
      to,
      size * (0.25 + 0.6 * out),
      Paint()..color = color.withValues(alpha: 0.16 * fade),
    );
    canvas.drawCircle(
      to,
      size * (0.12 + 0.3 * out),
      Paint()..color = color.withValues(alpha: 0.3 * fade),
    );
    canvas.drawCircle(
      to,
      size * 0.1 * (1 - b),
      Paint()..color = p.fireCore.withValues(alpha: fade),
    );
    final spark = Paint()..strokeCap = StrokeCap.round;
    for (var k = 0; k < 12; k++) {
      final angle = (k + scatter(seed, k) * 0.6) * 2 * math.pi / 12;
      final reach = size * (0.35 + 0.75 * scatter(seed, k + 12)) * out;
      // Sparks sink a little as they burn out.
      final at =
          to +
          Offset(math.cos(angle), math.sin(angle)) * reach +
          Offset(0, size * 0.35 * b * b);
      canvas.drawLine(
        Offset.lerp(to, at, 0.6)!,
        at,
        spark
          ..color = (k.isEven ? color : p.fireCore).withValues(alpha: fade)
          ..strokeWidth = math.max(1, size * 0.055),
      );
      // A bright bead at the tip of every other spark.
      if (k.isEven) {
        canvas.drawCircle(
          at,
          math.max(1, size * 0.045),
          Paint()..color = p.fireCore.withValues(alpha: fade),
        );
      }
    }
  }

  /// A four-pointed glint of light at [center]. [t] runs 0 to 1 (it grows,
  /// then fades).
  static void paintSparkle(
    Canvas canvas,
    Offset center,
    double size,
    Color color,
    double t,
  ) {
    if (t <= 0 || t >= 1) return;
    final strength = math.sin(math.pi * t);
    final long = size * 0.5 * strength;
    final short = size * 0.11 * strength;
    canvas.drawPath(
      Path()
        ..moveTo(center.dx, center.dy - long)
        ..lineTo(center.dx + short, center.dy - short)
        ..lineTo(center.dx + long, center.dy)
        ..lineTo(center.dx + short, center.dy + short)
        ..lineTo(center.dx, center.dy + long)
        ..lineTo(center.dx - short, center.dy + short)
        ..lineTo(center.dx - long, center.dy)
        ..lineTo(center.dx - short, center.dy - short)
        ..close(),
      Paint()..color = color.withValues(alpha: 0.9 * strength),
    );
  }
}

/// The ship as a small picture (tutorial).
class ShipPicture extends StatelessWidget {
  const ShipPicture({
    super.key,
    this.width = 34,
    this.damage = 0,
    this.patched = false,
  });

  final double width;
  final double damage;
  final bool patched;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, width * 3),
      painter: _PiecePainter(
        NavalPalette.of(CalmColors.of(context)),
        (canvas, size, p) => NavalArt.paintShip(
          canvas,
          Offset.zero & size,
          p,
          damage: damage,
          patched: patched,
        ),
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
          s.center(Offset(0, -s.width * 0.08)),
          s.width * 0.27,
          p,
          hot: hot,
        ),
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
      ),
    );
  }
}

class _PiecePainter extends CustomPainter {
  _PiecePainter(this.palette, this.draw);

  final NavalPalette palette;
  final void Function(Canvas canvas, Size size, NavalPalette palette) draw;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size, palette);

  @override
  bool shouldRepaint(_PiecePainter old) => true;
}
