import 'balance_calculator.dart';

enum BalanceDirection {
  /// The other parent owes the viewer.
  owedToYou,

  /// The viewer owes the other parent.
  youOwe,
  settled,
}

/// One currency's balance from the viewer's point of view.
class BalanceLine {
  const BalanceLine({
    required this.currency,
    required this.direction,
    required this.amountMinor,
    required this.disputedMinor,
  });

  final String currency;
  final BalanceDirection direction;

  /// Net amount in minor units. Zero when settled.
  final int amountMinor;

  /// Disputed shares, held out of [amountMinor].
  final int disputedMinor;

  bool get hasDisputed => disputedMinor > 0;
}

/// Per-currency balance lines for one viewer. Currencies are never mixed.
class BalanceSummary {
  const BalanceSummary(this.lines);

  final List<BalanceLine> lines;

  bool get isEmpty => lines.isEmpty;
}

/// Maps [balances] to the point of view of [myUserId].
///
/// The creditor is the parent who is owed. In solo use the only payer is the
/// creditor, so the viewer is owed by the (not yet joined) other parent.
BalanceSummary summarizeBalances(List<Balance> balances, String? myUserId) {
  return BalanceSummary([
    for (final b in balances)
      BalanceLine(
        currency: b.currency,
        direction: b.isSettled || b.creditorId == null
            ? BalanceDirection.settled
            : b.creditorId == myUserId
            ? BalanceDirection.owedToYou
            : BalanceDirection.youOwe,
        amountMinor: b.amountMinor,
        disputedMinor: b.disputedMinor,
      ),
  ]);
}
