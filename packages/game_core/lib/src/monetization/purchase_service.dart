import 'package:flutter/foundation.dart';

import '../storage/key_value_store.dart';

/// How an attempt to buy "Remove Ads" ended.
enum PurchaseResult {
  /// Bought (or already owned). Ads are gone.
  purchased,

  /// The player closed the store's sheet. Nothing to say about it.
  cancelled,

  /// The store said no, or something went wrong. Nothing was charged.
  failed,

  /// The store is waiting for someone else's approval (Apple's "Ask to
  /// Buy"). Ads go away by themselves when the approval comes.
  pending,

  /// The store can not be reached, or does not know the product (it has
  /// not been set up there yet).
  unavailable,
}

/// How "Restore purchases" ended.
enum RestoreResult {
  /// "Remove Ads" is owned (again). Ads are gone.
  restored,

  /// The store answered, and this account never bought it.
  nothingToRestore,

  /// The store could not be reached.
  failed,
}

/// In-app purchases. The only product is "Remove Ads", bought once and
/// kept for good.
///
/// Like `AdService`, the app only uses this interface. Phones talk to the
/// real store (`StorePurchaseService`); the web playtest and the tests
/// use [FakePurchaseService].
abstract class PurchaseService extends ChangeNotifier {
  Future<void> initialize();

  /// True once "Remove Ads" has been bought (or restored).
  bool get adsRemoved;

  /// The price as the store words it for this player ("\$2.99"), or null
  /// while the store has not said (offline, or the product is not set up
  /// yet).
  String? get removeAdsPrice;

  /// True for a pretend store, where nothing is ever charged. The
  /// settings screen says so, and offers to undo the purchase.
  bool get isPretend => false;

  Future<PurchaseResult> buyRemoveAds();

  /// Re-applies a purchase made earlier (after reinstalling, or on a new
  /// phone). Apple requires apps to offer this.
  Future<RestoreResult> restorePurchases();
}

/// Pretend store: buying always succeeds instantly and is remembered on the
/// device. Nothing is charged and no store account is involved.
class FakePurchaseService extends PurchaseService {
  /// [storageKey] is where the purchase is remembered. The default is the
  /// one name the first game used; see `GameServices.ownSettings`.
  FakePurchaseService(this._store, {String storageKey = sharedStorageKey})
    : _key = storageKey;

  static const sharedStorageKey = 'purchases.removeAds';

  final String _key;

  final KeyValueStore _store;
  bool _adsRemoved = false;

  @override
  Future<void> initialize() async {
    _adsRemoved = _store.getString(_key) == 'true';
  }

  @override
  bool get adsRemoved => _adsRemoved;

  @override
  String get removeAdsPrice => 'Free (test)';

  @override
  bool get isPretend => true;

  @override
  Future<PurchaseResult> buyRemoveAds() async {
    _adsRemoved = true;
    await _store.setString(_key, 'true');
    notifyListeners();
    return PurchaseResult.purchased;
  }

  @override
  Future<RestoreResult> restorePurchases() async {
    await initialize();
    notifyListeners();
    return _adsRemoved
        ? RestoreResult.restored
        : RestoreResult.nothingToRestore;
  }

  /// Development helper to bring ads back.
  Future<void> resetForTesting() async {
    _adsRemoved = false;
    await _store.remove(_key);
    notifyListeners();
  }
}
