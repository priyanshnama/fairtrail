import '../data/billing_store.dart';

/// What the user is allowed to do, derived from what they own.
class Entitlement {
  const Entitlement(this.owned);

  static const none = Entitlement([]);

  final List<StorePurchase> owned;

  bool get isPro => owned.any((p) => BillingIds.isPro(p.productId));

  List<StorePurchase> get credits =>
      owned.where((p) => p.productId == BillingIds.exportSingle).toList();

  int get exportCredits => credits.length;

  bool get canExport => isPro || exportCredits > 0;
}
