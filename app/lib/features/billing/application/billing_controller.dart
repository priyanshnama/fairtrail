import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../family/application/family_providers.dart';
import '../data/billing_store.dart';
import 'plan_providers.dart';

enum BillingStatus { loading, ready, purchasing, pending, restoring }

class BillingState {
  const BillingState({
    this.status = BillingStatus.loading,
    this.available = true,
    this.products = const [],
    this.message,
  });

  final BillingStatus status;

  /// False when the store cannot be reached (no Play services, offline).
  final bool available;
  final List<StoreProduct> products;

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
    String? Function()? message,
  }) => BillingState(
    status: status ?? this.status,
    available: available ?? this.available,
    products: products ?? this.products,
    message: message != null ? message() : this.message,
  );
}

/// Talks to the store. Who is Pro is decided by the server: a purchase only
/// counts once `verify-purchase` has confirmed it with Google.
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

  /// Completes once products have been fetched.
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
      state = state.copyWith(status: BillingStatus.ready, products: products);
    } catch (_) {
      state = state.copyWith(
        status: BillingStatus.ready,
        available: false,
        message: () => 'Could not reach the store. Check your connection.',
      );
    }
  }

  /// Sends the purchase to the server; on success acknowledges it with Play and
  /// refreshes the plan. Returns whether the server confirmed it.
  Future<bool> _verify(StorePurchase purchase) async {
    final family = ref.read(familyProvider).value;
    if (family == null) return false;
    final ok = await ref
        .read(familyPlanRepositoryProvider)
        .verifyPurchase(family.id, purchase.id);
    if (ok) {
      await _store.acknowledge(purchase);
      ref.invalidate(familyPlanProvider);
    }
    return ok;
  }

  Future<void> _onEvent(StoreEvent e) async {
    switch (e) {
      case StorePurchased(:final purchase):
        bool ok;
        try {
          ok = await _verify(purchase);
        } catch (_) {
          ok = false;
        }
        state = state.copyWith(
          status: BillingStatus.ready,
          message: () => ok
              ? null
              : 'We could not confirm your purchase yet. Tap Restore '
                    'purchases in a moment; you have not been charged twice.',
        );
      case StorePending():
        state = state.copyWith(
          status: BillingStatus.pending,
          message: () =>
              'Your payment is still being processed. Pro unlocks as soon '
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

  /// Starts the family's once-only 7-day trial (either parent can).
  Future<void> startTrial() async {
    await ready(); // the trial needs no store, but do not race the first load
    if (state.busy) return;
    final family = ref.read(familyProvider).value;
    if (family == null) return;
    state = state.copyWith(
      status: BillingStatus.purchasing,
      message: () => null,
    );
    try {
      await ref.read(familyPlanRepositoryProvider).startTrial(family.id);
      ref.invalidate(familyPlanProvider);
      state = state.copyWith(status: BillingStatus.ready);
    } catch (_) {
      ref.invalidate(familyPlanProvider);
      state = state.copyWith(
        status: BillingStatus.ready,
        message: () =>
            'Could not start the trial. It may already have been used.',
      );
    }
  }

  /// Re-sends whatever the Google account owns to the server, so a purchase
  /// made on another phone (or lost to a failed check) is picked up for this
  /// family.
  Future<void> restore() async {
    if (state.busy) return;
    state = state.copyWith(
      status: BillingStatus.restoring,
      message: () => null,
    );
    try {
      final owned = await _store.restore();
      var confirmed = false;
      for (final p in owned) {
        if (await _verify(p)) confirmed = true;
      }
      state = state.copyWith(
        status: BillingStatus.ready,
        message: () => owned.isEmpty
            ? 'No earlier purchases found for this Google account.'
            : confirmed
            ? 'Purchases restored.'
            : 'We found a purchase but could not confirm it. Try again soon.',
      );
    } catch (_) {
      state = state.copyWith(
        status: BillingStatus.ready,
        message: () => 'Could not restore purchases. Please try again.',
      );
    }
  }
}

/// Overridden in `main.dart` with the Play implementation, and in tests with a
/// fake.
final billingStoreProvider = Provider<BillingStore>(
  (ref) => throw UnimplementedError('billingStoreProvider not overridden'),
);

final billingControllerProvider =
    NotifierProvider<BillingController, BillingState>(BillingController.new);
