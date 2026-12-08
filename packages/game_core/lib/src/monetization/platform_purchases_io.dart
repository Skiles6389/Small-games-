import 'package:flutter/foundation.dart';

import '../storage/key_value_store.dart';
import 'purchase_service.dart';
import 'store/in_app_purchase_store.dart';
import 'store/store_purchase_service.dart';

/// iPhones get the real App Store for a game that has a product there.
/// (Android stays on the pretend store until the game is set up in Google
/// Play; the same service will do there.)
PurchaseService createPurchaseService(
  KeyValueStore storage, {
  required String fakeStorageKey,
  String? removeAdsProductId,
}) {
  if (removeAdsProductId == null ||
      defaultTargetPlatform != TargetPlatform.iOS) {
    return FakePurchaseService(storage, storageKey: fakeStorageKey);
  }
  return StorePurchaseService(
    store: InAppPurchaseStore(),
    storage: storage,
    productId: removeAdsProductId,
    storageKey: StorePurchaseService.storageKeyFor(fakeStorageKey),
  );
}
