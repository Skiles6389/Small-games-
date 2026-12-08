import 'package:in_app_purchase/in_app_purchase.dart';

import 'store_api.dart';

/// The phone's real store, through the `in_app_purchase` plugin (Apple's
/// StoreKit on iPhones). This file holds no decisions: see
/// `StorePurchaseService` for those.
class InAppPurchaseStore implements StoreApi {
  InAppPurchaseStore([InAppPurchase? plugin])
    : _plugin = plugin ?? InAppPurchase.instance;

  final InAppPurchase _plugin;

  @override
  Stream<List<StoreEvent>> get events => _plugin.purchaseStream.map(
    (purchases) => [
      for (final purchase in purchases)
        StoreEvent(
          productId: purchase.productID,
          kind: switch (purchase.status) {
            PurchaseStatus.purchased => StoreEventKind.purchased,
            PurchaseStatus.restored => StoreEventKind.restored,
            PurchaseStatus.pending => StoreEventKind.pending,
            PurchaseStatus.canceled => StoreEventKind.cancelled,
            PurchaseStatus.error => StoreEventKind.failed,
          },
          handle: purchase,
        ),
    ],
  );

  @override
  Future<bool> isAvailable() => _plugin.isAvailable();

  @override
  Future<StoreProduct?> product(String id) async {
    final response = await _plugin.queryProductDetails({id});
    for (final details in response.productDetails) {
      if (details.id == id) {
        return StoreProduct(id: id, price: details.price, handle: details);
      }
    }
    return null;
  }

  @override
  Future<bool> buy(StoreProduct product) => _plugin.buyNonConsumable(
    purchaseParam: PurchaseParam(
      productDetails: product.handle! as ProductDetails,
    ),
  );

  @override
  Future<void> restore() => _plugin.restorePurchases();

  @override
  Future<void> finish(StoreEvent event) async {
    final purchase = event.handle;
    if (purchase is PurchaseDetails && purchase.pendingCompletePurchase) {
      await _plugin.completePurchase(purchase);
    }
  }
}
