import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'tutorial.dart';

/// The shared settings screen. This game has no switches of its own.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const GameSettingsScreen(
      onHowToPlay: openTutorial,
      howToPlaySubtitle: 'A quick tour in four cards',
      adsRemovedMessage:
          'Thanks! No ads, and sonar scans and the ship repair are free.',
      largerTextSubtitle: 'Bigger sonar numbers and text',
      // The sea moves and mines explode: let players calm it down.
      reduceMotionToggle: true,
    );
  }
}
