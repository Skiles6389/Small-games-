import 'package:material_ui/material_ui.dart';

import '../daily/streak_tracker.dart';
import '../feedback/game_feedback.dart';
import '../feedback/sound_player.dart';
import '../monetization/ad_service.dart';
import '../monetization/purchase_service.dart';
import '../rewards/streak_reward_plan.dart';
import '../rewards/streak_rewards.dart';
import '../settings/settings_controller.dart';
import '../stats/stats_repository.dart';
import '../storage/key_value_store.dart';
import '../storage/save_slot.dart';
import '../theme/calm_theme.dart';

/// What solving a daily puzzle did to the streak, and what it earned.
@immutable
class DailyCompletion {
  const DailyCompletion({required this.streak, this.rewards = const []});

  final StreakUpdate streak;

  /// Rewards unlocked by this solve (usually none).
  final List<GrantedReward> rewards;
}

/// Everything a game needs from the outside world, created once at startup.
///
/// Screens get it with `GameServices.of(context)`.
class GameServices {
  GameServices({
    required this.gameId,
    required this.store,
    required this.ads,
    required this.purchases,
    HapticsDriver haptics = const SystemHaptics(),
    SoundPlayer sounds = const SilentSoundPlayer(),
    StreakRewardPlan rewardPlan = StreakRewardPlan.standard,
    this.interstitialEvery = 3,
  }) : settings = SettingsController(store),
       stats = StatsRepository(store, gameId: gameId),
       streak = StreakTracker(store, gameId: gameId) {
    rewards = StreakRewards(
      store,
      gameId: gameId,
      streak: streak,
      plan: rewardPlan,
    );
    feedback = GameFeedback(
      settings: settings,
      haptics: haptics,
      sounds: sounds,
    );
  }

  /// Real storage, vibration and sound on the device, fake ads and
  /// purchases.
  static Future<GameServices> create({required String gameId}) async {
    final store = await SharedPreferencesStore.create();
    final services = GameServices(
      gameId: gameId,
      store: store,
      ads: FakeAdService(),
      purchases: FakePurchaseService(store),
      sounds: AudioplayersSoundPlayer(),
    );
    await services.initialize();
    return services;
  }

  /// Memory-only services with instant fake ads. Vibration and sounds are
  /// only recorded (see [RecordingHaptics] and [RecordingSoundPlayer]).
  /// Meant for tests.
  factory GameServices.inMemory({
    String gameId = 'test',
    KeyValueStore? store,
  }) {
    final s = store ?? MemoryStore();
    return GameServices(
      gameId: gameId,
      store: s,
      ads: FakeAdService(rewardedDuration: Duration.zero),
      purchases: FakePurchaseService(s),
      haptics: RecordingHaptics(),
      sounds: RecordingSoundPlayer(),
    );
  }

  final String gameId;
  final KeyValueStore store;
  final AdService ads;
  final PurchaseService purchases;
  final SettingsController settings;
  final StatsRepository stats;
  final StreakTracker streak;

  /// Streak milestones and what the player earned from them (free hints,
  /// themes, badges).
  late final StreakRewards rewards;

  /// Vibration and sound effects, each behind its own setting.
  late final GameFeedback feedback;

  /// Show an interstitial after every N finished games.
  final int interstitialEvery;
  int _finishedGames = 0;

  Future<void> initialize() async {
    await ads.initialize();
    await purchases.initialize();
    // Players who already had a streak before rewards existed get the
    // milestones they passed.
    await rewards.catchUp();
  }

  /// The color theme to show: the player's pick, as long as it is unlocked.
  CalmThemeOption get theme => rewards.isThemeUnlocked(settings.themeId)
      ? CalmThemes.byId(settings.themeId)
      : CalmThemes.standard;

  /// Call when the daily puzzle for [day] is solved. Adds the day to the
  /// streak (once), spends a streak freeze if one was needed, and hands
  /// out any reward the new streak length earns.
  Future<DailyCompletion> completeDaily(DateTime day) async {
    final update = await streak.recordCompletion(day);
    if (!update.counted) return DailyCompletion(streak: update);
    final granted = await rewards.onStreakAdvanced(
      date: day,
      from: update.previousStreak,
      to: update.streak,
    );
    return DailyCompletion(streak: update, rewards: granted);
  }

  SaveSlot saveSlot(String name) => SaveSlot(store, gameId: gameId, name: name);

  /// Asks the player to watch a rewarded ad. Returns true if they earned the
  /// reward. Players who bought "Remove Ads" get the reward straight away.
  Future<bool> earnReward(
    BuildContext context, {
    required String placement,
  }) async {
    if (purchases.adsRemoved) return true;
    final result = await ads.showRewarded(context, placement: placement);
    return result == RewardedAdResult.rewarded;
  }

  /// Gets the player a hint. Free for players who removed ads; otherwise a
  /// free hint from the streak rewards is used if there is one, and only
  /// then is a rewarded ad shown. Returns true if the hint was earned.
  Future<bool> earnHint(BuildContext context) {
    if (purchases.adsRemoved) return Future.value(true);
    if (rewards.hints > 0) return rewards.spendHint();
    return earnReward(context, placement: 'hint');
  }

  /// Call when a game ends; shows an interstitial every [interstitialEvery]
  /// games unless ads were removed.
  Future<void> onGameFinished(BuildContext context) async {
    _finishedGames++;
    if (purchases.adsRemoved || interstitialEvery <= 0) return;
    if (_finishedGames % interstitialEvery == 0) {
      await ads.showInterstitial(context, placement: 'game_end');
    }
  }

  static GameServices of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<GameServicesScope>();
    assert(scope != null, 'Wrap the app in a GameServicesScope');
    return scope!.services;
  }
}

/// Makes [GameServices] available to every widget below it.
class GameServicesScope extends InheritedWidget {
  const GameServicesScope({
    super.key,
    required this.services,
    required super.child,
  });

  final GameServices services;

  @override
  bool updateShouldNotify(GameServicesScope oldWidget) =>
      services != oldWidget.services;
}

/// A banner ad slot that disappears once ads are removed.
class AdBannerSlot extends StatelessWidget {
  const AdBannerSlot({super.key, required this.placement});

  final String placement;

  @override
  Widget build(BuildContext context) {
    final services = GameServices.of(context);
    return ListenableBuilder(
      listenable: services.purchases,
      builder: (context, _) => services.purchases.adsRemoved
          ? const SizedBox.shrink()
          : services.ads.buildBanner(context, placement: placement),
    );
  }
}
