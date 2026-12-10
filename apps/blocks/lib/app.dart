import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'branding.dart';
import 'screens/home_screen.dart';
import 'screens/tutorial.dart';

/// Block Drop inside the shared app shell (theme, larger text, first-run
/// tutorial, studio intro).
class BlocksApp extends StatelessWidget {
  const BlocksApp({
    super.key,
    required this.services,
    this.clock,
    this.introBuilder,
  });

  final GameServices services;

  /// Overrides "now" (used by tests to pin the daily board's date).
  final DateTime Function()? clock;

  /// The opening screen with the studio's logo (see `StudioIntro`).
  final Widget Function(Widget app)? introBuilder;

  @override
  Widget build(BuildContext context) {
    return CalmGameApp(
      services: services,
      title: gameFullTitle,
      tutorialPages: blocksTutorialPages,
      clock: clock,
      introBuilder: introBuilder,
      homeBuilder: (context, clock) => HomeScreen(clock: clock),
    );
  }
}
