import 'package:material_ui/material_ui.dart';

import '../feedback/game_feedback.dart';
import '../monetization/purchase_service.dart';
import '../services/game_services.dart';
import '../theme/calm_theme.dart';
import '../theme/theme_picker.dart';

/// A small-caps heading between groups of settings.
class SettingsSection extends StatelessWidget {
  const SettingsSection(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: CalmColors.of(context).textMuted,
          fontSize: 12,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

/// One on/off setting with a line of explanation. A null [onChanged] locks
/// the switch.
class SettingsToggle extends StatelessWidget {
  const SettingsToggle({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      title: Text(title),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: CalmColors.of(context).textMuted),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}

/// The settings screen every game shares: color theme, vibration and
/// sound, larger text, "How to play", Remove Ads, privacy choices and
/// resetting statistics.
///
/// A game adds its own switches with [gameplay]; they appear under a
/// "Gameplay" heading (which is left out if there are none).
class GameSettingsScreen extends StatelessWidget {
  const GameSettingsScreen({
    super.key,
    required this.onHowToPlay,
    required this.howToPlaySubtitle,
    required this.adsRemovedMessage,
    this.gameplay,
    this.largerTextSubtitle = 'Bigger numbers and text',
    this.reduceMotionToggle = false,
  });

  /// Opens the game's tutorial (see `openHowToPlay`).
  final void Function(BuildContext context) onHowToPlay;

  /// "A quick tour in four cards"
  final String howToPlaySubtitle;

  /// The thank-you under "Remove ads" once it is owned. It should say what
  /// became free in this game.
  final String adsRemovedMessage;

  /// The game's own settings. Rebuilt whenever a setting changes.
  final List<Widget> Function(BuildContext context)? gameplay;

  final String largerTextSubtitle;

  /// Adds a "Reduce motion" switch under Accessibility. For games with a
  /// lot of movement (the shell applies the setting, see `CalmGameApp`).
  final bool reduceMotionToggle;

  @override
  Widget build(BuildContext context) {
    final services = GameServices.of(context);
    final colors = CalmColors.of(context);
    final settings = services.settings;
    final purchases = services.purchases;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: Listenable.merge([settings, purchases]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const SettingsSection('Appearance'),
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
            if (gameplay != null) ...[
              const SettingsSection('Gameplay'),
              ...gameplay!(context),
            ],
            const SettingsSection('Feedback'),
            SettingsToggle(
              title: 'Vibration',
              subtitle: 'A light tap for moves, mistakes and wins',
              value: settings.hapticsEnabled,
              onChanged: settings.setHapticsEnabled,
            ),
            SettingsToggle(
              title: 'Sound effects',
              subtitle: 'Soft sounds for moves, mistakes and wins',
              value: settings.soundEnabled,
              onChanged: (on) async {
                await settings.setSoundEnabled(on);
                // Let the player hear what they just switched on.
                if (on) services.feedback.play(FeedbackEvent.place);
              },
            ),
            const SettingsSection('Accessibility'),
            SettingsToggle(
              title: 'Larger text',
              subtitle: largerTextSubtitle,
              value: settings.largerText,
              onChanged: settings.setLargerText,
            ),
            if (reduceMotionToggle)
              SettingsToggle(
                title: 'Reduce motion',
                subtitle: 'Still water, no shaking or flashes',
                value: settings.reduceMotion,
                onChanged: settings.setReduceMotion,
              ),
            const SettingsSection('Help'),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: const Text('How to play'),
              subtitle: Text(
                howToPlaySubtitle,
                style: TextStyle(color: colors.textMuted),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => onHowToPlay(context),
            ),
            const SettingsSection('Ads'),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: const Text('Remove ads'),
              subtitle: Text(
                purchases.adsRemoved
                    ? adsRemovedMessage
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
            const SettingsSection('Data'),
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
