import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

const productId = 'com.example.game.removeads';
const storageKey = 'purchases.removeAds.store';

/// A store that does what the test tells it to.
class FakeStore implements StoreApi {
  final _events = StreamController<List<StoreEvent>>.broadcast();

  bool available = true;

  /// The product as the store knows it (null: not set up there yet).
  StoreProduct? known = const StoreProduct(id: productId, price: r'$2.99');

  /// Makes the next call of that name throw, as a phone with no
  /// connection does.
  bool isAvailableThrows = false;
  bool productThrows = false;
  bool buyThrows = false;
  bool restoreThrows = false;

  /// Never answers a product lookup (a connection that hangs).
  bool productHangs = false;

  /// What [buy] returns.
  bool buyAccepted = true;

  /// What a purchase turns into the moment it is asked for (null: the
  /// store's sheet stays open until the test sends an event).
  StoreEventKind? buyOutcome = StoreEventKind.purchased;

  /// What "Restore purchases" finds.
  bool ownedByAccount = false;

  /// How long after `restore()` returns its findings arrive.
  Duration restoreDelay = Duration.zero;

  int lookups = 0;
  int buys = 0;
  int restores = 0;
  final List<StoreEvent> finished = [];

  void send(StoreEventKind kind, {String id = productId}) =>
      _events.add([StoreEvent(productId: id, kind: kind, handle: kind)]);

  @override
  Stream<List<StoreEvent>> get events => _events.stream;

  @override
  Future<bool> isAvailable() async {
    if (isAvailableThrows) throw StateError('no store');
    return available;
  }

  @override
  Future<StoreProduct?> product(String id) async {
    lookups++;
    if (productThrows) throw StateError('offline');
    if (productHangs) return Completer<StoreProduct?>().future;
    return known?.id == id ? known : null;
  }

  @override
  Future<bool> buy(StoreProduct product) async {
    buys++;
    if (buyThrows) throw StateError('store fell over');
    final outcome = buyOutcome;
    if (buyAccepted && outcome != null) send(outcome);
    return buyAccepted;
  }

  @override
  Future<void> restore() async {
    restores++;
    if (restoreThrows) throw StateError('offline');
    if (ownedByAccount) {
      Timer(restoreDelay, () => send(StoreEventKind.restored));
    }
  }

  @override
  Future<void> finish(StoreEvent event) async => finished.add(event);
}

StorePurchaseService serviceFor(FakeStore store, KeyValueStore storage) =>
    StorePurchaseService(
      store: store,
      storage: storage,
      productId: productId,
      storageKey: storageKey,
      lookupTimeout: const Duration(seconds: 2),
      restoreTimeout: const Duration(seconds: 2),
      restoreSettle: const Duration(milliseconds: 200),
      purchaseTimeout: const Duration(seconds: 5),
    );

