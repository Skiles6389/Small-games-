import '../storage/key_value_store.dart';
import 'purchase_service.dart';

/// The web has no store: a pretend one stands in so the flow can be tried.
PurchaseService createPurchaseService(
  KeyValueStore storage, {
  required String fakeStorageKey,
  String? removeAdsProductId,
}) => FakePurchaseService(storage, storageKey: fakeStorageKey);
