import 'package:flutter/foundation.dart';

/// A product as the store describes it.
@immutable
class StoreProduct {
  const StoreProduct({required this.id, required this.price, this.handle});

  final String id;

  /// The price in the player's own currency, worded by the store
  /// ("\$2.99", "2,99 €").
  final String price;

  /// Whatever the store's own library needs to start the purchase.
  final Object? handle;
}

/// What the store reports about a purchase.
enum StoreEventKind {
  /// Paid for just now.
  purchased,

  /// Bought earlier, found again by "Restore purchases".
  restored,

  /// Waiting for approval (Apple's "Ask to Buy"). A [purchased] follows
  /// if and when it is approved, even days later.
  pending,

  /// The player closed the store's sheet.
  cancelled,

  /// The store refused, or something went wrong.
  failed,
}

/// One piece of news from the store about one product.
@immutable
class StoreEvent {
  const StoreEvent({required this.productId, required this.kind, this.handle});

  final String productId;
  final StoreEventKind kind;

  /// Whatever the store's own library needs to mark the purchase as dealt
  /// with (see [StoreApi.finish]).
  final Object? handle;
}

/// The calls into the phone's store (Apple's App Store), kept apart from
/// the decisions in `StorePurchaseService` so that those can be tested.
/// `InAppPurchaseStore` is the real one.
///
/// Every method may throw; the service treats that as "the store can not
/// be reached".
abstract class StoreApi {
  /// News about purchases: ones started here, ones restored, and ones
  /// approved or finished while the app was closed.
  Stream<List<StoreEvent>> get events;

  /// False if purchases are switched off on this phone, or the store can
  /// not be used at all.
  Future<bool> isAvailable();

  /// Looks a product up. Null if the store does not know it (it has not
  /// been set up there, or is not approved for sale yet).
  Future<StoreProduct?> product(String id);

  /// Opens the store's own purchase sheet for a product that is bought
  /// once and kept. The outcome arrives through [events]. Returns false
  /// if the request could not even be sent.
  Future<bool> buy(StoreProduct product);

  /// Asks the store which purchases this account already owns. Each one
  /// arrives through [events] as [StoreEventKind.restored].
  Future<void> restore();

  /// Tells the store an event has been dealt with. (Until then it keeps
  /// sending it again.)
  Future<void> finish(StoreEvent event);
}
