import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'calm_theme.dart';

/// Motion that never ends (rain falling behind the game).
///
/// Tests wait "until nothing moves", which would then never happen, so a
/// test folder's `flutter_test_config.dart` switches it off here. The
/// picture is then drawn still, the way "Reduce motion" draws it.
class AmbientMotion {
  const AmbientMotion._();

  static bool enabled = true;
}

/// A rainy window: a soft blue-grey view with a few lights out of focus,
/// drops that gather on the glass and run down it, and fine rain falling
/// behind them.
///
/// It is a backdrop, drawn under a page and never over it: whatever the
/// page draws (a board, cards, keys) covers it.
///
/// It looks after the phone:
///
/// * The view itself is drawn once and kept. Only the rain is redrawn, and
///   that is a few dozen thin lines.
/// * The rain moves about thirty times a second, not sixty. Every rainy
///   window reads the same clock, so two pages on screen at once (one
///   sliding over the other) show the very same rain.
/// * It stops while its page is covered by another, and while the app is
///   in the background.
/// * With "Reduce motion" (the game's or the phone's) nothing moves: the
///   drops sit on the glass and no rain falls.
class RainBackdrop extends StatefulWidget {
  const RainBackdrop({super.key});

  /// For `CalmThemeOption.backdrop`.
  static Widget build(BuildContext context) => const RainBackdrop();

  /// How many times a second the rain moves.
  static const framesPerSecond = 30;

  /// The lights a long way off, out of focus: lamps (warm) and windows
  /// (cool). [brightestLight] is how strongly the strongest of them is
  /// laid over the view (0-1): faint, so that text on the page stays easy
  /// to read where one happens to be behind it.
  static const warmLight = Color(0xFFFFCB8E);
  static const coolLight = Color(0xFFC4E4FF);
  static const brightestLight = 0.08;

  @override
  State<RainBackdrop> createState() => _RainBackdropState();
}

class _RainBackdropState extends State<RainBackdrop>
    with SingleTickerProviderStateMixin {
  /// Seconds on the clock every rainy window shares. Null while still.
  final ValueNotifier<double?> _time = ValueNotifier(null);
  late final Ticker _ticker = createTicker(_onTick);
  final _RainScene _scene = _RainScene();
  int _lastBeat = -1;

  static const _beat = 1000000 ~/ RainBackdrop.framesPerSecond;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final moving =
        AmbientMotion.enabled && !MediaQuery.disableAnimationsOf(context);
    if (moving && !_ticker.isActive) {
      _lastBeat = -1;
      _ticker.start();
    } else if (!moving && _ticker.isActive) {
      _ticker.stop();
      _time.value = null;
    }
  }

  void _onTick(Duration _) {
    // The phone's own frame time, not this ticker's: it is the same for
    // every rainy window, whenever each one started.
    final micros =
        SchedulerBinding.instance.currentFrameTimeStamp.inMicroseconds;
    final beat = micros ~/ _beat;
    if (beat == _lastBeat) return;
    _lastBeat = beat;
    _time.value = beat * _beat / 1e6;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(painter: _WindowPainter(colors.background)),
            ),
            RepaintBoundary(
              child: CustomPaint(
                key: const ValueKey('rain'),
                painter: _RainPainter(time: _time, scene: _scene),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A number from 0 to 1 that depends only on [a], [b] and [c], and looks
/// random. (The same on phones and in browsers, which whole-number tricks
/// are not.)
double _chance(int a, int b, [int c = 0]) {
  final x = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453;
  return x - x.floorToDouble();
}

/// The view through the glass. Never changes, so it is painted once.
class _WindowPainter extends CustomPainter {
  const _WindowPainter(this.base);

  /// The theme's page color: the view is that color at the top (the sky)
  /// and darker towards the bottom, never lighter.
  final Color base;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            base,
            Color.lerp(base, Colors.black, 0.08)!,
            Color.lerp(base, Colors.black, 0.26)!,
          ],
          stops: const [0, 0.5, 1],
        ).createShader(rect),
    );
    const warm = RainBackdrop.warmLight;
    const cool = RainBackdrop.coolLight;
    const faintest = RainBackdrop.brightestLight * 0.45;
    final count = (size.width * size.height / 30000).round().clamp(6, 16);
    for (var i = 0; i < count; i++) {
      final center = Offset(
        size.width * _chance(i, 1),
        size.height * (0.30 + 0.66 * _chance(i, 2)),
      );
      final radius = 22 + 46 * _chance(i, 3);
      final color = (_chance(i, 4) < 0.6 ? warm : cool).withValues(
        alpha:
            faintest + (RainBackdrop.brightestLight - faintest) * _chance(i, 5),
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color, color.withValues(alpha: 0)],
            stops: const [0, 0.62, 1],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }
  }

  @override
  bool shouldRepaint(_WindowPainter oldDelegate) => oldDelegate.base != base;
}

