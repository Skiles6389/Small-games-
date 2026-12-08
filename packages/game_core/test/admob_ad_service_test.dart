import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// Stands in for Google's ads SDK: remembers what was asked of it, in
/// order, and answers the way each test says.
class FakeAdsSdk implements AdsSdk {
  final List<String> log = [];

  ConsentOutcome consent = const ConsentOutcome(canRequestAds: true);
  ConsentOutcome? consentAfterPrivacyOptions;

  /// When set, the consent step waits for this (a form left open).
  Completer<void>? consentGate;
  bool consentThrows = false;
  bool trackingAllowed = true;

  bool rewardedLoads = true;
  Duration rewardedLoadTime = Duration.zero;
  RewardedAdResult rewardedResult = RewardedAdResult.rewarded;

  /// When set, a shown video stays open until this completes.
  Completer<void>? rewardedOpen;
  bool interstitialLoads = true;
  bool bannerLoads = true;
  Duration bannerLoadTime = Duration.zero;
  SdkBannerSize? bannerSize = const SdkBannerSize(390, 61);

  final List<FakeRewarded> rewardedAds = [];
  final List<FakeInterstitial> interstitials = [];
  final List<FakeBanner> banners = [];

  /// The "non-personalized" flag of every ad request, in order.
  final List<bool> nonPersonalized = [];

  int count(String entry) => log.where((e) => e == entry).length;

  @override
  Future<ConsentOutcome> gatherConsent() async {
    log.add('consent');
    await consentGate?.future;
    if (consentThrows) throw StateError('consent service exploded');
    return consent;
  }

  @override
  Future<ConsentOutcome> showPrivacyOptions() async {
    log.add('privacy options');
    return consentAfterPrivacyOptions ?? consent;
  }

  @override
  Future<bool> requestTrackingPermission() async {
    log.add('tracking prompt');
    return trackingAllowed;
  }

  @override
  Future<void> initialize({List<String> testDeviceIds = const []}) async {
    log.add('initialize $testDeviceIds');
  }

  @override
  Future<SdkBannerSize?> anchoredBannerSize(int width) async {
    log.add('banner size for $width');
    return bannerSize;
  }

  @override
  Future<SdkBanner?> loadBanner({
    required String unitId,
    required SdkBannerSize size,
    required bool nonPersonalized,
  }) async {
    log.add('load banner $unitId');
    this.nonPersonalized.add(nonPersonalized);
    if (bannerLoadTime > Duration.zero) {
      await Future<void>.delayed(bannerLoadTime);
    }
    if (!bannerLoads) return null;
    final banner = FakeBanner(size);
    banners.add(banner);
    return banner;
  }

  @override
  Future<SdkInterstitial?> loadInterstitial({
    required String unitId,
    required bool nonPersonalized,
  }) async {
    log.add('load interstitial $unitId');
    this.nonPersonalized.add(nonPersonalized);
    if (!interstitialLoads) return null;
    final ad = FakeInterstitial(this);
    interstitials.add(ad);
    return ad;
  }

  @override
  Future<SdkRewarded?> loadRewarded({
    required String unitId,
    required bool nonPersonalized,
  }) async {
    log.add('load rewarded $unitId');
    this.nonPersonalized.add(nonPersonalized);
    if (rewardedLoadTime > Duration.zero) {
      await Future<void>.delayed(rewardedLoadTime);
    }
    if (!rewardedLoads) return null;
    final ad = FakeRewarded(this);
    rewardedAds.add(ad);
    return ad;
  }
}

class FakeRewarded implements SdkRewarded {
  FakeRewarded(this.sdk);

  final FakeAdsSdk sdk;
  int shown = 0;
  bool disposed = false;

  @override
  Future<RewardedAdResult> show() async {
    shown++;
    sdk.log.add('show rewarded');
    await sdk.rewardedOpen?.future;
    return sdk.rewardedResult;
  }

