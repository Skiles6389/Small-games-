import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../store_config.dart';
import 'tutorial.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GameSettingsScreen(
      onHowToPlay: openTutorial,
      howToPlaySubtitle: 'A quick tour in three cards',
      adsRemovedMessage:
          'Thanks! No ads, and extra undos after the free one are free.',
      largerTextSubtitle: 'Bigger score and gem numbers',
      reduceMotionToggle: true,
      about: GameAbout(
        links: [
          AboutLink(
            title: 'Privacy policy',
            subtitle: 'What the game and its ads collect',
            url: Uri.parse(privacyPolicyUrl),
          ),
          AboutLink(
            title: 'Help and support',
            subtitle: 'Questions, problems and how to reach us',
            url: Uri.parse(supportUrl),
          ),
        ],
        credit: 'Made by ${StoreConfig.studioName}',
      ),
    );
  }
}
