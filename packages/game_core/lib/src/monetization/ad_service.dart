import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/calm_theme.dart';
import 'banner_strip.dart';

/// What happened when the player was offered a rewarded video.
enum RewardedAdResult {
  /// The video finished; give the player their reward.
  rewarded,

  /// The player closed the video early; no reward.
  dismissed,

  /// No video could be loaded (offline, no ad to show, ...); no reward.
  unavailable;

  /// True only when the reward should be given.
  bool get earned => this == RewardedAdResult.rewarded;
}

/// Everything a game needs from an ad network.
///
/// Games only talk to this interface. On phones it is backed by
/// `AdMobAdService` (real Google ads); on the web and in tests by
/// [FakeAdService], which shows clearly labeled placeholders.
abstract class AdService {
  /// Starts the ad system. Returns straight away: asking for consent and
  /// loading ads carries on in the background and never delays the game.
  Future<void> initialize();

  /// Shows a "watch a video to get a reward" ad and says how it ended.
  Future<RewardedAdResult> showRewarded(
    BuildContext context, {
    required String placement,
  });

  /// Shows a full-screen ad between games. Completes when it is closed, or
  /// straight away if none is ready.
  Future<void> showInterstitial(
    BuildContext context, {
    required String placement,
  });

  /// A banner ad in its own strip. The strip keeps its height while the ad
  /// loads (so nothing moves when it appears) and folds away if no ad can
  /// be loaded. See [BannerStrip].
  Widget buildBanner(BuildContext context, {required String placement});

  /// True when the player must be given a way to change their privacy
  /// choices (in regions with consent laws). Settings shows an entry then.
  ValueListenable<bool> get privacyOptionsRequired;

  /// Opens the privacy choices form.
  Future<void> showPrivacyOptions();
}

/// Pretend ads: no SDK, no accounts, no network. Used on the web (where
/// AdMob does not exist) so the whole flow can be play-tested, and in tests.
///
/// * Banner: a strip that says "Banner ad placeholder".
/// * Rewarded: a "video ad placeholder" dialog that counts down and then
///   grants the reward. Closing it early gives no reward, like a real ad.
/// * Interstitial: a full-screen placeholder with a Close button.
///
/// With [rewardedDuration] set to zero nothing is shown at all: every call
/// answers instantly, and the `...Shown` lists and the `next...` fields let
/// tests check and steer what happens.
class FakeAdService implements AdService {
  FakeAdService({
    this.rewardedDuration = const Duration(seconds: 5),
    this.bannerLoadDelay = Duration.zero,
    this.bannerLoads = true,
  });

  /// How long the pretend video "plays". [Duration.zero] means no dialogs.
  final Duration rewardedDuration;

  /// How long the pretend banner takes to "load".
  final Duration bannerLoadDelay;

  /// False makes the pretend banner fail to load (the strip folds away).
  bool bannerLoads;

  /// What the next rewarded ads answer when no dialog is shown (tests).
  RewardedAdResult nextRewardedResult = RewardedAdResult.rewarded;

  /// The placement of every rewarded ad that was asked for, in order.
  final List<String> rewardedShown = [];

  /// The placement of every interstitial that was asked for, in order.
  final List<String> interstitialsShown = [];

  final ValueNotifier<bool> _privacyOptionsRequired = ValueNotifier(false);

  /// How many times the privacy choices form was opened.
  int privacyOptionsShown = 0;

  bool get _instant => rewardedDuration == Duration.zero;

  @override
  Future<void> initialize() async {}

  @override
  Future<RewardedAdResult> showRewarded(
    BuildContext context, {
    required String placement,
  }) async {
    rewardedShown.add(placement);
    if (_instant) return nextRewardedResult;
    final result = await showDialog<RewardedAdResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FakeRewardedDialog(duration: rewardedDuration),
    );
    return result ?? RewardedAdResult.dismissed;
  }

  @override
  Future<void> showInterstitial(
    BuildContext context, {
    required String placement,
  }) async {
    interstitialsShown.add(placement);
    if (_instant) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _FakeInterstitial(),
    );
  }

  @override
  Widget buildBanner(BuildContext context, {required String placement}) =>
      _FakeBanner(loadDelay: bannerLoadDelay, loads: bannerLoads);

  @override
  ValueListenable<bool> get privacyOptionsRequired => _privacyOptionsRequired;

  /// Lets a test pretend the player is in a region with consent laws.
  set privacyOptionsNeeded(bool value) => _privacyOptionsRequired.value = value;

  @override
  Future<void> showPrivacyOptions() async {
    privacyOptionsShown++;
  }
}

class _FakeRewardedDialog extends StatefulWidget {
  const _FakeRewardedDialog({required this.duration});

  final Duration duration;

  @override
  State<_FakeRewardedDialog> createState() => _FakeRewardedDialogState();
}

class _FakeRewardedDialogState extends State<_FakeRewardedDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    _progress.forward().whenComplete(() {
      if (mounted) Navigator.of(context).pop(RewardedAdResult.rewarded);
    });
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return AlertDialog(
      title: const Text('Video ad placeholder'),
      content: AnimatedBuilder(
        animation: _progress,
        builder: (context, _) {
          final left =
              (widget.duration.inMilliseconds * (1 - _progress.value) / 1000)
                  .ceil();
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'On a phone, a short video ad plays here. This stand-in '
                'just counts down.',
                style: TextStyle(color: colors.textMuted),
              ),
              const SizedBox(height: 20),
              Container(
                height: 96,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.surfaceHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.play_circle_outline_rounded,
                      color: colors.accent,
                      size: 34,
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Reward in $left',
                          key: const ValueKey('fake-video-countdown'),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: _progress.value),
              ),
            ],
          );
        },
      ),
      actionsOverflowButtonSpacing: 4,
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(RewardedAdResult.unavailable),
          child: const Text('Pretend no video loaded'),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(RewardedAdResult.dismissed),
          child: const Text('Close early'),
        ),
      ],
    );
  }
}

class _FakeInterstitial extends StatelessWidget {
  const _FakeInterstitial();

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Dialog.fullscreen(
      backgroundColor: colors.background,
      child: SafeArea(
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.ad_units_outlined,
                      size: 48,
                      color: colors.textMuted,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Full-screen ad placeholder',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'On a phone, an ad shows here between games, after '
                      'every few wins.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.textMuted),
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: 'Close ad',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FakeBanner extends StatefulWidget {
  const _FakeBanner({required this.loadDelay, required this.loads});

  final Duration loadDelay;
  final bool loads;

  @override
  State<_FakeBanner> createState() => _FakeBannerState();
}

class _FakeBannerState extends State<_FakeBanner> {
  late BannerState _state = widget.loadDelay == Duration.zero
      ? _loadedState
      : BannerState.loading;

  BannerState get _loadedState =>
      widget.loads ? BannerState.loaded : BannerState.failed;

  @override
  void initState() {
    super.initState();
    if (_state == BannerState.loading) {
      Future.delayed(widget.loadDelay, () {
        if (mounted) setState(() => _state = _loadedState);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => BannerStrip(
        height: BannerStrip.typicalHeight(constraints.maxWidth),
        state: _state,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.gridLine),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: colors.surfaceHigh,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'Ad',
                  style: TextStyle(
                    color: colors.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Banner ad placeholder',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.textMuted, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
