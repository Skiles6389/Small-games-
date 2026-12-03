import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/difficulty.dart';

/// The shared statistics screen, with one row per Sudoku difficulty.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, required this.clock});

  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) {
    return GameStatsScreen(
      clock: clock,
      modes: [
        for (final d in Difficulty.values)
          StatsMode(key: d.name, label: d.label),
      ],
    );
  }
}
