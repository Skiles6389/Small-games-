import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

Widget app(GameServices services, Widget home) => GameServicesScope(
  services: services,
  child: MaterialApp(theme: CalmTheme.build(), home: home),
);

/// Services whose placeholder ads really show their dialogs and banners.
GameServices servicesWith(FakeAdService ads) {
  final store = MemoryStore();
  return GameServices(
    gameId: 'g',
    store: store,
    ads: ads,
    purchases: FakePurchaseService(store),
    haptics: RecordingHaptics(),
  );
}

Finder strip() => find.byKey(const ValueKey('banner-strip'));

void main() {
  group('BannerStrip', () {
    Widget host(BannerState state, {double height = 60}) => MaterialApp(
      home: Column(
        children: [
          BannerStrip(
            height: height,
            state: state,
            child: const ColoredBox(
              key: ValueKey('ad'),
              color: Colors.white,
              child: SizedBox(width: 320, height: 50),
            ),
          ),
          const Expanded(child: Placeholder(key: ValueKey('game'))),
        ],
      ),
    );

    testWidgets('is full height while loading, with the ad hidden', (
      tester,
    ) async {
      await tester.pumpWidget(host(BannerState.loading));
      expect(tester.getSize(strip()).height, 60);
      // Its padding is reserved too.
      expect(tester.getRect(find.byKey(const ValueKey('game'))).top, 72);
      final opacity = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byKey(const ValueKey('ad')),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(opacity.opacity, 0);
    });

    testWidgets('does not move anything when the ad appears', (tester) async {
      await tester.pumpWidget(host(BannerState.loading));
      final before = tester.getRect(find.byKey(const ValueKey('game')));
      await tester.pumpWidget(host(BannerState.loaded));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(const ValueKey('game'))), before);
      expect(tester.getSize(strip()).height, 60);
    });

    testWidgets('folds away smoothly when the ad fails', (tester) async {
      await tester.pumpWidget(host(BannerState.loading));
      await tester.pumpWidget(host(BannerState.failed));
      final game = find.byKey(const ValueKey('game'));
      // Half way through the fold it is in between, not jumping.
      await tester.pump(const Duration(milliseconds: 125));
      expect(tester.getRect(game).top, inExclusiveRange(0, 72));
      await tester.pumpAndSettle();
      expect(tester.getRect(game).top, 0);
      expect(strip(), findsNothing);
    });

    test('guesses a sensible height for the screen width', () {
      expect(BannerStrip.typicalHeight(320), 50);
      expect(BannerStrip.typicalHeight(359), 50);
      expect(BannerStrip.typicalHeight(360), 60);
      expect(BannerStrip.typicalHeight(390), 60);
      expect(BannerStrip.typicalHeight(520), 60);
      expect(BannerStrip.typicalHeight(800), 90);
    });
  });

  group('AdBannerSlot', () {
    Widget screen() => const Scaffold(
      body: Column(
        children: [
          AdBannerSlot(placement: 'game_top'),
          Expanded(child: Placeholder(key: ValueKey('game'))),
        ],
      ),
    );

    testWidgets('shows a clearly labeled placeholder on the web and in tests', (
      tester,
    ) async {
      final services = GameServices.inMemory();
      await tester.pumpWidget(app(services, screen()));
      expect(find.text('Banner ad placeholder'), findsOneWidget);
      expect(find.text('Ad'), findsOneWidget);
      expect(strip(), findsOneWidget);
    });

    testWidgets('is gone, space and all, once Remove Ads is owned', (
      tester,
    ) async {
      final services = GameServices.inMemory();
      await tester.pumpWidget(app(services, screen()));
      final game = find.byKey(const ValueKey('game'));
      expect(tester.getRect(game).top, greaterThan(50));

      await services.purchases.buyRemoveAds();
      await tester.pumpAndSettle();
      expect(find.text('Banner ad placeholder'), findsNothing);
      expect(strip(), findsNothing);
      expect(tester.getRect(game).top, 0, reason: 'no empty strip left over');

      // And it comes back if the purchase is undone (a testing helper).
      await (services.purchases as FakePurchaseService).resetForTesting();
      await tester.pumpAndSettle();
      expect(find.text('Banner ad placeholder'), findsOneWidget);
    });

    testWidgets('is never built for a player who already removed ads', (
      tester,
    ) async {
      final services = GameServices.inMemory();
      await services.purchases.buyRemoveAds();
      await tester.pumpWidget(app(services, screen()));
      expect(strip(), findsNothing);
      expect(find.text('Banner ad placeholder'), findsNothing);
    });

    testWidgets('keeps its place while the placeholder "loads"', (
      tester,
    ) async {
      final services = servicesWith(
        FakeAdService(bannerLoadDelay: const Duration(seconds: 1)),
      );
      await tester.pumpWidget(app(services, screen()));
      final game = find.byKey(const ValueKey('game'));
      final before = tester.getRect(game);
      expect(before.top, greaterThan(50));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(tester.getRect(game), before);
      expect(find.text('Banner ad placeholder'), findsOneWidget);
    });

    testWidgets('folds away if the banner can not be loaded', (tester) async {
      final services = servicesWith(
        FakeAdService(
          bannerLoadDelay: const Duration(seconds: 1),
          bannerLoads: false,
        ),
      );
      await tester.pumpWidget(app(services, screen()));
      final game = find.byKey(const ValueKey('game'));
      expect(tester.getRect(game).top, greaterThan(50));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(tester.getRect(game).top, 0);
    });
  });

  group('placeholder video (web play-testing)', () {
    Future<(GameServices, BuildContext)> pump(WidgetTester tester) async {
      final services = servicesWith(
        FakeAdService(rewardedDuration: const Duration(seconds: 5)),
      );
      late BuildContext context;
      await tester.pumpWidget(
        app(
          services,
          Scaffold(
            body: Builder(
              builder: (c) {
                context = c;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      return (services, context);
    }

    testWidgets('counts down, then gives the reward', (tester) async {
      final (services, context) = await pump(tester);
      RewardedAdResult? result;
      unawaited(
        services
            .earnReward(context, placement: 'extra_life')
            .then((r) => result = r),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Video ad placeholder'), findsOneWidget);
      expect(find.text('Reward in 5'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Reward in 3'), findsOneWidget);
      expect(result, isNull, reason: 'not before the video ends');

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Video ad placeholder'), findsNothing);
      expect(result, RewardedAdResult.rewarded);
    });

    testWidgets('closing it early gives nothing', (tester) async {
      final (services, context) = await pump(tester);
      RewardedAdResult? result;
      unawaited(
        services
            .earnReward(context, placement: 'extra_life')
            .then((r) => result = r),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.text('Close early'));
      await tester.pumpAndSettle();
      expect(result, RewardedAdResult.dismissed);
      expect(result!.earned, isFalse);
    });

    testWidgets('can pretend that no video was available', (tester) async {
      final (services, context) = await pump(tester);
      RewardedAdResult? result;
      unawaited(
        services
            .earnReward(context, placement: 'extra_life')
            .then((r) => result = r),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Pretend no video loaded'));
      await tester.pumpAndSettle();
      expect(result, RewardedAdResult.unavailable);
    });

    testWidgets('is skipped for players who removed ads', (tester) async {
      final (services, context) = await pump(tester);
      await services.purchases.buyRemoveAds();
      final result = await services.earnReward(
        context,
        placement: 'extra_life',
      );
      expect(result, RewardedAdResult.rewarded);
      expect(find.text('Video ad placeholder'), findsNothing);
      expect((services.ads as FakeAdService).rewardedShown, isEmpty);
    });
  });

  group('full-screen ad between games', () {
    Future<BuildContext> pump(
      WidgetTester tester,
      GameServices services,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        app(
          services,
          Scaffold(
            body: Builder(
              builder: (c) {
                context = c;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      return context;
    }

    testWidgets('is due after every third finished game, shown once', (
      tester,
    ) async {
      final services = GameServices.inMemory();
      final ads = services.ads as FakeAdService;
      final context = await pump(tester, services);

      for (var game = 1; game <= 7; game++) {
        services.onGameFinished();
        // ignore: use_build_context_synchronously
        await services.showInterstitialIfDue(context);
        // Asking again (another button on the same screen) shows no more.
        // ignore: use_build_context_synchronously
        await services.showInterstitialIfDue(context);
        expect(
          ads.interstitialsShown.length,
          game ~/ 3,
          reason: 'after game $game',
        );
      }
      expect(ads.interstitialsShown, ['game_end', 'game_end']);
    });

    testWidgets('is never shown merely because a game ended', (tester) async {
      final services = GameServices.inMemory();
      for (var game = 0; game < 9; game++) {
        services.onGameFinished();
      }
      expect((services.ads as FakeAdService).interstitialsShown, isEmpty);
    });

    testWidgets('is skipped for players who removed ads', (tester) async {
      final services = GameServices.inMemory();
      final context = await pump(tester, services);
      await services.purchases.buyRemoveAds();
      for (var game = 0; game < 6; game++) {
        services.onGameFinished();
        // ignore: use_build_context_synchronously
        await services.showInterstitialIfDue(context);
      }
      expect((services.ads as FakeAdService).interstitialsShown, isEmpty);
    });

    testWidgets('the web placeholder can be closed', (tester) async {
      final services = servicesWith(FakeAdService());
      final context = await pump(tester, services);
      services
        ..onGameFinished()
        ..onGameFinished()
        ..onGameFinished();
      var closed = false;
      unawaited(
        services.showInterstitialIfDue(context).then((_) => closed = true),
      );
      await tester.pumpAndSettle();
      expect(find.text('Full-screen ad placeholder'), findsOneWidget);
      expect(closed, isFalse);
      await tester.tap(find.byTooltip('Close ad'));
      await tester.pumpAndSettle();
      expect(find.text('Full-screen ad placeholder'), findsNothing);
      expect(closed, isTrue);
    });
  });

  test('the placeholder needs no privacy choices unless told so', () async {
    final ads = FakeAdService();
    await ads.initialize();
    expect(ads.privacyOptionsRequired.value, isFalse);
    ads.privacyOptionsNeeded = true;
    expect(ads.privacyOptionsRequired.value, isTrue);
    await ads.showPrivacyOptions();
    expect(ads.privacyOptionsShown, 1);
  });

  test('a result only counts as earned when the video was watched', () {
    expect(RewardedAdResult.rewarded.earned, isTrue);
    expect(RewardedAdResult.dismissed.earned, isFalse);
    expect(RewardedAdResult.unavailable.earned, isFalse);
  });
}