/// Lets everything that is already due run.
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  group('StorePurchaseService', () {
    late FakeStore store;
    late MemoryStore storage;
    late StorePurchaseService service;

    setUp(() async {
      store = FakeStore();
      storage = MemoryStore();
      service = serviceFor(store, storage);
    });

    test('starts without ads removed, and learns the price in the '
        'background', () async {
      var changes = 0;
      service.addListener(() => changes++);
      await service.initialize();
      expect(service.adsRemoved, isFalse);
      expect(service.isPretend, isFalse);
      expect(service.removeAdsPrice, isNull, reason: 'not waited for');
      await settle();
      expect(service.removeAdsPrice, r'$2.99');
      expect(changes, 1);
    });

    test('buying removes ads, remembers it on the phone, and tells the '
        'store it is dealt with', () async {
      await service.initialize();
      var changes = 0;
      service.addListener(() => changes++);
      expect(await service.buyRemoveAds(), PurchaseResult.purchased);
      expect(service.adsRemoved, isTrue);
      expect(storage.getString(storageKey), 'true');
      expect(changes, greaterThanOrEqualTo(1));
      expect(store.finished.single.kind, StoreEventKind.purchased);

      // The next launch needs no store at all.
      final offline = FakeStore()
        ..available = false
        ..productThrows = true;
      final again = serviceFor(offline, storage);
      await again.initialize();
      expect(again.adsRemoved, isTrue);
      await settle();
      expect(offline.lookups, 0, reason: 'nothing left to sell');
      expect(await again.buyRemoveAds(), PurchaseResult.purchased);
      expect(offline.buys, 0);
    });

    test('a product the store does not know yet is "unavailable", not a '
        'crash, and ads stay', () async {
      store.known = null;
      await service.initialize();
      await settle();
      expect(service.removeAdsPrice, isNull);
      expect(await service.buyRemoveAds(), PurchaseResult.unavailable);
      expect(service.adsRemoved, isFalse);
      expect(store.buys, 0);
      expect(storage.getString(storageKey), isNull);

      // Once it is set up (or approved), the same button works.
      store.known = const StoreProduct(id: productId, price: '2,99 €');
      expect(await service.buyRemoveAds(), PurchaseResult.purchased);
      expect(service.removeAdsPrice, '2,99 €');
    });

    test('no connection, purchases switched off, or a store that throws: '
        'all "unavailable"', () async {
      for (final breakIt in <void Function(FakeStore)>[
        (s) => s.available = false,
        (s) => s.isAvailableThrows = true,
        (s) => s.productThrows = true,
        (s) => s.productHangs = true,
      ]) {
        final broken = FakeStore();
        breakIt(broken);
        final s = serviceFor(broken, MemoryStore());
        await s.initialize();
        expect(await s.buyRemoveAds(), PurchaseResult.unavailable);
        expect(s.adsRemoved, isFalse);
        expect(await s.restorePurchases(), isNot(RestoreResult.restored));
      }
    });

    test('closing the sheet is "cancelled"; a refusal is "failed"; neither '
        'removes ads', () async {
      await service.initialize();
      store.buyOutcome = StoreEventKind.cancelled;
      expect(await service.buyRemoveAds(), PurchaseResult.cancelled);
      store.buyOutcome = StoreEventKind.failed;
      expect(await service.buyRemoveAds(), PurchaseResult.failed);
      store.buyAccepted = false;
      expect(await service.buyRemoveAds(), PurchaseResult.failed);
      store
        ..buyAccepted = true
        ..buyThrows = true;
      expect(await service.buyRemoveAds(), PurchaseResult.failed);
      expect(service.adsRemoved, isFalse);
      expect(storage.getString(storageKey), isNull);
      // And it can still be bought afterwards.
      store
        ..buyThrows = false
        ..buyOutcome = StoreEventKind.purchased;
      expect(await service.buyRemoveAds(), PurchaseResult.purchased);
    });

    test('"Ask to Buy" is pending, and counts when it is approved later, '
        'even in another session', () async {
      await service.initialize();
      store.buyOutcome = StoreEventKind.pending;
      expect(await service.buyRemoveAds(), PurchaseResult.pending);
      expect(service.adsRemoved, isFalse);
      expect(store.finished, isEmpty, reason: 'not dealt with yet');

      // Days later, with the app open again: the store reports it.
      final later = serviceFor(store, storage);
      await later.initialize();
      store.send(StoreEventKind.purchased);
      await settle();
      expect(later.adsRemoved, isTrue);
      expect(storage.getString(storageKey), 'true');
    });

    test('a second tap while the sheet is open does not open a second '
        'one', () async {
      await service.initialize();
      store.buyOutcome = null;
      final first = service.buyRemoveAds();
      final second = service.buyRemoveAds();
      await settle();
      expect(store.buys, 1);
      store.send(StoreEventKind.purchased);
      expect(await first, PurchaseResult.purchased);
      expect(await second, PurchaseResult.purchased);
    });

    test('a sheet that never answers is given up as failed, and a late '
        'purchase still counts', () async {
      await service.initialize();
      store.buyOutcome = null;
      expect(await service.buyRemoveAds(), PurchaseResult.failed);
      expect(service.adsRemoved, isFalse);
      store.send(StoreEventKind.purchased);
      await settle();
      expect(service.adsRemoved, isTrue);
    }, timeout: const Timeout(Duration(seconds: 20)));

    test('restore brings an earlier purchase back', () async {
      await service.initialize();
      store.ownedByAccount = true;
      expect(await service.restorePurchases(), RestoreResult.restored);
      expect(service.adsRemoved, isTrue);
      expect(storage.getString(storageKey), 'true');
      expect(store.finished.single.kind, StoreEventKind.restored);
      // Asking again changes nothing.
      expect(await service.restorePurchases(), RestoreResult.restored);
    });

    test('restore waits a moment for findings that arrive after the store '
        'says it is done', () async {
      await service.initialize();
      store
        ..ownedByAccount = true
        ..restoreDelay = const Duration(milliseconds: 100);
      expect(await service.restorePurchases(), RestoreResult.restored);
    });

    test('restore with nothing bought says so; with no connection it says '
        'that instead', () async {
      await service.initialize();
      expect(await service.restorePurchases(), RestoreResult.nothingToRestore);
      store.restoreThrows = true;
      expect(await service.restorePurchases(), RestoreResult.failed);
      store
        ..restoreThrows = false
        ..available = false;
      expect(await service.restorePurchases(), RestoreResult.failed);
      expect(service.adsRemoved, isFalse);
    });

    test('news about some other product is ignored (but dealt with)', () async {
      await service.initialize();
      store.send(StoreEventKind.purchased, id: 'com.example.other');
      await settle();
      expect(service.adsRemoved, isFalse);
      expect(store.finished.single.productId, 'com.example.other');
    });

    test('a pretend purchase from a test build does not count as a real '
        'one', () async {
      final fake = FakePurchaseService(storage);
      await fake.buyRemoveAds();
      expect(
        StorePurchaseService.storageKeyFor(
          FakePurchaseService.sharedStorageKey,
        ),
        isNot(FakePurchaseService.sharedStorageKey),
      );
      final real = StorePurchaseService(
        store: store,
        storage: storage,
        productId: productId,
        storageKey: StorePurchaseService.storageKeyFor(
          FakePurchaseService.sharedStorageKey,
        ),
      );
      await real.initialize();
      expect(real.adsRemoved, isFalse);
    });

    test('a store that fails the moment it is listened to does not stop the '
        'game starting', () async {
      final s = StorePurchaseService(
        store: _NoStore(),
        storage: storage,
        productId: productId,
        storageKey: storageKey,
      );
      await s.initialize();
      expect(s.adsRemoved, isFalse);
      expect(await s.buyRemoveAds(), PurchaseResult.unavailable);
      expect(await s.restorePurchases(), RestoreResult.failed);
    });
  });

  group('the settings screen with the real store', () {
    Future<(FakeStore, GameServices)> open(
      WidgetTester tester, {
      void Function(FakeStore store)? arrange,
      GameAbout? about,
    }) async {
      tester.view.physicalSize = const Size(390, 844) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final store = FakeStore();
      arrange?.call(store);
      final storage = MemoryStore();
      final services = GameServices(
        gameId: 'g',
        store: storage,
        ads: FakeAdService(rewardedDuration: Duration.zero),
        purchases: serviceFor(store, storage),
        haptics: RecordingHaptics(),
        links: RecordingLinkOpener(),
      );
      await services.initialize();
      await tester.pumpWidget(
        GameServicesScope(
          services: services,
          child: MaterialApp(
            theme: CalmTheme.build(),
            home: GameSettingsScreen(
              onHowToPlay: (_) {},
              howToPlaySubtitle: 'A quick tour',
              adsRemovedMessage: 'Thanks! No ads.',
              about: about,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Restore purchases'), 200);
      await tester.pumpAndSettle();
      return (store, services);
    }

    testWidgets('shows the store\'s price and nothing about tests', (
      tester,
    ) async {
      await open(tester);
      expect(find.text(r'$2.99 · Pay once, keep it for good'), findsOneWidget);
      expect(find.textContaining('Test purchase'), findsNothing);
      expect(find.textContaining('testing'), findsNothing);
      expect(find.textContaining('Free (test)'), findsNothing);
    });

    testWidgets('buying says thank you on the tile', (tester) async {
      final (store, services) = await open(tester);
      await tester.tap(find.text('Remove ads'));
      await tester.pumpAndSettle();
      expect(store.buys, 1);
      expect(services.purchases.adsRemoved, isTrue);
      expect(find.text('Thanks! No ads.'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      // Nothing more to buy, and no way to "bring ads back".
      await tester.tap(find.text('Remove ads'));
      await tester.pumpAndSettle();
      expect(store.buys, 1);
      expect(find.textContaining('Bring ads back'), findsNothing);
    });

    testWidgets('a product that is not set up yet: no price, a kind '
        'message, no crash', (tester) async {
      final (store, services) = await open(
        tester,
        arrange: (s) => s.known = null,
      );
      expect(find.text('Pay once, keep it for good'), findsOneWidget);
      await tester.tap(find.text('Remove ads'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining("This purchase isn't available right now"),
        findsOneWidget,
      );
      expect(services.purchases.adsRemoved, isFalse);
      expect(store.buys, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('closing the sheet says nothing; a refusal says nothing was '
        'charged; "Ask to Buy" says it is waiting', (tester) async {
      final (store, _) = await open(tester);
      store.buyOutcome = StoreEventKind.cancelled;
      await tester.tap(find.text('Remove ads'));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      store.buyOutcome = StoreEventKind.failed;
      await tester.tap(find.text('Remove ads'));
      await tester.pumpAndSettle();
      expect(find.textContaining('you have not been charged'), findsOneWidget);

      store.buyOutcome = StoreEventKind.pending;
      await tester.tap(find.text('Remove ads'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Waiting for approval'), findsOneWidget);
    });

    testWidgets('while the sheet is open the tile is busy and takes no '
        'second tap', (tester) async {
      final (store, services) = await open(tester);
      store.buyOutcome = null;
      await tester.tap(find.text('Remove ads'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Remove ads'));
      await tester.tap(find.text('Restore purchases'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(store.buys, 1);
      expect(store.restores, 0);
      store.send(StoreEventKind.purchased);
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(services.purchases.adsRemoved, isTrue);
    });

    testWidgets('Restore purchases says what it found', (tester) async {
      final (store, services) = await open(tester);
      await tester.tap(find.text('Restore purchases'));
      await tester.pumpAndSettle();
      expect(
        find.text('No earlier purchase was found for this account.'),
        findsOneWidget,
      );

      store.restoreThrows = true;
      await tester.tap(find.text('Restore purchases'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining("The store couldn't be reached"),
        findsOneWidget,
      );

      store
        ..restoreThrows = false
        ..ownedByAccount = true;
      await tester.tap(find.text('Restore purchases'));
      await tester.pumpAndSettle();
      expect(find.text('Purchases restored. Ads are removed.'), findsOneWidget);
      expect(services.purchases.adsRemoved, isTrue);
      expect(find.text('Thanks! No ads.'), findsOneWidget);
    });

    testWidgets('links to the privacy policy and support open in the '
        'browser; if that fails the address is shown', (tester) async {
      final policy = Uri.parse('https://example.com/privacy/');
      final support = Uri.parse('https://example.com/support/');
      final (_, services) = await open(
        tester,
        about: GameAbout(
          links: [
            AboutLink(
              title: 'Privacy policy',
              subtitle: 'What the game and its ads collect',
              url: policy,
            ),
            AboutLink(
              title: 'Support',
              subtitle: 'Questions and problems',
              url: support,
            ),
          ],
          credit: 'Made by Example Studio',
        ),
      );
      final links = services.links as RecordingLinkOpener;
      await tester.scrollUntilVisible(find.text('Support'), 200);
      await tester.tap(find.text('Privacy policy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Support'));
      await tester.pumpAndSettle();
      expect(links.opened, [policy, support]);
      expect(find.byType(SnackBar), findsNothing);

      links.succeeds = false;
      await tester.tap(find.text('Privacy policy'));
      await tester.pumpAndSettle();
      expect(find.textContaining('https://example.com/privacy/'), findsOne);
      await tester.scrollUntilVisible(find.text('Made by Example Studio'), 200);
      expect(find.text('Made by Example Studio'), findsOneWidget);
    });

    testWidgets('without an "about" there is no About section', (tester) async {
      await open(tester);
      expect(find.text('ABOUT'), findsNothing);
      expect(find.text('Privacy policy'), findsNothing);
    });
  });

  group('the pretend store (web playtest)', () {
    test('says it is pretend, and restore reports what it has', () async {
      final storage = MemoryStore();
      final fake = FakePurchaseService(storage);
      await fake.initialize();
      expect(fake.isPretend, isTrue);
      expect(await fake.restorePurchases(), RestoreResult.nothingToRestore);
      await fake.buyRemoveAds();
      expect(await fake.restorePurchases(), RestoreResult.restored);
    });

    test('is what every device but an iPhone gets, and what a game without '
        'a product gets', () {
      final storage = MemoryStore();
      // (Tests run as Android unless told otherwise.)
      expect(
        createPurchaseService(
          storage,
          fakeStorageKey: 'k',
          removeAdsProductId: productId,
        ),
        isA<FakePurchaseService>(),
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      expect(
        createPurchaseService(storage, fakeStorageKey: 'k'),
        isA<FakePurchaseService>(),
      );
      final real = createPurchaseService(
        storage,
        fakeStorageKey: 'k',
        removeAdsProductId: productId,
      );
      expect(real, isA<StorePurchaseService>());
      expect((real as StorePurchaseService).productId, productId);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}

/// A store whose every call throws.
class _NoStore implements StoreApi {
  @override
  Stream<List<StoreEvent>> get events => throw StateError('no plugin');

  @override
  Future<bool> isAvailable() => throw StateError('no plugin');

  @override
  Future<StoreProduct?> product(String id) => throw StateError('no plugin');

  @override
  Future<bool> buy(StoreProduct product) => throw StateError('no plugin');

  @override
  Future<void> restore() => throw StateError('no plugin');

  @override
  Future<void> finish(StoreEvent event) => throw StateError('no plugin');
}