  @override
  void dispose() => disposed = true;
}

class FakeInterstitial implements SdkInterstitial {
  FakeInterstitial(this.sdk);

  final FakeAdsSdk sdk;
  int shown = 0;
  bool disposed = false;

  @override
  Future<void> show() async {
    shown++;
    sdk.log.add('show interstitial');
  }

  @override
  void dispose() => disposed = true;
}

class FakeBanner implements SdkBanner {
  FakeBanner(this.size);

  final SdkBannerSize size;
  bool disposed = false;

  @override
  Widget get view => SizedBox(
    key: const ValueKey('real-banner'),
    width: size.width,
    height: size.height,
  );

  @override
  void dispose() => disposed = true;
}

const units = AdUnitIds.googleTestAndroid;

AdMobAdService serviceFor(
  FakeAdsSdk sdk, {
  bool adsIfConsentUnavailable = true,
  DateTime Function()? clock,
}) {
  final ads = AdMobAdService(
    sdk: sdk,
    units: units,
    testDeviceIds: const ['my-phone'],
    adsIfConsentUnavailable: adsIfConsentUnavailable,
    retryDelay: const Duration(seconds: 30),
    clock: clock,
  );
  addTearDown(ads.dispose);
  return ads;
}

/// Pumps a bare app and returns a context that dialogs can be shown from.
Future<BuildContext> pumpHost(WidgetTester tester, {Widget? body}) async {
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      theme: CalmTheme.build(),
      home: Scaffold(
        body: Builder(
          builder: (c) {
            context = c;
            return body ?? const SizedBox();
          },
        ),
      ),
    ),
  );
  return context;
}

