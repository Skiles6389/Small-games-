import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import 'navigation.dart';

/// Celebration after clearing the foundations.
class WinScreen extends StatelessWidget {
  const WinScreen({
    super.key,
    required this.outcome,
    required this.isDaily,
    required this.today,
  });

  final GameOutcome outcome;
  final bool isDaily;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final o = outcome;
    final notes = [
      if (!o.isNewBest && o.previousBest != null) 'Your best: ${o.previousBest}',
      if (o.streakFreezeUsed) 'A streak freeze covered the day you missed.',
    ];
    return WinCelebrationScreen(
      title: isDaily ? 'Daily Deal cleared' : 'You win!',
      subtitle: isDaily ? 'See you tomorrow' : 'Klondike complete',
      badge: o.isNewBest ? 'New best score' : null,
      note: notes.isEmpty ? null : notes.join('\n'),
      rewards: o.rewards,
      isDaily: isDaily,
      today: today,
      stats: [
        ResultStat(
          label: 'Score',
          value: '${o.score}',
          highlight: o.isNewBest,
        ),
        ResultStat(label: 'Time', value: formatDuration(o.seconds)),
        ResultStat(label: 'Moves', value: '${o.moves}'),
        ResultStat(label: 'Hints', value: '${o.hintsUsed}'),
        if (o.dailyStreak != null)
          ResultStat(
            label: 'Day streak',
            value: '${o.dailyStreak}',
            highlight: true,
          ),
      ],
      primaryLabel: isDaily ? 'Back home' : 'New game',
      onPrimary: (context) async {
        if (isDaily) {
          Navigator.of(context).pop();
          return;
        }
        await openGame(
          context,
          GameController.newGame(GameServices.of(context)),
          replace: true,
        );
      },
    );
  }
}
