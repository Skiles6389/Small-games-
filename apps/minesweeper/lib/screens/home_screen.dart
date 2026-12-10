import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../branding.dart';
import '../engine/difficulty.dart';
import '../game/game_controller.dart';
import '../widgets/hero_sea.dart';
import '../widgets/naval_chrome.dart';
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
      tagline: _tagline,
      // The ship on the sea, full-bleed behind the rest of the page.
      logo: const HeroSea(fill: true, framed: false),
      scenicHome: true,
      heading: const _Heading(),
      statsBuilder: (_) => StatsScreen(clock: clock),
      settingsBuilder: (_) => const SettingsScreen(),
      dailyTitle: 'Daily minefield',
      dailyDoneText: 'Cleared · come back tomorrow',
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

const _tagline = 'Mark every mine. Keep the ship safe.';

/// The game's name, stencilled like a marking on a hull.
class _Heading extends StatelessWidget {
  const _Heading();

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        boxShadow: [
          BoxShadow(color: Color(0x99063844), blurRadius: 28, spreadRadius: 6),
        ],
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: StencilText(
              gameTitle,
              size: 44,
              letterSpacing: 7,
              color: Colors.white,
              cutColor: const Color(0xFF063844),
            ),
          ),
          const SizedBox(height: 4),
          // Shrinks a little rather than overflow on a narrow screen.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 22, height: 1.5, color: colors.accent),
                const SizedBox(width: 10),
                StencilText(
                  gameSubtitle,
                  size: 13,
                  color: colors.accent,
                  letterSpacing: 4,
                  cutColor: const Color(0xFF063844),
                ),
                const SizedBox(width: 10),
                Container(width: 22, height: 1.5, color: colors.accent),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _tagline,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              shadows: const [Shadow(color: Color(0xAA063844), blurRadius: 10)],
            ),
          ),
        ],
      ),
    );
  }
}
