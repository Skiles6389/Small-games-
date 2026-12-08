import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'screens/tutorial.dart';

/// The looks Sudoku offers. Its own, the rainy one, comes first: that is
/// the one every player starts with.
const sudokuThemes = CalmThemes.rainy;

/// The quiet sound behind the game: soft rain. (Settings has a switch for
/// it.)
const sudokuAmbience = AmbienceSound.rain;

/// Sudoku inside the shared app shell (theme, larger text, first-run
/// tutorial).
class SudokuApp extends StatelessWidget {
  const SudokuApp({
    super.key,
    required this.services,
    this.clock,
    this.introBuilder,
  });

  final GameServices services;

  /// Overrides "now" (used by tests to pin the daily puzzle's date).
  final DateTime Function()? clock;

  /// The opening screen with the studio's logo (see `StudioIntro`). The
  /// real app has one (lib/main.dart); tests mostly do without.
  final Widget Function(Widget app)? introBuilder;

  @override
  Widget build(BuildContext context) {
    return CalmGameApp(
      services: services,
      title: 'Sudoku',
      tutorialPages: sudokuTutorialPages,
      clock: clock,
      introBuilder: introBuilder,
      homeBuilder: (context, clock) => HomeScreen(clock: clock),
    );
  }
}
