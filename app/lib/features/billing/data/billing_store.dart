/// Store product ids. Must match the ids created in Play Console.
class BillingIds {
  const BillingIds._();

  static const exportSingle = 'export_single';
  static const proMonthly = 'pro_monthly';
  static const proYearly = 'pro_yearly';

  static const all = {exportSingle, proMonthly, proYearly};
  static bool isPro(String id) => id == proMonthly || id == proYearly;
}

/// A product as the store describes it. [price] is already localised.
class StoreProduct {
  const StoreProduct({
    required this.id,
    required this.title,
    required this.price,
  });

  final String id;
  final String title;
  final String price;
}

/// A purchase the store says the user currently owns and has not used up.
class StorePurchase {
  const StorePurchase({required this.id, required this.productId});

  /// Unique per purchase (Play purchase token / order id).
  final String id;
  final String productId;
}

/// Live results of a buy attempt.
sealed class StoreEvent {
  const StoreEvent();
}

class StorePurchased extends StoreEvent {
  const StorePurchased(this.purchase);
  final StorePurchase purchase;
}

/// Payment is waiting on something (e.g. cash payment, parental approval).
class StorePending extends StoreEvent {
  const StorePending(this.productId);
  final String productId;
}

class StoreCancelled extends StoreEvent {
  const StoreCancelled();
}

class StoreFailed extends StoreEvent {
  const StoreFailed(this.message);
  final String message;
}

/// Our view of the app store. The Play implementation wraps `in_app_purchase`;
/// tests use a fake.
abstract class BillingStore {
  Future<bool> isAvailable();

  /// Products found in the store. Missing ids are simply absent.
  Future<List<StoreProduct>> loadProducts();

  /// Results of [buy] calls (and purchases completed outside the app).
  Stream<StoreEvent> get events;

  /// Starts the purchase flow. Outcome arrives on [events].
  Future<void> buy(String productId);

  /// Everything the user currently owns: active subscriptions and unused
  /// single-export purchases. Authoritative: replaces any local view.
  Future<List<StorePurchase>> restore();

  /// Uses up a single-export purchase so it cannot be spent twice.
  Future<void> consume(StorePurchase purchase);
}
