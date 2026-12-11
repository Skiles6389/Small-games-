import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../branding.dart';
import '../engine/card.dart';
import '../game/game_controller.dart';
import '../game/solitaire_settings.dart';
import '../theme/vintage_casino.dart';
import '../widgets/solitaire_mark.dart';
import 'navigation.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

/// The shared home screen, wired to Solitaire.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.clock});

  final DateTime Function() clock;

  Future<void> _newGame(BuildContext context) async {
    final services = GameServices.of(context);
    if (GameController.peekSavedGame(services) != null) {
      if (!await confirmReplaceUnfinishedGame(context)) return;
    }
    if (!context.mounted) return;
    final mode = await _pickDrawMode(context);
    if (mode == null || !context.mounted) return;
    await SolitaireSettings(services.store).setDrawMode(mode);
    if (!context.mounted) return;
    await openGame(context, GameController.newGame(services, drawMode: mode));
  }

  Future<DrawMode?> _pickDrawMode(BuildContext context) async {
    final current = SolitaireSettings(GameServices.of(context).store).drawMode;
    return showModalBottomSheet<DrawMode>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'New game',
                  style: VintageCasino.display(fontSize: 22),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'How many cards from the stock?',
                  style: VintageCasino.body(
                    fontSize: 14,
                    color: CalmColors.of(context).textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                for (final mode in DrawMode.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FilledButton(
                      key: ValueKey('draw-${mode.name}'),
                      onPressed: () => Navigator.pop(context, mode),
                      style: FilledButton.styleFrom(
                        backgroundColor: mode == current
                            ? VintageCasino.gold
                            : VintageCasino.surfaceHigh,
                        foregroundColor: mode == current
                            ? VintageCasino.feltDeep
                            : VintageCasino.text,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        mode.label,
                        style: VintageCasino.display(
                          fontSize: 16,
                          color: mode == current
                              ? VintageCasino.feltDeep
                              : VintageCasino.goldSoft,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return GameHomeScreen(
      clock: clock,
      title: gameTitle,
      tagline: 'Classic Klondike on green felt',
      logo: const SolitaireMark(),
      heading: const _Heading(),
      statsBuilder: (_) => StatsScreen(clock: clock),
      settingsBuilder: (_) => const SettingsScreen(),
      dailyTitle: 'Daily Deal',
      dailyDoneText: 'Won today · come back tomorrow',
      dailyInProgressSeconds: (context, today) {
        final saved = GameController.peekDailyGame(
          GameServices.of(context),
          today,
        );
        if (saved == null || saved.isWon) return null;
        return saved.seconds;
      },
      onOpenDaily: (context, today) => openGame(
        context,
        GameController.daily(GameServices.of(context), today),
      ),
      savedGameSummary: (context) {
        final saved = GameController.peekSavedGame(GameServices.of(context));
        if (saved == null) return null;
        return '${saved.drawMode.label} · ${formatDuration(saved.seconds)} · '
            '${saved.moves} moves';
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
  const _Heading();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          gameTitle.toUpperCase(),
          textAlign: TextAlign.center,
          style: VintageCasino.display(
            fontSize: 34,
            letterSpacing: 4,
            color: VintageCasino.gold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          gameSubtitle,
          textAlign: TextAlign.center,
          style: VintageCasino.body(
            fontSize: 15,
            style: FontStyle.italic,
            color: CalmColors.of(context).textMuted,
          ),
        ),
      ],
    );
  }
}
