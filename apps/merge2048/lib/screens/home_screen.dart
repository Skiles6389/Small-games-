import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../branding.dart';
import '../engine/board_size.dart';
import '../game/game_controller.dart';
import '../theme/gem_merge.dart';
import '../widgets/gem_mark.dart';
import 'navigation.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.clock});

  final DateTime Function() clock;

  Future<void> _newGame(BuildContext context) async {
    final services = GameServices.of(context);
    if (GameController.peekSavedGame(services) != null) {
      if (!await confirmReplaceUnfinishedGame(context)) return;
    }
    if (!context.mounted) return;
    final size = await showDifficultySheet<BoardSize>(
      context,
      title: 'Choose board',
      choices: [
        for (final s in BoardSize.values)
          DifficultyChoice(value: s, label: s.label, blurb: s.blurb),
      ],
    );
    if (size == null || !context.mounted) return;
    await openGame(context, GameController.newGame(services, size: size));
  }

  @override
  Widget build(BuildContext context) {
    final best = GameController.scoresOf(GameServices.of(context)).classic;

    return GameHomeScreen(
      clock: clock,
      title: gameTitle,
      tagline: 'Match gems. Grow rarer jewels.',
      logo: const GemMark(),
      heading: _Heading(bestScore: best),
      statsBuilder: (_) => StatsScreen(clock: clock),
      settingsBuilder: (_) => const SettingsScreen(),
      dailyTitle: 'Daily gems',
      dailyDoneText: 'Played today · come back tomorrow',
      dailyInProgressSeconds: (context, today) {
        final saved = GameController.peekDailyGame(
          GameServices.of(context),
          today,
        );
        return saved == null ? null : 0;
      },
      onOpenDaily: (context, today) => openGame(
        context,
        GameController.daily(GameServices.of(context), today),
      ),
      savedGameSummary: (context) {
        final saved = GameController.peekSavedGame(GameServices.of(context));
        if (saved == null) return null;
        final board = saved.size == BoardSize.large ? '5×5' : '4×4';
        return '$board · Score ${saved.score}';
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
          '2048',
          textAlign: TextAlign.center,
          style: GemMerge.display(
            fontSize: 18,
            weight: FontWeight.w500,
            color: GemMerge.goldSoft,
            letterSpacing: 6,
          ),
        ),
        Text(
          'Gem Merge',
          textAlign: TextAlign.center,
          style: GemMerge.display(
            fontSize: 36,
            weight: FontWeight.w700,
            color: GemMerge.gold,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Match gems. Grow rarer jewels.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.textMuted,
            fontSize: 14,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Best  $bestScore',
          textAlign: TextAlign.center,
          style: GemMerge.display(
            fontSize: 20,
            color: GemMerge.goldSoft,
            letterSpacing: 1.2,
          ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ],
    );
  }
}
