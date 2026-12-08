import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../storage/key_value_store.dart';
import '../purchase_service.dart';
import 'store_api.dart';

/// "Remove Ads" bought through the phone's real store.
///
/// This class holds the decisions; the calls into the store are in a
/// [StoreApi] (`InAppPurchaseStore` on phones, a fake in tests).
///
/// * The purchase is remembered on the phone, so the game never has to
///   ask the store whether ads are removed. It works offline, and
///   starting the game never waits for the store.
/// * Nothing here ever throws or blocks. If the store can not be reached,
///   or does not know the product yet (it has not been set up in App
///   Store Connect, or is still waiting for Apple's review), buying says
///   so ([PurchaseResult.unavailable]) and the game carries on with ads.
/// * A purchase that is approved later ("Ask to Buy"), or was paid for
///   just as the app was closed, is picked up the next time the store
///   reports it, whenever that is.
class StorePurchaseService extends PurchaseService {
  StorePurchaseService({
    required this.store,
    required this.storage,
    required this.productId,
    required String storageKey,
    this.lookupTimeout = const Duration(seconds: 15),
    this.restoreTimeout = const Duration(seconds: 30),
    this.restoreSettle = const Duration(seconds: 2),
    this.purchaseTimeout = const Duration(minutes: 10),
  }) : _key = storageKey;

  /// Where a real purchase is remembered on the phone, given where the
  /// pretend store keeps its own. (Never the same place: a pretend
  /// purchase made in a test build must not count as a real one.)
  static String storageKeyFor(String fakeStorageKey) => '$fakeStorageKey.store';

  /// The phone's store.
  final StoreApi store;

  /// Where the purchase is remembered on the phone.
  final KeyValueStore storage;
  final String _key;

  /// The product's id in the store.
  final String productId;

  /// How long to wait for the store to describe the product.
  final Duration lookupTimeout;

  /// How long to wait for the store to answer "Restore purchases".
  final Duration restoreTimeout;

  /// The store first says the restore is done and then sends what it
  /// found. This is how long to wait for that before concluding there
  /// was nothing.
  final Duration restoreSettle;

  /// The store's purchase sheet can stay open for as long as the player
  /// likes. After this long without any news the attempt is given up as
  /// failed (if the purchase does go through later, it still counts).
  final Duration purchaseTimeout;

  bool _owned = false;
  StoreProduct? _product;
  Future<StoreProduct?>? _looking;
  Completer<PurchaseResult>? _buying;
  Completer<void>? _restoredOne;
  StreamSubscription<List<StoreEvent>>? _events;
  bool _disposed = false;

  @override
  bool get adsRemoved => _owned;

  @override
  String? get removeAdsPrice => _product?.price;

  @override
  Future<void> initialize() async {
    _owned = storage.getString(_key) == 'true';
    // Listen from the very start: the store may have news from before
    // the app was opened.
    try {
      _events ??= store.events.listen(
        _onEvents,
        onError: (Object error) =>
            debugPrint('[StorePurchaseService] store error: $error'),
      );
    } on Object catch (error) {
      debugPrint('[StorePurchaseService] no store: $error');
    }
    // Deliberately not awaited: the game must start whether or not the
    // store answers.
    if (!_owned) unawaited(_lookUp());
  }

  /// Asks the store for the product (once at a time). Null if it can not
  /// be had right now.
  Future<StoreProduct?> _lookUp() {
    if (_product != null) return Future.value(_product);
    return _looking ??= () async {
      try {
        if (!await store.isAvailable().timeout(lookupTimeout)) return null;
        final found = await store.product(productId).timeout(lookupTimeout);
        if (found != null && !_disposed) {
          _product = found;
          notifyListeners();
        }
        return found;
      } on Object catch (error) {
        debugPrint('[StorePurchaseService] product lookup failed: $error');
        return null;
      } finally {
        _looking = null;
      }
    }();
  }

  @override
  Future<PurchaseResult> buyRemoveAds() async {
    if (_owned) return PurchaseResult.purchased;
    // A second tap while the store's sheet is open joins the first.
    final already = _buying;
    if (already != null) return already.future;

    final attempt = _buying = Completer<PurchaseResult>();
    try {
      final product = await _lookUp();
      if (product == null) {
        _settle(PurchaseResult.unavailable);
      } else if (!await store.buy(product)) {
        _settle(PurchaseResult.failed);
      }
    } on Object catch (error) {
      debugPrint('[StorePurchaseService] purchase failed: $error');
      _settle(PurchaseResult.failed);
    }
    return attempt.future.timeout(
      purchaseTimeout,
      onTimeout: () {
        if (identical(_buying, attempt)) _buying = null;
        return PurchaseResult.failed;
      },
    );
  }

  void _settle(PurchaseResult result) {
    final attempt = _buying;
    _buying = null;
    if (attempt != null && !attempt.isCompleted) attempt.complete(result);
  }

  @override
  Future<RestoreResult> restorePurchases() async {
    final found = _restoredOne = Completer<void>();
    try {
      if (!await store.isAvailable().timeout(restoreTimeout)) {
        return RestoreResult.failed;
      }
      await store.restore().timeout(restoreTimeout);
      // What it found may arrive a moment after it says it is done.
      await found.future.timeout(restoreSettle, onTimeout: () {});
    } on Object catch (error) {
      debugPrint('[StorePurchaseService] restore failed: $error');
      // (Unless the purchase came through all the same.)
      return _owned ? RestoreResult.restored : RestoreResult.failed;
    } finally {
      if (identical(_restoredOne, found)) _restoredOne = null;
    }
    return _owned ? RestoreResult.restored : RestoreResult.nothingToRestore;
  }

  Future<void> _onEvents(List<StoreEvent> events) async {
    for (final event in events) {
      if (event.productId == productId) {
        switch (event.kind) {
          case StoreEventKind.purchased:
            await _grant();
            _settle(PurchaseResult.purchased);
          case StoreEventKind.restored:
            await _grant();
            _settle(PurchaseResult.purchased);
            final waiting = _restoredOne;
            if (waiting != null && !waiting.isCompleted) waiting.complete();
          case StoreEventKind.pending:
            _settle(PurchaseResult.pending);
          case StoreEventKind.cancelled:
            _settle(PurchaseResult.cancelled);
          case StoreEventKind.failed:
            _settle(PurchaseResult.failed);
        }
      }
      // Dealt with (or not ours): the store may stop sending it.
      if (event.kind != StoreEventKind.pending) {
        try {
          await store.finish(event);
        } on Object catch (error) {
          debugPrint('[StorePurchaseService] could not finish: $error');
        }
      }
    }
  }

  Future<void> _grant() async {
    if (_owned) return;
    _owned = true;
    await storage.setString(_key, 'true');
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_events?.cancel());
    super.dispose();
  }
}
