import 'package:material_ui/material_ui.dart';

import '../daily/streak_tracker.dart';
import '../feedback/ambience.dart';
import '../feedback/game_feedback.dart';
import '../feedback/sound_player.dart';
import '../monetization/ad_config.dart';
import '../monetization/ad_service.dart';
import '../monetization/platform_ads.dart';
import '../monetization/platform_purchases.dart';
import '../monetization/purchase_service.dart';
import '../rewards/streak_reward_plan.dart';
import '../rewards/streak_rewards.dart';
import '../settings/settings_controller.dart';
import '../stats/stats_repository.dart';
import '../storage/key_value_store.dart';
import '../storage/save_slot.dart';
import '../theme/calm_theme.dart';
import 'link_opener.dart';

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
    this.themes = CalmThemes.all,
    AmbienceSound? ambienceSound,
    AmbiencePlayer ambiencePlayer = const SilentAmbiencePlayer(),
    this.interstitialEvery = 3,
    this.links = const BrowserLinkOpener(),
    bool ownSettings = false,
    Map<FeedbackEvent, String> feedbackSounds = GameFeedback.defaultSounds,
  }) : settings = SettingsController(
         store,
         storageKey: settingsKeyFor(gameId, ownSettings: ownSettings),
       ),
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
      soundAssets: feedbackSounds,
    );
    ambience = Ambience(
      settings: settings,
      sound: ambienceSound,
      player: ambiencePlayer,
    );
  }

  /// Where a game's settings are saved.
  ///
  /// Saves, stats, streaks and rewards have always been kept apart by game
  /// id. Settings (and the "Remove Ads" purchase) were not: the first game
  /// saved them under one plain name. On a phone that is harmless, because
  /// every app has its own storage. In a browser, games served from the
  /// same site share storage, so a second game would pick up the first
  /// one's settings (and skip its own tutorial because the other game's
  /// was seen).
  ///
  /// So: every game after the first passes `ownSettings: true`. The first
  /// game keeps the old name, so its players keep their settings.
  static String settingsKeyFor(String gameId, {required bool ownSettings}) =>
      ownSettings
      ? '$gameId.${SettingsController.sharedStorageKey}'
      : SettingsController.sharedStorageKey;

  /// Where a game's "Remove Ads" purchase is remembered (see
  /// [settingsKeyFor]).
  static String purchasesKeyFor(String gameId, {required bool ownSettings}) =>
      ownSettings
      ? '$gameId.${FakePurchaseService.sharedStorageKey}'
      : FakePurchaseService.sharedStorageKey;

  /// Real storage, vibration and sound on the device.
  ///
  /// [themes] are the looks the game offers, its own first. With an
  /// [ambienceSound] the game has a quiet background sound (rain), which
  /// the player can switch off in Settings.
  ///
  /// With an [adConfig], Android and iOS get real AdMob ads. The web (and
  /// a game without a config) gets labeled placeholder ads instead.
  ///
  /// With a [removeAdsProductId], iPhones sell "Remove Ads" through the
  /// App Store under that product id. Everywhere else (and for a game
  /// without one) the purchase is a pretend one that charges nothing.
  ///
  /// [ownSettings] has no default on purpose: see [settingsKeyFor]. New
  /// games pass true.
  ///
  /// [feedbackSounds] lets a game pick its own sound for a moment, e.g. a
  /// ship's horn instead of the chime for a win.
  static Future<GameServices> create({
    required String gameId,
    required bool ownSettings,
    AdConfig? adConfig,
    String? removeAdsProductId,
    List<CalmThemeOption> themes = CalmThemes.all,
    AmbienceSound? ambienceSound,
    Map<FeedbackEvent, String> feedbackSounds = GameFeedback.defaultSounds,
  }) async {
    final store = await SharedPreferencesStore.create();
    final services = GameServices(
      gameId: gameId,
      store: store,
      ads: createAdService(adConfig),
      purchases: createPurchaseService(
        store,
        fakeStorageKey: purchasesKeyFor(gameId, ownSettings: ownSettings),
        removeAdsProductId: removeAdsProductId,
      ),
      sounds: AudioplayersSoundPlayer(),
      themes: themes,
      ambienceSound: ambienceSound,
      ambiencePlayer: ambienceSound == null
          ? const SilentAmbiencePlayer()
          : AudioplayersAmbiencePlayer(),
      ownSettings: ownSettings,
      feedbackSounds: feedbackSounds,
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
    bool ownSettings = false,
    List<CalmThemeOption> themes = CalmThemes.all,
    AmbienceSound? ambienceSound,
    Map<FeedbackEvent, String> feedbackSounds = GameFeedback.defaultSounds,
  }) {
    final s = store ?? MemoryStore();
    return GameServices(
      gameId: gameId,
      store: s,
      ads: FakeAdService(rewardedDuration: Duration.zero),
      purchases: FakePurchaseService(
        s,
        storageKey: purchasesKeyFor(gameId, ownSettings: ownSettings),
      ),
      haptics: RecordingHaptics(),
      sounds: RecordingSoundPlayer(),
      links: RecordingLinkOpener(),
      themes: themes,
      ambienceSound: ambienceSound,
      ambiencePlayer: RecordingAmbiencePlayer(),
      ownSettings: ownSettings,
      feedbackSounds: feedbackSounds,
    );
  }

  final String gameId;
  final KeyValueStore store;
  final AdService ads;
  final PurchaseService purchases;

  /// Opens web pages (the privacy policy, the support page).
  final LinkOpener links;
  final SettingsController settings;
  final StatsRepository stats;
  final StreakTracker streak;

  /// Streak milestones and what the player earned from them (free hints,
  /// themes, badges).
  late final StreakRewards rewards;

  /// Vibration and sound effects, each behind its own setting.
  late final GameFeedback feedback;

  /// The game's quiet background sound, if it has one, behind its own
  /// setting.
  late final Ambience ambience;

  /// Show an interstitial after every N finished games.
  final int interstitialEvery;
  int _finishedGames = 0;
  bool _interstitialDue = false;

  Future<void> initialize() async {
    await purchases.initialize();
    // A player who paid to remove ads gets no ad software at all: no
    // consent form, no tracking question, nothing sent to the ad network.
    // (Otherwise this returns at once; consent and ad loading carry on in
    // the background.)
    if (!purchases.adsRemoved) await ads.initialize();
    // Players who already had a streak before rewards existed get the
    // milestones they passed.
    await rewards.catchUp();
  }

  /// The looks this game offers. The first is the one its players start
  /// with, and is always theirs to use.
  final List<CalmThemeOption> themes;

  /// The color theme to show: the player's pick, as long as this game
  /// offers it and it is unlocked. Otherwise the game's own look.
  CalmThemeOption get theme {
    final id = settings.themeId;
    for (final theme in themes) {
      if (theme.id == id && rewards.isThemeUnlocked(theme.id)) return theme;
    }
    return themes.first;
  }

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

  /// Asks the player to watch a rewarded video and says how it went.
  /// Players who bought "Remove Ads" get the reward straight away.
  Future<RewardedAdResult> earnReward(
    BuildContext context, {
    required String placement,
  }) {
    if (purchases.adsRemoved) return Future.value(RewardedAdResult.rewarded);
    // A video has its own sound: no rain over it.
    return ambience.quietWhile(
      () => ads.showRewarded(context, placement: placement),
    );
  }

  /// Gets the player a hint. Free for players who removed ads; otherwise a
  /// free hint from the streak rewards is used if there is one, and only
  /// then is a rewarded video shown.
  Future<RewardedAdResult> earnHint(BuildContext context) async {
    if (purchases.adsRemoved) return RewardedAdResult.rewarded;
    if (rewards.hints > 0) {
      return await rewards.spendHint()
          ? RewardedAdResult.rewarded
          : RewardedAdResult.unavailable;
    }
    return earnReward(context, placement: 'hint');
  }

  /// Call when a game has been finished. Every [interstitialEvery] games
  /// this makes a full-screen ad due; it is shown by
  /// [showInterstitialIfDue], never by this.
  void onGameFinished() {
    _finishedGames++;
    if (interstitialEvery > 0 && _finishedGames % interstitialEvery == 0) {
      _interstitialDue = true;
    }
  }

  /// Call at a natural break between games (for example when the player
  /// leaves the results screen). Shows a full-screen ad if one is due and
  /// completes when it is closed. Never shows one to players who removed
  /// ads.
  Future<void> showInterstitialIfDue(BuildContext context) async {
    if (!_interstitialDue) return;
    _interstitialDue = false;
    if (purchases.adsRemoved) return;
    await ambience.quietWhile(
      () => ads.showInterstitial(context, placement: 'game_end'),
    );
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

/// The strip a banner ad lives in. Put it in a `Column` beside the game
/// (never over it). It keeps its height while the ad loads, folds away if
/// none can be loaded, and is gone entirely once ads are removed.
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
