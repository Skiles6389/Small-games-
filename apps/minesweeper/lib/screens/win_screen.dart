import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../widgets/hero_sea.dart';
import 'navigation.dart';

/// The shared celebration screen, filled in for a cleared minefield.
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
    final pictureWidth = (MediaQuery.sizeOf(context).width - 48).clamp(
      220.0,
      330.0,
    );
    return WinCelebrationScreen(
      icon: Icons.anchor_rounded,
      // The ship firing flares, every mine marked.
      picture: HeroSea(
        width: pictureWidth,
        height: pictureWidth * 0.52,
        victory: true,
      ),
      title: isDaily ? 'Daily waters cleared' : 'Waters cleared',
      subtitle: 'Every mine is marked and the ship is safe.',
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
        ResultStat(label: 'Mines marked', value: '${o.mines}'),
        ResultStat(label: 'Sonar scans', value: '${o.hintsUsed}'),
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
