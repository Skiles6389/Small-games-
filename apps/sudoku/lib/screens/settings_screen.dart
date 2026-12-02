import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/sudoku_settings.dart';
import 'tutorial.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = GameServices.of(context);
    final colors = CalmColors.of(context);
    final settings = services.settings;
    final purchases = services.purchases;

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: colors.textMuted,
          fontSize: 12,
          letterSpacing: 1.2,
        ),
      ),
    );

    Widget toggle(
      String title,
      String subtitle,
      bool value,
      ValueChanged<bool>? onChanged,
    ) => SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      title: Text(title),
      subtitle: Text(subtitle, style: TextStyle(color: colors.textMuted)),
      value: value,
      onChanged: onChanged,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: Listenable.merge([settings, purchases]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            section('Appearance'),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Color theme',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Keep a daily streak going to unlock more.',
                    style: TextStyle(color: colors.textMuted, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  const ThemePicker(),
                ],
              ),
            ),
            section('Gameplay'),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Mistake limit',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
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
            toggle(
              'Show mistakes',
              settings.mistakeLimit > 0
                  ? 'Always on with a mistake limit'
                  : 'Wrong numbers turn red',
              settings.showMistakes || settings.mistakeLimit > 0,
              settings.mistakeLimit > 0 ? null : settings.setShowMistakes,
            ),
            toggle(
              'Highlight same numbers',
              'Light up every cell with the selected number',
              settings.highlightSameNumbers,
              settings.setHighlightSameNumbers,
            ),
            toggle(
              'Highlight row, column and box',
              'Shade the cells related to the selection',
              settings.highlightRelated,
              settings.setHighlightRelated,
            ),
            toggle(
              'Highlight conflicts',
              'Mark numbers that repeat in a row, column or box',
              settings.highlightConflicts,
              settings.setHighlightConflicts,
            ),
            toggle(
              'Smart notes',
              'Placing a number clears it from notes in its row, '
                  'column and box',
              settings.autoRemoveNotes,
              settings.setAutoRemoveNotes,
            ),
            section('Feedback'),
            toggle(
              'Vibration',
              'A light tap for moves, mistakes and wins',
              settings.hapticsEnabled,
              settings.setHapticsEnabled,
            ),
            toggle(
              'Sound effects',
              'Soft sounds for moves, mistakes and wins',
              settings.soundEnabled,
              (on) async {
                await settings.setSoundEnabled(on);
                // Let the player hear what they just switched on.
                if (on) services.feedback.play(FeedbackEvent.place);
              },
            ),
            section('Accessibility'),
            toggle(
              'Larger text',
              'Bigger numbers, notes and text',
              settings.largerText,
              settings.setLargerText,
            ),
            section('Help'),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: const Text('How to play'),
              subtitle: Text(
                'A quick tour in four cards',
                style: TextStyle(color: colors.textMuted),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => openTutorial(context),
            ),
            section('Ads'),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: const Text('Remove ads'),
              subtitle: Text(
                purchases.adsRemoved
                    ? 'Thanks! No ads, and hints and the extra life are free.'
                    : 'Test purchase · ${purchases.removeAdsPrice}',
                style: TextStyle(color: colors.textMuted),
              ),
              trailing: purchases.adsRemoved
                  ? Icon(Icons.check_rounded, color: colors.accent)
                  : const Icon(Icons.chevron_right_rounded),
              onTap: purchases.adsRemoved ? null : purchases.buyRemoveAds,
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: const Text('Restore purchases'),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                await purchases.restorePurchases();
                messenger.showSnackBar(
                  const SnackBar(content: Text('Purchases restored')),
                );
              },
            ),
            // Only shown where the law gives players this choice.
            ValueListenableBuilder<bool>(
              valueListenable: services.ads.privacyOptionsRequired,
              builder: (context, required, _) => required
                  ? ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 24,
                      ),
                      title: const Text('Privacy choices'),
                      subtitle: Text(
                        'Change what you agreed to for ads',
                        style: TextStyle(color: colors.textMuted),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: services.ads.showPrivacyOptions,
                    )
                  : const SizedBox.shrink(),
            ),
            if (purchases is FakePurchaseService && purchases.adsRemoved)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: const Text('Bring ads back (testing)'),
                onTap: purchases.resetForTesting,
              ),
            section('Data'),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(
                'Reset statistics',
                style: TextStyle(color: colors.error),
              ),
              onTap: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Reset statistics?'),
                    content: const Text(
                      'Games played, best times and your daily streak will be '
                      'cleared. This cannot be undone.\n\n'
                      'Rewards you earned (hints, freezes, themes and badges) '
                      'are kept.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  await services.stats.reset();
                  await services.streak.reset();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
