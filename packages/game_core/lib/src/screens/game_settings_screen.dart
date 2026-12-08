import 'package:material_ui/material_ui.dart';

import '../feedback/game_feedback.dart';
import '../monetization/purchase_service.dart';
import '../services/game_services.dart';
import '../theme/calm_theme.dart';
import '../theme/theme_picker.dart';
import '../widgets/calm_scaffold.dart';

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

/// A web page the settings screen links to.
@immutable
class AboutLink {
  const AboutLink({
    required this.title,
    required this.subtitle,
    required this.url,
  });

  final String title;
  final String subtitle;
  final Uri url;
}

/// What the settings screen says about the game under "About".
@immutable
class GameAbout {
  const GameAbout({required this.links, this.credit});

  /// The privacy policy first, then support.
  final List<AboutLink> links;

  /// A line at the very bottom of the screen, e.g. who made the game.
  final String? credit;
}

/// "Remove ads" and "Restore purchases", with what the store had to say
/// about each try.
class _PurchaseTiles extends StatefulWidget {
  const _PurchaseTiles({required this.adsRemovedMessage});

  final String adsRemovedMessage;

  @override
  State<_PurchaseTiles> createState() => _PurchaseTilesState();
}

class _PurchaseTilesState extends State<_PurchaseTiles> {
  /// True while the store is busy with a purchase or a restore: no
  /// second one is started meanwhile.
  bool _busy = false;

  void _say(ScaffoldMessengerState messenger, String? message) {
    if (message == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _buy() async {
    if (_busy) return;
    final purchases = GameServices.of(context).purchases;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final result = await purchases.buyRemoveAds();
    if (mounted) setState(() => _busy = false);
    _say(messenger, switch (result) {
      // (The tile itself now says thank you.)
      PurchaseResult.purchased => null,
      // Closing the store's sheet needs no comment.
      PurchaseResult.cancelled => null,
      PurchaseResult.failed =>
        "The purchase didn't go through, and you have not been charged. "
            'Please try again later.',
      PurchaseResult.pending =>
        'Waiting for approval. Ads will go away as soon as the purchase '
            'is approved.',
      PurchaseResult.unavailable =>
        "This purchase isn't available right now. Please check your "
            'connection and try again later.',
    });
  }

  Future<void> _restore() async {
    if (_busy) return;
    final purchases = GameServices.of(context).purchases;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final result = await purchases.restorePurchases();
    if (mounted) setState(() => _busy = false);
    _say(messenger, switch (result) {
      RestoreResult.restored => 'Purchases restored. Ads are removed.',
      RestoreResult.nothingToRestore =>
        'No earlier purchase was found for this account.',
      RestoreResult.failed =>
        "The store couldn't be reached. Please check your connection and "
            'try again later.',
    });
  }

  @override
  Widget build(BuildContext context) {
    final purchases = GameServices.of(context).purchases;
    final colors = CalmColors.of(context);
    final price = purchases.removeAdsPrice;
    final String subtitle;
    if (purchases.adsRemoved) {
      subtitle = widget.adsRemovedMessage;
    } else if (purchases.isPretend) {
      subtitle = 'Test purchase · $price';
    } else if (price != null) {
      subtitle = '$price · Pay once, keep it for good';
    } else {
      subtitle = 'Pay once, keep it for good';
    }
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: const Text('Remove ads'),
          subtitle: Text(subtitle, style: TextStyle(color: colors.textMuted)),
          trailing: purchases.adsRemoved
              ? Icon(Icons.check_rounded, color: colors.accent)
              : _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.chevron_right_rounded),
          onTap: purchases.adsRemoved || _busy ? null : _buy,
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: const Text('Restore purchases'),
          subtitle: Text(
            'Already paid to remove ads? Get it back here',
            style: TextStyle(color: colors.textMuted),
          ),
          onTap: _busy ? null : _restore,
        ),
      ],
    );
  }
}

/// The settings screen every game shares: color theme, vibration and
/// sound, larger text, "How to play", Remove Ads, privacy choices, links
/// to the privacy policy and support, and resetting statistics.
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
    this.reduceMotionSubtitle = 'Still water, no shaking or flashes',
    this.about,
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

  /// What that switch stops, in the game's own words.
  final String reduceMotionSubtitle;

  /// Links to the game's privacy policy and support page, and who made
  /// it. They appear under an "About" heading (left out if null). The
  /// App Store requires the privacy policy to be reachable from inside
  /// the app.
  final GameAbout? about;

  /// Opens [link] in the browser, or says where it is if that fails (so
  /// that it can still be typed in).
  static Future<void> _open(BuildContext context, AboutLink link) async {
    final services = GameServices.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (await services.links.open(link.url)) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text("That page couldn't be opened. It is at ${link.url}"),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final services = GameServices.of(context);
    final colors = CalmColors.of(context);
    final settings = services.settings;
    final purchases = services.purchases;

    return CalmScaffold(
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
            if (services.ambience.sound case final ambience?)
              SettingsToggle(
                title: ambience.title,
                subtitle: ambience.subtitle,
                value: settings.ambienceEnabled,
                onChanged: settings.setAmbienceEnabled,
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
                subtitle: reduceMotionSubtitle,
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
            _PurchaseTiles(adsRemovedMessage: adsRemovedMessage),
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
            if (about != null) ...[
              const SettingsSection('About'),
              for (final link in about!.links)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(link.title),
                  subtitle: Text(
                    link.subtitle,
                    style: TextStyle(color: colors.textMuted),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 20),
                  onTap: () => _open(context, link),
                ),
            ],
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
            if (about?.credit != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
                child: Text(
                  about!.credit!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.textMuted, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
