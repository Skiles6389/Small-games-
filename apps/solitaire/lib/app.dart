import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'branding.dart';
import 'screens/home_screen.dart';
import 'screens/tutorial.dart';

/// Solitaire inside the shared app shell (theme, larger text, first-run
/// tutorial, studio intro).
class SolitaireApp extends StatelessWidget {
  const SolitaireApp({
    super.key,
    required this.services,
    this.clock,
    this.introBuilder,
  });

  final GameServices services;

  /// Overrides "now" (used by tests to pin the daily deal's date).
  final DateTime Function()? clock;

  /// The opening screen with the studio's logo (see `StudioIntro`).
  final Widget Function(Widget app)? introBuilder;

  @override
  Widget build(BuildContext context) {
    return CalmGameApp(
      services: services,
      title: gameFullTitle,
      tutorialPages: solitaireTutorialPages,
      clock: clock,
      introBuilder: introBuilder,
      homeBuilder: (context, clock) => HomeScreen(clock: clock),
    );
  }
}
