import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'screens/tutorial.dart';

/// Sudoku inside the shared app shell (theme, larger text, first-run
/// tutorial).
class SudokuApp extends StatelessWidget {
  const SudokuApp({super.key, required this.services, this.clock});

  final GameServices services;

  /// Overrides "now" (used by tests to pin the daily puzzle's date).
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    return CalmGameApp(
      services: services,
      title: 'Sudoku',
      tutorialPages: sudokuTutorialPages,
      clock: clock,
      homeBuilder: (context, clock) => HomeScreen(clock: clock),
    );
  }
}
