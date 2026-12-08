import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/sudoku_settings.dart';
import '../store_config.dart';
import 'tutorial.dart';

/// The shared settings screen, with Sudoku's own switches under
/// "Gameplay".
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GameSettingsScreen(
      onHowToPlay: openTutorial,
      howToPlaySubtitle: 'A quick tour in four cards',
      adsRemovedMessage:
          'Thanks! No ads, and hints and the extra life are free.',
      largerTextSubtitle: 'Bigger numbers, notes and text',
      // The rain never stops by itself, so the game has its own switch
      // for it, on top of the phone's.
      reduceMotionToggle: true,
      reduceMotionSubtitle: 'No falling rain, no confetti',
      gameplay: _gameplay,
      about: _about,
    );
  }

  /// Apple requires the privacy policy to be reachable from inside the
  /// app. Both pages open in the browser.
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
    final settings = GameServices.of(context).settings;
    final colors = CalmColors.of(context);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Mistake limit', style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 2),
            Text(
              settings.mistakeLimit > 0
                  ? 'The third mistake ends the game. You can watch a '
                        'video for one extra life per puzzle.'
                  : 'No limit: mistakes never end the game.',
              style: TextStyle(color: colors.textMuted, fontSize: 14),
            ),
            const SizedBox(height: 12),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 0, label: Text('Off')),
                ButtonSegment(value: 3, label: Text('3 mistakes')),
              ],
              selected: {settings.mistakeLimit == 0 ? 0 : 3},
              onSelectionChanged: (choice) =>
                  settings.setMistakeLimit(choice.first),
            ),
          ],
        ),
      ),
      SettingsToggle(
        title: 'Show mistakes',
        subtitle: settings.mistakeLimit > 0
            ? 'Always on with a mistake limit'
            : 'Wrong numbers turn red',
        value: settings.showMistakes || settings.mistakeLimit > 0,
        onChanged: settings.mistakeLimit > 0 ? null : settings.setShowMistakes,
      ),
      SettingsToggle(
        title: 'Highlight same numbers',
        subtitle: 'Light up every cell with the selected number',
        value: settings.highlightSameNumbers,
        onChanged: settings.setHighlightSameNumbers,
      ),
      SettingsToggle(
        title: 'Highlight row, column and box',
        subtitle: 'Shade the cells related to the selection',
        value: settings.highlightRelated,
        onChanged: settings.setHighlightRelated,
      ),
      SettingsToggle(
        title: 'Highlight conflicts',
        subtitle: 'Mark numbers that repeat in a row, column or box',
        value: settings.highlightConflicts,
        onChanged: settings.setHighlightConflicts,
      ),
      SettingsToggle(
        title: 'Smart notes',
        subtitle:
            'Placing a number clears it from notes in its row, '
            'column and box',
        value: settings.autoRemoveNotes,
        onChanged: settings.setAutoRemoveNotes,
      ),
    ];
  }
}
