import '../storage/key_value_store.dart';
import 'purchase_service.dart';
// The store plugin only exists on phones. On the web this picks a file
// that never mentions it, so the web build does not have to compile it.
import 'platform_purchases_stub.dart'
    if (dart.library.io) 'platform_purchases_io.dart'
    as platform;

/// The purchase service for the device the app is running on:
///
/// * An iPhone, for a game that has a [removeAdsProductId]: the real App
///   Store ([StorePurchaseService]).
/// * Everything else (the web playtest, a game without a product yet):
///   the pretend store ([FakePurchaseService]).
///
/// [fakeStorageKey] is where the pretend store remembers its purchase;
/// the real one keeps its own note next to it (see
/// `StorePurchaseService.storageKeyFor`).
PurchaseService createPurchaseService(
  KeyValueStore storage, {
  required String fakeStorageKey,
  String? removeAdsProductId,
}) => platform.createPurchaseService(
  storage,
  fakeStorageKey: fakeStorageKey,
  removeAdsProductId: removeAdsProductId,
);
