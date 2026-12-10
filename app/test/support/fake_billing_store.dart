import 'dart:async';

import 'package:fairtrail/features/billing/data/billing_store.dart';

/// In-memory store. Tests drive outcomes by setting [nextBuy].
class FakeBillingStore implements BillingStore {
  bool available = true;
  bool failLoad = false;
  bool failBuy = false;
  List<StoreProduct> products = const [
    StoreProduct(
      id: BillingIds.exportSingle,
      title: 'One export',
      price: r'$4.99',
    ),
    StoreProduct(
      id: BillingIds.proMonthly,
      title: 'Pro monthly',
      price: r'$3.99',
    ),
    StoreProduct(
      id: BillingIds.proYearly,
      title: 'Pro yearly',
      price: r'$29.99',
    ),
  ];

  /// What the store reports as owned (survives "reinstall").
  final owned = <StorePurchase>[];

  /// Outcome of the next [buy]: purchased (default), pending, cancelled, failed.
  StoreEvent Function(String productId)? nextBuy;

  final bought = <String>[];
  final consumed = <String>[];
  int _n = 0;
  final _events = StreamController<StoreEvent>.broadcast();

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<StoreProduct>> loadProducts() async {
    if (failLoad) throw Exception('offline');
    return products;
  }

  @override
  Stream<StoreEvent> get events => _events.stream;

  @override
  Future<void> buy(String productId) async {
    if (failBuy) throw Exception('billing');
    bought.add(productId);
    final event =
        nextBuy?.call(productId) ??
        StorePurchased(StorePurchase(id: 'p${++_n}', productId: productId));
    if (event is StorePurchased) owned.add(event.purchase);
    scheduleMicrotask(() => _events.add(event));
  }

  @override
  Future<List<StorePurchase>> restore() async => List.of(owned);

  @override
  Future<void> consume(StorePurchase purchase) async {
    consumed.add(purchase.id);
    owned.removeWhere((p) => p.id == purchase.id);
  }
}
