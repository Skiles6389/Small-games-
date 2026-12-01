import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/calm_theme.dart';

/// A quiet celebration: a few soft pieces drift down once and fade away.
///
/// Put it in a `Stack` above (or behind) a results screen. It ignores taps,
/// plays once, and paints nothing when the device asks for reduced motion.
class CalmConfetti extends StatefulWidget {
  const CalmConfetti({
    super.key,
    this.duration = const Duration(milliseconds: 3600),
    this.pieces = 44,
    this.seed = 7,
    this.colors,
  });

  final Duration duration;
  final int pieces;

  /// Same seed, same pattern (keeps tests and screenshots stable).
  final int seed;

  /// Defaults to gentle tints of the theme's accent and text colors.
  final List<Color>? colors;

  @override
  State<CalmConfetti> createState() => _CalmConfettiState();
}

class _CalmConfettiState extends State<CalmConfetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final List<_Piece> _pieces = _makePieces();
  bool _started = false;

  List<_Piece> _makePieces() {
    final random = math.Random(widget.seed);
    return List.generate(widget.pieces, (i) {
      return _Piece(
        x: random.nextDouble(),
        delay: random.nextDouble() * 0.45,
        speed: 0.55 + random.nextDouble() * 0.45,
        sway: 0.02 + random.nextDouble() * 0.04,
        swayTurns: 1 + random.nextDouble() * 2,
        spin: (random.nextDouble() - 0.5) * 8,
        size: 5 + random.nextDouble() * 5,
        round: random.nextInt(3) == 0,
        color: i,
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!MediaQuery.disableAnimationsOf(context)) _progress.forward();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = CalmColors.of(context);
    final colors =
        widget.colors ??
        [
          c.accent,
          c.accent.withValues(alpha: 0.6),
          c.text.withValues(alpha: 0.7),
          c.boxLine,
          Color.lerp(c.accent, c.text, 0.5)!,
        ];
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(_progress, _pieces, colors),
        ),
      ),
    );
  }
}

class _Piece {
  const _Piece({
    required this.x,
    required this.delay,
    required this.speed,
    required this.sway,
    required this.swayTurns,
    required this.spin,
    required this.size,
    required this.round,
    required this.color,
  });

  final double x;
  final double delay;
  final double speed;
  final double sway;
  final double swayTurns;
  final double spin;
  final double size;
  final bool round;
  final int color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.progress, this.pieces, this.colors)
    : super(repaint: progress);

  final Animation<double> progress;
  final List<_Piece> pieces;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;
    final paint = Paint();
    for (final p in pieces) {
      // Each piece has its own short life inside the whole animation.
      final life = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (life <= 0 || life >= 1) continue;
      final fall = Curves.easeIn.transform(life) * p.speed;
      final dx =
          (p.x + math.sin(life * p.swayTurns * 2 * math.pi) * p.sway) *
          size.width;
      final dy = -20 + fall * (size.height * 0.85 + 20);
      final fade = life < 0.15 ? life / 0.15 : 1 - (life - 0.15) / 0.85;
      paint.color = colors[p.color % colors.length].withValues(
        alpha: colors[p.color % colors.length].a * fade,
      );
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(life * p.spin);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size * 0.45, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size,
              height: p.size * 0.55,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.pieces != pieces || old.colors != colors;
}