/// One line of falling rain.
class _Streak {
  const _Streak({
    required this.x,
    required this.speed,
    required this.length,
    required this.phase,
    required this.alpha,
    required this.width,
  });

  /// Where it crosses the top edge, as a share of the width.
  final double x;
  final double speed;
  final double length;
  final double phase;
  final double alpha;
  final double width;
}

/// The rain for one size of window, worked out once.
class _RainScene {
  Size _size = Size.zero;
  List<_Streak> streaks = const [];
  int drops = 0;

  void fit(Size size) {
    if (size == _size) return;
    _size = size;
    final area = size.width * size.height;
    final random = math.Random(11);
    streaks = [
      for (var i = 0; i < (area / 9500).round().clamp(16, 70); i++)
        _Streak(
          x: random.nextDouble(),
          speed: 520 + 360 * random.nextDouble(),
          length: 16 + 20 * random.nextDouble(),
          phase: random.nextDouble(),
          alpha: 0.05 + 0.08 * random.nextDouble(),
          width: 1 + 0.6 * random.nextDouble(),
        ),
    ];
    drops = (area / 15000).round().clamp(10, 40);
  }
}

class _RainPainter extends CustomPainter {
  _RainPainter({required this.time, required this.scene})
    : super(repaint: time);

  final ValueListenable<double?> time;
  final _RainScene scene;

  static const _tint = Color(0xFFDCEBF7);

  /// How far the rain leans (the wind), sideways for each step down.
  static const _lean = 0.11;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    scene.fit(size);
    canvas.clipRect(Offset.zero & size);
    final t = time.value;
    if (t != null) _paintFalling(canvas, size, t);
    _paintDrops(canvas, size, t);
  }

  void _paintFalling(Canvas canvas, Size size, double t) {
    final paint = Paint()..strokeCap = StrokeCap.round;
    final room = size.width + size.height * _lean;
    for (final s in scene.streaks) {
      final travel = size.height + s.length;
      final y = (t * s.speed + s.phase * travel) % travel;
      final x = s.x * room - size.height * _lean + y * _lean;
      paint
        ..color = _tint.withValues(alpha: s.alpha)
        ..strokeWidth = s.width;
      canvas.drawLine(
        Offset(x, y),
        Offset(x - s.length * _lean, y - s.length),
        paint,
      );
    }
  }

  /// Drops on the glass. Each one lands, sits for a while, then runs down
  /// and is gone; the next one lands somewhere else. Still, they only sit.
  void _paintDrops(Canvas canvas, Size size, double? t) {
    final fill = Paint();
    final trail = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < scene.drops; i++) {
      final period = 9 + 13 * _chance(i, 11);
      final turns = t == null ? 0.4 : t / period + _chance(i, 12);
      final turn = turns.floor();
      final part = turns - turn;
      final radius = 1.7 + 1.9 * _chance(i, 13, turn);
      final x = size.width * _chance(i, 14, turn);
      final top = size.height * 0.94 * _chance(i, 15, turn);

      var grown = 1.0;
      var fallen = 0.0;
      var shown = 1.0;
      if (part < 0.1) {
        grown = part / 0.1;
      } else if (part > 0.72) {
        final run = (part - 0.72) / 0.28;
        fallen = (110 + 190 * _chance(i, 16, turn)) * run * run;
        shown = 1 - run * run * run;
      }
      final y = top + fallen;
      if (fallen > 0) {
        trail
          ..color = _tint.withValues(alpha: 0.07 * shown)
          ..strokeWidth = radius * 0.9;
        canvas.drawLine(Offset(x, top), Offset(x, y), trail);
      }
      final r = radius * grown;
      fill.color = _tint.withValues(alpha: 0.13 * shown);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * 2.5),
        fill,
      );
      // The light the drop catches.
      fill.color = _tint.withValues(alpha: 0.26 * shown);
      canvas.drawCircle(Offset(x - r * 0.3, y - r * 0.45), r * 0.34, fill);
    }
  }

  @override
  bool shouldRepaint(_RainPainter oldDelegate) =>
      oldDelegate.time != time || oldDelegate.scene != scene;
}
