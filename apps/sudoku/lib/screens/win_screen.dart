import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import 'navigation.dart';

/// The shared celebration screen, filled in with a solved Sudoku's result.
class WinScreen extends StatelessWidget {
  const WinScreen({
    super.key,
    required this.outcome,
    required this.isDaily,
    required this.today,
  });

  final GameOutcome outcome;
  final bool isDaily;

  /// The date the game was played on (opens the right calendar month).
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final o = outcome;
    final notes = [
      if (!o.isNewBest && o.previousBestSeconds != null)
        'Your best: ${formatDuration(o.previousBestSeconds!)}',
      if (o.streakFreezeUsed) 'A streak freeze covered the day you missed.',
    ];
    return WinCelebrationScreen(
      title: isDaily ? 'Daily puzzle solved' : 'Solved!',
      subtitle: isDaily ? 'See you tomorrow' : '${o.difficulty.label} puzzle',
      badge: o.isNewBest ? 'New best time' : null,
      note: notes.isEmpty ? null : notes.join('\n'),
      rewards: o.rewards,
      isDaily: isDaily,
      today: today,
      stats: [
        ResultStat(
          label: 'Time',
          value: formatDuration(o.seconds),
          highlight: o.isNewBest,
        ),
        ResultStat(label: 'Mistakes', value: '${o.mistakes}'),
        ResultStat(label: 'Hints', value: '${o.hintsUsed}'),
        if (o.dailyStreak != null)
          ResultStat(
            label: 'Day streak',
            value: '${o.dailyStreak}',
            highlight: true,
          ),
      ],
      primaryLabel: 'New ${o.difficulty.label} game',
      onPrimary: (context) => openGame(
        context,
        GameController.newGame(GameServices.of(context), o.difficulty),
        replace: true,
      ),
    );
  }
}
