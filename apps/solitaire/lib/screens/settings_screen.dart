import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/card.dart';
import '../game/solitaire_settings.dart';
import '../store_config.dart';
import 'tutorial.dart';

const privacyPolicyUrl =
    'https://skiles6389.github.io/Small-games-/solitaire/privacy/';
const supportUrl =
    'https://skiles6389.github.io/Small-games-/solitaire/support/';

/// Shared settings plus Draw 1 / Draw 3 preference.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GameSettingsScreen(
      onHowToPlay: openTutorial,
      howToPlaySubtitle: 'A quick tour in four cards',
      adsRemovedMessage: 'Thanks! No ads, and hints are free.',
      largerTextSubtitle: 'Bigger scores and card indices',
      reduceMotionToggle: true,
      gameplay: _gameplay,
      about: _about,
    );
  }

  static final _about = GameAbout(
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
  );

  List<Widget> _gameplay(BuildContext context) {
    return const [_DrawModeTile()];
  }
}

class _DrawModeTile extends StatefulWidget {
  const _DrawModeTile();

  @override
  State<_DrawModeTile> createState() => _DrawModeTileState();
}

class _DrawModeTileState extends State<_DrawModeTile> {
  @override
  Widget build(BuildContext context) {
    final settings = SolitaireSettings(GameServices.of(context).store);
    final mode = settings.drawMode;
    final colors = CalmColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Stock draw', style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 2),
          Text(
            'Used for new classic games and the Daily Deal.',
            style: TextStyle(color: colors.textMuted, fontSize: 14),
          ),
          const SizedBox(height: 12),
          SegmentedButton<DrawMode>(
            showSelectedIcon: false,
            segments: [
              for (final m in DrawMode.values)
                ButtonSegment(value: m, label: Text(m.label)),
            ],
            selected: {mode},
            onSelectionChanged: (choice) async {
              await settings.setDrawMode(choice.first);
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
    );
  }
}
