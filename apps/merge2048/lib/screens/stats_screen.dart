import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, required this.clock});

  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) {
    final services = GameServices.of(context);
    final scores = GameController.scoresOf(services);

    return CalmScaffold(
      appBar: AppBar(title: const Text('Statistics')),
      body: ListenableBuilder(
        listenable: Listenable.merge([services.stats, services.streak, scores]),
        builder: (context, _) {
          final colors = CalmColors.of(context);
          final overall = services.stats.overall;
          final today = clock();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Row(
                    children: [
                      _Big(label: 'Played', value: '${overall.played}'),
                      _Big(label: 'Finished', value: '${overall.won}'),
                      _Big(
                        label: 'Best',
                        value: '${scores.classic}',
                        accent: true,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Row(
                    children: [
                      _Big(
                        label: 'Daily streak',
                        value: '${services.streak.currentStreak(today)}',
                        accent: true,
                      ),
                      _Big(
                        label: 'Best streak',
                        value: '${services.streak.bestStreak}',
                      ),
                      _Big(
                        label: '5×5 best',
                        value: '${scores.large}',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'BY MODE',
                  style: TextStyle(
                    color: colors.textMuted,
                    fontSize: 12,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              _ModeCard(
                label: 'Classic 4×4',
                played: services.stats.statsFor('classic').played,
                finished: services.stats.statsFor('classic').won,
                best: scores.classic,
              ),
              const SizedBox(height: 8),
              _ModeCard(
                label: 'Large 5×5',
                played: services.stats.statsFor('large').played,
                finished: services.stats.statsFor('large').won,
                best: scores.large,
              ),
              const SizedBox(height: 8),
              _ModeCard(
                label: 'Daily',
                played: services.stats.statsFor('daily').played,
                finished: services.stats.statsFor('daily').won,
                best: scores.classic,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Big extends StatelessWidget {
  const _Big({required this.label, required this.value, this.accent = false});

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w500,
              color: accent ? colors.accent : colors.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(color: colors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.label,
    required this.played,
    required this.finished,
    required this.best,
  });

  final String label;
  final int played;
  final int finished;
  final int best;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '$played played · $finished finished · best $best',
              style: TextStyle(color: colors.textMuted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
