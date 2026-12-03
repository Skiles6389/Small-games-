import 'dart:math' as math;

import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../branding.dart';
import '../engine/difficulty.dart';
import '../game/game_controller.dart';
import '../widgets/naval_art.dart';
import 'navigation.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

/// The shared home screen, wired to this game's boards.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.clock});

  final DateTime Function() clock;

  static final _choices = [
    for (final d in Difficulty.values)
      DifficultyChoice(
        value: d,
        label: d.label,
        blurb: '${d.columns} × ${d.rows} sea · ${d.mines} mines',
      ),
  ];

  Future<void> _newGame(BuildContext context) async {
    final services = GameServices.of(context);
    final difficulty = await showDifficultySheet(context, choices: _choices);
    if (difficulty == null || !context.mounted) return;
    if (GameController.peekSavedGame(services) != null) {
      if (!await confirmReplaceUnfinishedGame(context)) return;
    }
    if (!context.mounted) return;
    await openGame(context, GameController.newGame(services, difficulty));
  }

  @override
  Widget build(BuildContext context) {
    return GameHomeScreen(
      clock: clock,
      title: gameTitle,
      tagline: '$gameSubtitle · mark every mine, keep the ship safe',
      logo: const _Logo(),
      statsBuilder: (_) => StatsScreen(clock: clock),
      settingsBuilder: (_) => const SettingsScreen(),
      dailyTitle: 'Daily minefield',
      dailyDoneText: 'Cleared today · come back tomorrow',
      dailyInProgressSeconds: (context, today) => GameController.peekDailyGame(
        GameServices.of(context),
        today,
      )?.elapsedSeconds,
      onOpenDaily: (context, today) => openGame(
        context,
        GameController.daily(GameServices.of(context), today),
      ),
      savedGameSummary: (context) {
        final saved = GameController.peekSavedGame(GameServices.of(context));
        return saved == null
            ? null
            : '${saved.board.difficulty.label}  '
                  '${formatDuration(saved.elapsedSeconds)}';
      },
      onContinue: (context) async {
        final c = GameController.resume(GameServices.of(context));
        if (c != null) await openGame(context, Future.value(c));
      },
      onNewGame: _newGame,
    );
  }
}

/// The ship inside its sonar rings, with a mine on the edge of the screen.
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return SizedBox(
      width: 132,
      height: 132,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _SonarPainter(colors.accent)),
          ),
          const ShipPicture(width: 26),
          const Positioned(right: 14, top: 22, child: MinePicture(size: 26)),
        ],
      ),
    );
  }
}

class _SonarPainter extends CustomPainter {
  _SonarPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = color.withValues(alpha: 0.07),
    );
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final (share, alpha) in [(1.0, 0.45), (0.68, 0.28), (0.36, 0.18)]) {
      canvas.drawCircle(
        center,
        radius * share - 1,
        ring..color = color.withValues(alpha: alpha),
      );
    }
    // The sweep: a fading wedge behind a bright line.
    const angle = -math.pi / 3.2;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 1),
      angle - 0.9,
      0.9,
      true,
      Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: 0.9,
          colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.22)],
          transform: const GradientRotation(angle - 0.9),
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawLine(
      center,
      center + Offset(math.cos(angle), math.sin(angle)) * (radius - 1),
      Paint()
        ..color = color.withValues(alpha: 0.7)
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(_SonarPainter old) => old.color != color;
}
