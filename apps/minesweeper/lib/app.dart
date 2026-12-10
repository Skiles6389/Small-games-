import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'branding.dart';
import 'scenery/scenery_backdrop.dart';
import 'screens/home_screen.dart';
import 'screens/tutorial.dart';

/// The game inside the shared app shell (theme, larger text, first-run
/// tutorial).
class MinefieldApp extends StatelessWidget {
  const MinefieldApp({
    super.key,
    required this.services,
    this.clock,
    this.introBuilder,
  });

  final GameServices services;

  /// Overrides "now" (used by tests to pin the daily board's date).
  final DateTime Function()? clock;

  /// The opening screen with the studio's logo (see `StudioIntro`). The
  /// real app has one (lib/main.dart); tests mostly do without.
  final Widget Function(Widget app)? introBuilder;

  @override
  Widget build(BuildContext context) {
    return CalmGameApp(
      services: services,
      title: gameFullTitle,
      tutorialPages: minefieldTutorialPages,
      clock: clock,
      introBuilder: introBuilder,
      homeBuilder: (context, clock) => HomeScreen(clock: clock),
      // In a wide window the game is a column in the middle of a sea with
      // islands.
      surroundBuilder: (context) => const IslandSurround(),
    );
  }
}
