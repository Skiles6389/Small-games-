import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/difficulty.dart';
import '../game/game_controller.dart';
import 'navigation.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

/// The shared home screen, wired to Sudoku's games.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.clock});

  final DateTime Function() clock;

  static const _choices = [
    DifficultyChoice(
      value: Difficulty.easy,
      label: 'Easy',
      blurb: 'Relaxed, plenty of numbers to start',
    ),
    DifficultyChoice(
      value: Difficulty.medium,
      label: 'Medium',
      blurb: 'A gentle challenge',
    ),
    DifficultyChoice(
      value: Difficulty.hard,
      label: 'Hard',
      blurb: 'Fewer clues, more thinking',
    ),
    DifficultyChoice(
      value: Difficulty.expert,
      label: 'Expert',
      blurb: 'Needs advanced techniques',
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
      title: 'Sudoku',
      tagline: 'A calm place for numbers',
      logo: const _Logo(),
      statsBuilder: (_) => StatsScreen(clock: clock),
      settingsBuilder: (_) => const SettingsScreen(),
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
            : '${saved.puzzle.difficulty.label}  '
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

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    // A tiny 3x3 board with one highlighted cell.
    return SizedBox(
      width: 72,
      height: 72,
      child: GridView.count(
        crossAxisCount: 3,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        physics: const NeverScrollableScrollPhysics(),
        children: List.generate(9, (i) {
          final lit = i == 4;
          return DecoratedBox(
            decoration: BoxDecoration(
              color: lit ? colors.accent : colors.surfaceHigh,
              borderRadius: BorderRadius.circular(5),
            ),
          );
        }),
      ),
    );
  }
}
