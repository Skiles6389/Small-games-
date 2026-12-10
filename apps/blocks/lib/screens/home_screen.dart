import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../branding.dart';
import '../game/game_controller.dart';
import '../theme/neon_arcade.dart';
import '../widgets/block_mark.dart';
import 'navigation.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

/// The shared home screen, wired to Block Drop.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.clock});

  final DateTime Function() clock;

  Future<void> _newGame(BuildContext context) async {
    final services = GameServices.of(context);
    if (GameController.peekSavedGame(services) != null) {
      if (!await confirmReplaceUnfinishedGame(context)) return;
    }
    if (!context.mounted) return;
    await openGame(context, GameController.newGame(services));
  }

  @override
  Widget build(BuildContext context) {
    final best = GameController.scoresOf(GameServices.of(context)).classic;

    return GameHomeScreen(
      clock: clock,
      title: gameTitle,
      tagline: 'Fit. Clear. Combo.',
      logo: const BlockMark(),
      heading: _Heading(bestScore: best),
      statsBuilder: (_) => StatsScreen(clock: clock),
      settingsBuilder: (_) => const SettingsScreen(),
      dailyTitle: 'Daily drop',
      dailyDoneText: 'Played today · come back tomorrow',
      dailyInProgressSeconds: (context, today) {
        final saved = GameController.peekDailyGame(
          GameServices.of(context),
          today,
        );
        // No timer in this game; a non-null value marks "in progress".
        return saved == null ? null : 0;
      },
      onOpenDaily: (context, today) => openGame(
        context,
        GameController.daily(GameServices.of(context), today),
      ),
      savedGameSummary: (context) {
        final saved = GameController.peekSavedGame(GameServices.of(context));
        return saved == null ? null : 'Score ${saved.score}';
      },
      onContinue: (context) async {
        final c = GameController.resume(GameServices.of(context));
        if (c != null) await openGame(context, Future.value(c));
      },
      onNewGame: _newGame,
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.bestScore});

  final int bestScore;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Column(
      children: [
        Text(
          gameTitle.toUpperCase(),
          textAlign: TextAlign.center,
          style: NeonArcade.display(
            fontSize: 30,
            letterSpacing: 3.2,
            color: NeonArcade.hotPink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Fit. Clear. Combo.',
          textAlign: TextAlign.center,
          style: NeonArcade.display(
            fontSize: 13,
            weight: FontWeight.w500,
            color: colors.textMuted,
            letterSpacing: 2,
            shadows: const [],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Best  $bestScore',
          textAlign: TextAlign.center,
          style: NeonArcade.display(
            fontSize: 18,
            color: NeonArcade.cyan,
            letterSpacing: 1.4,
          ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ],
    );
  }
}
