import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/billing_store.dart';
import 'entitlement.dart';

enum BillingStatus { loading, ready, purchasing, pending, restoring }

class BillingState {
  const BillingState({
    this.status = BillingStatus.loading,
    this.available = true,
    this.products = const [],
    this.entitlement = Entitlement.none,
    this.message,
  });

  final BillingStatus status;

  /// False when the store cannot be reached (no Play services, offline).
  final bool available;
  final List<StoreProduct> products;
  final Entitlement entitlement;

  /// Latest user-facing note: an error or a result such as "Nothing to restore".
  final String? message;

  bool get busy =>
      status == BillingStatus.loading ||
      status == BillingStatus.purchasing ||
      status == BillingStatus.restoring;

  StoreProduct? product(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  BillingState copyWith({
    BillingStatus? status,
    bool? available,
    List<StoreProduct>? products,
    Entitlement? entitlement,
    String? Function()? message,
  }) => BillingState(
    status: status ?? this.status,
    available: available ?? this.available,
    products: products ?? this.products,
    entitlement: entitlement ?? this.entitlement,
    message: message != null ? message() : this.message,
  );
}

class BillingController extends Notifier<BillingState> {
  StreamSubscription<StoreEvent>? _sub;
  Future<void>? _loading;

  BillingStore get _store => ref.read(billingStoreProvider);

  @override
  BillingState build() {
    _sub = _store.events.listen(_onEvent);
    ref.onDispose(() => _sub?.cancel());
    _loading = _load();
    return const BillingState();
  }

  /// Completes once products and owned purchases have been fetched.
  Future<void> ready() => _loading ?? Future.value();

  Future<void> _load() async {
    try {
      if (!await _store.isAvailable()) {
        state = state.copyWith(
          status: BillingStatus.ready,
          available: false,
          message: () =>
              'Purchases are not available on this device right now.',
        );
        return;
      }
      final products = await _store.loadProducts();
      final owned = await _store.restore();
      state = state.copyWith(
        status: BillingStatus.ready,
        products: products,
        entitlement: Entitlement(owned),
      );
    } catch (_) {
      state = state.copyWith(
        status: BillingStatus.ready,
        available: false,
        message: () => 'Could not reach the store. Check your connection.',
      );
    }
  }

  void _onEvent(StoreEvent e) {
    switch (e) {
      case StorePurchased(:final purchase):
        final owned = [
          for (final p in state.entitlement.owned)
            if (p.id != purchase.id) p,
          purchase,
        ];
        state = state.copyWith(
          status: BillingStatus.ready,
          entitlement: Entitlement(owned),
          message: () => null,
        );
      case StorePending():
        state = state.copyWith(
          status: BillingStatus.pending,
          message: () =>
              'Your payment is still being processed. Export unlocks as soon '
              'as Google Play confirms it.',
        );
      case StoreCancelled():
        state = state.copyWith(
          status: BillingStatus.ready,
          message: () => null,
        );
      case StoreFailed(:final message):
        state = state.copyWith(
          status: BillingStatus.ready,
          message: () => message,
        );
    }
  }

  Future<void> buy(String productId) async {
    if (state.busy) return;
    state = state.copyWith(
      status: BillingStatus.purchasing,
      message: () => null,
    );
    try {
      await _store.buy(productId);
    } catch (_) {
      state = state.copyWith(
        status: BillingStatus.ready,
        message: () => 'Could not start the purchase. Please try again.',
      );
    }
  }

  Future<void> restore() async {
    if (state.busy) return;
    state = state.copyWith(
      status: BillingStatus.restoring,
      message: () => null,
    );
    try {
      final owned = await _store.restore();
      state = state.copyWith(
        status: BillingStatus.ready,
        entitlement: Entitlement(owned),
        message: () => owned.isEmpty
            ? 'No earlier purchases found for this Google account.'
            : 'Purchases restored.',
      );
    } catch (_) {
      state = state.copyWith(
        status: BillingStatus.ready,
        message: () => 'Could not restore purchases. Please try again.',
      );
    }
  }

  /// Uses up one single-export credit. No-op for Pro or when none is left.
  Future<void> spendCredit() async {
    final ent = state.entitlement;
    if (ent.isPro || ent.credits.isEmpty) return;
    final credit = ent.credits.first;
    await _store.consume(credit);
    state = state.copyWith(
      entitlement: Entitlement([
        for (final p in ent.owned)
          if (p.id != credit.id) p,
      ]),
    );
  }
}

/// Overridden in `main.dart` with the Play implementation, and in tests with a
/// fake.
final billingStoreProvider = Provider<BillingStore>(
  (ref) => throw UnimplementedError('billingStoreProvider not overridden'),
);

final billingControllerProvider =
    NotifierProvider<BillingController, BillingState>(BillingController.new);