void main() {
  group('start-up', () {
    test('consent first, then tracking, then the SDK, then ads', () async {
      final sdk = FakeAdsSdk();
      final ads = serviceFor(sdk);
      await ads.initialize();
      await ads.ready;
      await Future<void>.delayed(Duration.zero);

      expect(sdk.log, [
        'consent',
        'tracking prompt',
        'initialize [my-phone]',
        'load rewarded ${units.rewarded}',
        'load interstitial ${units.interstitial}',
      ]);
      expect(ads.canLoadAds, isTrue);
      expect(ads.nonPersonalized, isFalse);
      expect(sdk.nonPersonalized, [false, false]);
    });

    test(
      'never holds up the game, even with a consent form left open',
      () async {
        final sdk = FakeAdsSdk()..consentGate = Completer<void>();
        final ads = serviceFor(sdk);
        // Returns although the form is still on screen.
        await ads.initialize();
        expect(sdk.log, ['consent']);
        expect(ads.canLoadAds, isFalse, reason: 'no ads before an answer');

        sdk.consentGate!.complete();
        await ads.ready;
        expect(ads.canLoadAds, isTrue);
        expect(sdk.count('consent'), 1, reason: 'asked once, however often');
        await ads.initialize();
        await ads.ready;
        expect(sdk.count('consent'), 1);
        expect(sdk.count('initialize [my-phone]'), 1);
      },
    );

    test('consent required but not given: no ads at all', () async {
      final sdk = FakeAdsSdk()
        ..consent = const ConsentOutcome(
          canRequestAds: false,
          privacyOptionsRequired: true,
        );
      final ads = serviceFor(sdk);
      await ads.ready;
      expect(sdk.log, ['consent'], reason: 'the SDK is not even started');
      expect(ads.canLoadAds, isFalse);
      expect(ads.privacyOptionsRequired.value, isTrue);
    });

    test('consent check failed: non-personalized ads as a fallback', () async {
      final sdk = FakeAdsSdk()
        ..consent = const ConsentOutcome(
          canRequestAds: false,
          checkFailed: true,
        );
      final ads = serviceFor(sdk);
      await ads.ready;
      await Future<void>.delayed(Duration.zero);
      expect(ads.canLoadAds, isTrue);
      expect(ads.nonPersonalized, isTrue);
      expect(sdk.nonPersonalized, [true, true]);
    });

    test('consent check failed, fallback switched off: no ads', () async {
      final sdk = FakeAdsSdk()
        ..consent = const ConsentOutcome(
          canRequestAds: false,
          checkFailed: true,
        );
      final ads = serviceFor(sdk, adsIfConsentUnavailable: false);
      await ads.ready;
      expect(ads.canLoadAds, isFalse);
      expect(sdk.log, ['consent']);
    });

    test('tracking refused on an iPhone: non-personalized ads', () async {
      final sdk = FakeAdsSdk()..trackingAllowed = false;
      final ads = serviceFor(sdk);
      await ads.ready;
      await Future<void>.delayed(Duration.zero);
      expect(ads.canLoadAds, isTrue);
      expect(ads.nonPersonalized, isTrue);
      expect(sdk.nonPersonalized, [true, true]);
    });

    test(
      'a crash in the consent service means no ads, not a broken game',
      () async {
        final sdk = FakeAdsSdk()..consentThrows = true;
        final ads = serviceFor(sdk);
        await ads.initialize();
        await ads.ready;
        expect(ads.canLoadAds, isFalse);
      },
    );

    testWidgets('nothing loads at start: tries again later, a few times only', (
      tester,
    ) async {
      final sdk = FakeAdsSdk()
        ..rewardedLoads = false
        ..interstitialLoads = false;
      final ads = serviceFor(sdk);
      await ads.initialize();
      await tester.pump();
      expect(sdk.count('load rewarded ${units.rewarded}'), 1);

      await tester.pump(const Duration(seconds: 31));
      expect(sdk.count('load rewarded ${units.rewarded}'), 2);
      sdk.rewardedLoads = true;
      await tester.pump(const Duration(seconds: 31));
      expect(sdk.count('load rewarded ${units.rewarded}'), 3);
      expect(sdk.rewardedAds, hasLength(1));

      await tester.pump(const Duration(minutes: 10));
      expect(sdk.count('load rewarded ${units.rewarded}'), 3);
      expect(
        sdk.count('load interstitial ${units.interstitial}'),
        3,
        reason: 'gives up instead of hammering the network',
      );
    });
  });

  group('rewarded video', () {
    testWidgets('watched to the end: rewarded, and the next one is fetched', (
      tester,
    ) async {
      final sdk = FakeAdsSdk();
      final ads = serviceFor(sdk);
      final context = await pumpHost(tester);
      await ads.ready;
      await tester.pump();

      final result = await ads.showRewarded(context, placement: 'extra_life');
      expect(result, RewardedAdResult.rewarded);
      expect(find.text('Loading video…'), findsNothing, reason: 'was ready');
      expect(sdk.rewardedAds.first.shown, 1);
      expect(sdk.rewardedAds.first.disposed, isTrue);
      await tester.pump();
      expect(sdk.rewardedAds, hasLength(2), reason: 'one ready for next time');
      expect(sdk.rewardedAds.last.shown, 0);
    });

    testWidgets('closed early: no reward', (tester) async {
      final sdk = FakeAdsSdk()..rewardedResult = RewardedAdResult.dismissed;
      final ads = serviceFor(sdk);
      final context = await pumpHost(tester);
      await ads.ready;
      await tester.pump();
      expect(
        await ads.showRewarded(context, placement: 'extra_life'),
        RewardedAdResult.dismissed,
      );
      expect(sdk.rewardedAds.first.disposed, isTrue);
    });

    testWidgets('could not be shown: no reward', (tester) async {
      final sdk = FakeAdsSdk()..rewardedResult = RewardedAdResult.unavailable;
      final ads = serviceFor(sdk);
      final context = await pumpHost(tester);
      await ads.ready;
      await tester.pump();
      expect(
        await ads.showRewarded(context, placement: 'hint'),
        RewardedAdResult.unavailable,
      );
    });

    testWidgets('not ready yet: says "Loading video", then plays', (
      tester,
    ) async {
      final sdk = FakeAdsSdk()..rewardedLoadTime = const Duration(seconds: 3);
      final ads = serviceFor(sdk);
      final context = await pumpHost(tester);
      await ads.ready;

      RewardedAdResult? result;
      unawaited(
        ads.showRewarded(context, placement: 'extra_life').then((r) {
          result = r;
        }),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Loading video…'), findsOneWidget);
      expect(result, isNull);
      expect(
        sdk.count('load rewarded ${units.rewarded}'),
        1,
        reason: 'joins the fetch already under way',
      );

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Loading video…'), findsNothing);
      expect(result, RewardedAdResult.rewarded);
    });

    testWidgets('nothing to load: unavailable, with no reward', (tester) async {
      final sdk = FakeAdsSdk()..rewardedLoads = false;
      final ads = serviceFor(sdk);
      final context = await pumpHost(tester);
      await ads.ready;
      await tester.pump();

      final future = ads.showRewarded(context, placement: 'extra_life');
      await tester.pumpAndSettle();
      expect(await future, RewardedAdResult.unavailable);
      expect(find.text('Loading video…'), findsNothing);
      expect(sdk.count('show rewarded'), 0);
    });

    testWidgets('loading takes too long: gives up after ten seconds', (
      tester,
    ) async {
      final sdk = FakeAdsSdk()..rewardedLoadTime = const Duration(minutes: 5);
      final ads = serviceFor(sdk);
      final context = await pumpHost(tester);
      await ads.ready;

      RewardedAdResult? result;
      unawaited(
        ads.showRewarded(context, placement: 'extra_life').then((r) {
          result = r;
        }),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 9));
      expect(find.text('Loading video…'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(result, RewardedAdResult.unavailable);
      expect(find.text('Loading video…'), findsNothing);

      // The video that finally arrives is thrown away, not leaked.
      await tester.pump(const Duration(minutes: 5));
      expect(sdk.rewardedAds.first.disposed, isTrue);
      expect(sdk.rewardedAds.first.shown, 0);
      // (Let the fetch for next time finish too.)
      await tester.pump(const Duration(minutes: 5));
    });

    testWidgets('ads not allowed: unavailable straight away', (tester) async {
      final sdk = FakeAdsSdk()
        ..consent = const ConsentOutcome(canRequestAds: false);
      final ads = serviceFor(sdk);
      final context = await pumpHost(tester);
      await ads.ready;
      expect(
        await ads.showRewarded(context, placement: 'extra_life'),
        RewardedAdResult.unavailable,
      );
      expect(sdk.count('load rewarded ${units.rewarded}'), 0);
    });

    testWidgets('a second request while one is open is refused', (
      tester,
    ) async {
      final sdk = FakeAdsSdk()..rewardedOpen = Completer<void>();
      final ads = serviceFor(sdk);
      final context = await pumpHost(tester);
      await ads.ready;
      await tester.pump();

      final first = ads.showRewarded(context, placement: 'extra_life');
      await tester.pump();
      expect(
        await ads.showRewarded(context, placement: 'extra_life'),
        RewardedAdResult.unavailable,
      );
      sdk.rewardedOpen!.complete();
      expect(await first, RewardedAdResult.rewarded);
      expect(sdk.count('show rewarded'), 1);
    });

    testWidgets('a video fetched over 50 minutes ago is replaced first', (
      tester,
    ) async {
      var now = DateTime(2026, 12, 2, 9);
      final sdk = FakeAdsSdk();
      final ads = serviceFor(sdk, clock: () => now);
      final context = await pumpHost(tester);
      await ads.ready;
      await tester.pump();
      expect(sdk.rewardedAds, hasLength(1));

      now = now.add(const Duration(minutes: 51));
      final future = ads.showRewarded(context, placement: 'extra_life');
      await tester.pumpAndSettle();
      expect(await future, RewardedAdResult.rewarded);
      expect(sdk.rewardedAds.first.shown, 0, reason: 'the stale one');
      expect(sdk.rewardedAds.first.disposed, isTrue);
      expect(sdk.rewardedAds[1].shown, 1);
    });
  });

  group('full-screen ad between games', () {
    testWidgets('shows when one is ready, then fetches the next', (
      tester,
    ) async {
      final sdk = FakeAdsSdk();
      final ads = serviceFor(sdk);
      final context = await pumpHost(tester);
      await ads.ready;
      await tester.pump();

      await ads.showInterstitial(context, placement: 'game_end');
      expect(sdk.interstitials.first.shown, 1);
      expect(sdk.interstitials.first.disposed, isTrue);
      await tester.pump();
      expect(sdk.interstitials, hasLength(2));
    });

    testWidgets('is skipped, never waited for, when none is ready', (
      tester,
    ) async {
      final sdk = FakeAdsSdk()..interstitialLoads = false;
      final ads = serviceFor(sdk);
      final context = await pumpHost(tester);
      await ads.ready;
      await tester.pump();
      await ads.showInterstitial(context, placement: 'game_end');
      expect(sdk.count('show interstitial'), 0);
      expect(find.byType(Dialog), findsNothing);
      await tester.pump(const Duration(minutes: 5));
    });

    testWidgets('is never shown when ads are not allowed', (tester) async {
      final sdk = FakeAdsSdk()
        ..consent = const ConsentOutcome(canRequestAds: false);
      final ads = serviceFor(sdk);
      final context = await pumpHost(tester);
      await ads.ready;
      await ads.showInterstitial(context, placement: 'game_end');
      expect(sdk.log, ['consent']);
    });
  });

  group('banner', () {
    Finder strip() => find.byKey(const ValueKey('banner-strip'));

    Future<AdMobAdService> pumpBanner(
      WidgetTester tester,
      FakeAdsSdk sdk,
    ) async {
      final ads = serviceFor(sdk);
      await pumpHost(
        tester,
        body: Builder(
          builder: (context) => Column(
            children: [
              ads.buildBanner(context, placement: 'game_top'),
              const Expanded(child: Placeholder(key: ValueKey('game'))),
            ],
          ),
        ),
      );
      return ads;
    }

    testWidgets('keeps its place while loading, so nothing moves', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final sdk = FakeAdsSdk()
        ..bannerSize = const SdkBannerSize(390, 60)
        ..bannerLoadTime = const Duration(seconds: 2);
      await pumpBanner(tester, sdk);
      await tester.pump();

      // Reserved from the very first frames, before any ad exists.
      expect(tester.getSize(strip()).height, 60);
      expect(find.byKey(const ValueKey('real-banner')), findsNothing);
      final gameBefore = tester.getRect(find.byKey(const ValueKey('game')));
      expect(sdk.log, contains('banner size for 390'));

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('real-banner')), findsOneWidget);
      expect(tester.getSize(strip()).height, 60);
      expect(
        tester.getRect(find.byKey(const ValueKey('game'))),
        gameBefore,
        reason: 'the game did not move when the ad appeared',
      );
      expect(sdk.log, contains('load banner ${units.banner}'));
    });

    testWidgets('uses the height the ad network asks for', (tester) async {
      final sdk = FakeAdsSdk()..bannerSize = const SdkBannerSize(800, 90);
      await pumpBanner(tester, sdk);
      await tester.pumpAndSettle();
      expect(tester.getSize(strip()).height, 90);
      expect(
        tester.getSize(find.byKey(const ValueKey('real-banner'))).height,
        90,
      );
    });

    testWidgets('folds away when no ad can be loaded', (tester) async {
      final sdk = FakeAdsSdk()
        ..bannerLoads = false
        ..bannerLoadTime = const Duration(seconds: 1);
      await pumpBanner(tester, sdk);
      await tester.pump();
      final game = find.byKey(const ValueKey('game'));
      expect(tester.getRect(game).top, greaterThan(50));

      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(strip(), findsNothing);
      expect(tester.getRect(game).top, 0, reason: 'no blank gap is left');
    });

    testWidgets('folds away when loading takes too long', (tester) async {
      final sdk = FakeAdsSdk()..bannerLoadTime = const Duration(minutes: 3);
      await pumpBanner(tester, sdk);
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(strip(), findsNothing);
      await tester.pump(const Duration(minutes: 3));
      expect(sdk.banners.single.disposed, isTrue, reason: 'late ad not leaked');
    });

    testWidgets('takes no space when ads are not allowed', (tester) async {
      final sdk = FakeAdsSdk()
        ..consent = const ConsentOutcome(canRequestAds: false);
      await pumpBanner(tester, sdk);
      await tester.pumpAndSettle();
      expect(strip(), findsNothing);
      expect(sdk.log, ['consent']);
    });

    testWidgets('lets go of the ad when it leaves the screen', (tester) async {
      final sdk = FakeAdsSdk();
      await pumpBanner(tester, sdk);
      await tester.pumpAndSettle();
      expect(sdk.banners.single.disposed, isFalse);
      await tester.pumpWidget(const SizedBox());
      expect(sdk.banners.single.disposed, isTrue);
    });
  });

  group('privacy choices', () {
    test('the entry is only needed where the law asks for it', () async {
      final plain = serviceFor(FakeAdsSdk());
      await plain.ready;
      expect(plain.privacyOptionsRequired.value, isFalse);

      final eu = serviceFor(
        FakeAdsSdk()
          ..consent = const ConsentOutcome(
            canRequestAds: true,
            privacyOptionsRequired: true,
          ),
      );
      await eu.ready;
      expect(eu.privacyOptionsRequired.value, isTrue);
    });

    test('changing your mind later starts or stops ads', () async {
      final sdk = FakeAdsSdk()
        ..consent = const ConsentOutcome(
          canRequestAds: false,
          privacyOptionsRequired: true,
        )
        ..consentAfterPrivacyOptions = const ConsentOutcome(
          canRequestAds: true,
          privacyOptionsRequired: true,
        );
      final ads = serviceFor(sdk);
      await ads.ready;
      expect(ads.canLoadAds, isFalse);

      await ads.showPrivacyOptions();
      await Future<void>.delayed(Duration.zero);
      expect(
        sdk.log,
        containsAllInOrder(['privacy options', 'tracking prompt']),
      );
      expect(ads.canLoadAds, isTrue);
      expect(sdk.rewardedAds, hasLength(1));

      // And withdrawing it again throws away what was fetched.
      sdk.consentAfterPrivacyOptions = const ConsentOutcome(
        canRequestAds: false,
        privacyOptionsRequired: true,
      );
      await ads.showPrivacyOptions();
      expect(ads.canLoadAds, isFalse);
      expect(sdk.rewardedAds.single.disposed, isTrue);
      expect(sdk.interstitials.single.disposed, isTrue);
    });
  });

  group('AdConfig', () {
    test("Google's test ids are the ones Google publishes", () {
      // https://developers.google.com/admob/android/test-ads and .../ios/
      expect(
        AdUnitIds.googleTestAndroid.appId,
        'ca-app-pub-3940256099942544~3347511713',
      );
      expect(
        AdUnitIds.googleTestAndroid.banner,
        'ca-app-pub-3940256099942544/9214589741',
      );
      expect(
        AdUnitIds.googleTestAndroid.interstitial,
        'ca-app-pub-3940256099942544/1033173712',
      );
      expect(
        AdUnitIds.googleTestAndroid.rewarded,
        'ca-app-pub-3940256099942544/5224354917',
      );
      expect(
        AdUnitIds.googleTestIos.appId,
        'ca-app-pub-3940256099942544~1458002511',
      );
      expect(
        AdUnitIds.googleTestIos.banner,
        'ca-app-pub-3940256099942544/2435281174',
      );
      expect(
        AdUnitIds.googleTestIos.interstitial,
        'ca-app-pub-3940256099942544/4411468910',
      );
      expect(
        AdUnitIds.googleTestIos.rewarded,
        'ca-app-pub-3940256099942544/1712485313',
      );
      expect(AdConfig.googleTest.usesOnlyTestIds, isTrue);
    });

    test('picks the ids for the platform', () {
      const config = AdConfig.googleTest;
      expect(config.unitsFor(TargetPlatform.android), config.android);
      expect(config.unitsFor(TargetPlatform.iOS), config.ios);
    });

    test('debug builds get test ad units even with real ids filled in', () {
      const real = AdUnitIds(
        appId: 'ca-app-pub-1111111111111111~2222222222',
        banner: 'ca-app-pub-1111111111111111/3333333333',
        interstitial: 'ca-app-pub-1111111111111111/4444444444',
        rewarded: 'ca-app-pub-1111111111111111/5555555555',
      );
      const config = AdConfig(android: real, ios: real);
      expect(real.isGoogleTestIds, isFalse);
      expect(config.usesOnlyTestIds, isFalse);

      final release = config.unitsFor(TargetPlatform.android);
      expect(release.banner, real.banner);
      expect(release.rewarded, real.rewarded);

      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        final debug = config.unitsFor(platform, forceTestUnits: true);
        final test = platform == TargetPlatform.iOS
            ? AdUnitIds.googleTestIos
            : AdUnitIds.googleTestAndroid;
        expect(debug.appId, real.appId, reason: 'the app itself is the same');
        expect(debug.banner, test.banner);
        expect(debug.interstitial, test.interstitial);
        expect(debug.rewarded, test.rewarded);
      }
    });
  });

  group('players who removed ads', () {
    Future<(FakeAdsSdk, GameServices)> start({required bool removed}) async {
      final sdk = FakeAdsSdk();
      final ads = AdMobAdService(
        sdk: sdk,
        units: AdUnitIds.googleTestIos,
        retryDelay: const Duration(seconds: 30),
      );
      addTearDown(ads.dispose);
      final store = MemoryStore();
      final purchases = FakePurchaseService(store);
      if (removed) await purchases.buyRemoveAds();
      final services = GameServices(
        gameId: 'g',
        store: store,
        ads: ads,
        purchases: purchases,
        haptics: RecordingHaptics(),
      );
      await services.initialize();
      // Whatever start-up does on its own has happened by now.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return (sdk, services);
    }

    test('get no ad software at all: no consent form, no tracking question, '
        'nothing loaded', () async {
      final (sdk, _) = await start(removed: true);
      expect(sdk.log, isEmpty);
      final (fresh, _) = await start(removed: false);
      expect(fresh.log, containsAllInOrder(['consent', 'tracking prompt']));
      expect(fresh.log.where((e) => e.startsWith('initialize')), hasLength(1));
    });
  });

  group('choosing the ad service for a device', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('phones with a config get AdMob', () {
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        debugDefaultTargetPlatformOverride = platform;
        final ads = createAdService(AdConfig.googleTest);
        expect(ads, isA<AdMobAdService>(), reason: '$platform');
        final units = (ads as AdMobAdService).units;
        expect(units.isGoogleTestIds, isTrue);
        expect(
          units.appId,
          platform == TargetPlatform.iOS
              ? AdUnitIds.googleTestIos.appId
              : AdUnitIds.googleTestAndroid.appId,
        );
      }
    });

    test('desktops, and games without a config, get placeholders', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(createAdService(AdConfig.googleTest), isA<FakeAdService>());
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(createAdService(null), isA<FakeAdService>());
    });
  });
}
