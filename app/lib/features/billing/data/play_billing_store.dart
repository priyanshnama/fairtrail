import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'billing_store.dart';

/// Google Play implementation of [BillingStore] using `in_app_purchase`.
///
/// Single exports are bought with `autoConsume: false`: the purchase stays
/// unconsumed in Play until [consume] is called after a successful export, so
/// an unused credit survives reinstalls and new phones (see the paywall plan).
///
/// Not exercised by automated tests (needs Play Console and a real device);
/// everything above it is tested with a fake [BillingStore].
class PlayBillingStore implements BillingStore {
  PlayBillingStore({InAppPurchase? iap})
    : _iap = iap ?? InAppPurchase.instance {
    _sub = _iap.purchaseStream.listen(_onPurchases, onError: _onError);
  }

  final InAppPurchase _iap;
  late final StreamSubscription<List<PurchaseDetails>> _sub;
  final _events = StreamController<StoreEvent>.broadcast();
  final _products = <String, ProductDetails>{};
  final _owned = <String, PurchaseDetails>{};
  Completer<List<StorePurchase>>? _restoring;

  void dispose() {
    _sub.cancel();
    _events.close();
  }

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Future<List<StoreProduct>> loadProducts() async {
    final response = await _iap.queryProductDetails(BillingIds.all);
    if (response.error != null) throw Exception(response.error!.message);
    for (final p in response.productDetails) {
      _products[p.id] = p;
    }
    return [
      for (final p in response.productDetails)
        StoreProduct(id: p.id, title: p.title, price: p.price),
    ];
  }

  @override
  Stream<StoreEvent> get events => _events.stream;

  @override
  Future<void> buy(String productId) async {
    final product = _products[productId];
    if (product == null) {
      _events.add(const StoreFailed('That option is not available right now.'));
      return;
    }
    final param = PurchaseParam(productDetails: product);
    final started = productId == BillingIds.exportSingle
        ? await _iap.buyConsumable(purchaseParam: param, autoConsume: false)
        : await _iap.buyNonConsumable(purchaseParam: param);
    if (!started) {
      _events.add(const StoreFailed('Could not start the purchase.'));
    }
  }

  @override
  Future<List<StorePurchase>> restore() {
    final completer = _restoring = Completer<List<StorePurchase>>();
    _iap.restorePurchases().catchError((Object e) {
      if (!completer.isCompleted) completer.completeError(e);
    });
    return completer.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        _restoring = null;
        throw TimeoutException('restore');
      },
    );
  }

  @override
  Future<void> consume(StorePurchase purchase) async {
    final details = _owned[purchase.id];
    if (details == null) return;
    final addition = _iap
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final result = await addition.consumePurchase(details);
    if (result.responseCode != BillingResponse.ok) {
      throw Exception('consume failed: ${result.responseCode}');
    }
    _owned.remove(purchase.id);
  }

  void _onError(Object error) {
    _events.add(const StoreFailed('Something went wrong with the store.'));
  }

  Future<void> _onPurchases(List<PurchaseDetails> batch) async {
    final restoring = _restoring;
    if (restoring != null) {
      // A restore batch is the complete list of what the user owns.
      _restoring = null;
      _owned.clear();
      for (final d in batch) {
        if (d.status == PurchaseStatus.purchased ||
            d.status == PurchaseStatus.restored) {
          _owned[_idOf(d)] = d;
          if (d.pendingCompletePurchase) await _iap.completePurchase(d);
        }
      }
      if (!restoring.isCompleted) {
        restoring.complete([for (final d in _owned.values) _toPurchase(d)]);
      }
      return;
    }

    for (final d in batch) {
      switch (d.status) {
        case PurchaseStatus.pending:
          _events.add(StorePending(d.productID));
        case PurchaseStatus.canceled:
          _events.add(const StoreCancelled());
        case PurchaseStatus.error:
          _events.add(
            StoreFailed(d.error?.message ?? 'The purchase did not go through.'),
          );
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _owned[_idOf(d)] = d;
          if (d.pendingCompletePurchase) await _iap.completePurchase(d);
          _events.add(StorePurchased(_toPurchase(d)));
      }
    }
  }

  static String _idOf(PurchaseDetails d) =>
      d.verificationData.serverVerificationData;

  static StorePurchase _toPurchase(PurchaseDetails d) =>
      StorePurchase(id: _idOf(d), productId: d.productID);
}
