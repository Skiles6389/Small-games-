import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'branding.dart';
import 'screens/home_screen.dart';
import 'screens/tutorial.dart';

/// 2048: Gem Merge inside the shared app shell.
class Merge2048App extends StatelessWidget {
  const Merge2048App({
    super.key,
    required this.services,
    this.clock,
    this.introBuilder,
  });

  final GameServices services;
  final DateTime Function()? clock;
  final Widget Function(Widget app)? introBuilder;

  @override
  Widget build(BuildContext context) {
    return CalmGameApp(
      services: services,
      title: gameFullTitle,
      tutorialPages: merge2048TutorialPages,
      clock: clock,
      introBuilder: introBuilder,
      homeBuilder: (context, clock) => HomeScreen(clock: clock),
    );
  }
}
