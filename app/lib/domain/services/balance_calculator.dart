import '../models/expense.dart';

/// Who owes whom for one currency.
class Balance {
  const Balance({
    required this.currency,
    required this.creditorId,
    required this.debtorId,
    required this.amountMinor,
    required this.disputedMinor,
  });

  final String currency;

  /// The parent who is owed money. Null when settled.
  final String? creditorId;

  /// The parent who owes. Null when settled, or when only one parent has logged
  /// anything (solo use): the other parent is owed nothing and owes this amount
  /// but has no id yet.
  final String? debtorId;

  /// Amount owed, in minor units. Zero when settled.
  final int amountMinor;

  /// Shares of disputed expenses. Not counted in [amountMinor] until resolved.
  final int disputedMinor;

  bool get isSettled => amountMinor == 0;
}

/// Computes balances, one per currency, from derived expenses.
///
/// For each expense the payer paid the full amount; the other parent owes
/// [Expense.otherParentShareMinor]. Pending and approved expenses count.
/// Paid ones are settled. Disputed ones are held out in [Balance.disputedMinor].
/// With two payers the amounts are netted against each other.
List<Balance> computeBalances(Iterable<Expense> expenses) {
  final owed = <String, Map<String, int>>{}; // currency -> payerId -> owed to payer
  final disputed = <String, int>{};

  for (final x in expenses) {
    final currency = x.current.currency;
    owed.putIfAbsent(currency, () => {});
    disputed.putIfAbsent(currency, () => 0);
    switch (x.status) {
      case ExpenseStatus.paid:
        break;
      case ExpenseStatus.disputed:
        disputed[currency] = disputed[currency]! + x.otherParentShareMinor;
      case ExpenseStatus.pending:
      case ExpenseStatus.approved:
        owed[currency]![x.payerId] =
            (owed[currency]![x.payerId] ?? 0) + x.otherParentShareMinor;
    }
  }

  final currencies = owed.keys.toList()..sort();
  return [
    for (final c in currencies) _balanceFor(c, owed[c]!, disputed[c]!),
  ];
}

Balance _balanceFor(String currency, Map<String, int> owedToPayer, int disputedMinor) {
  Balance settled() => Balance(
      currency: currency,
      creditorId: null,
      debtorId: null,
      amountMinor: 0,
      disputedMinor: disputedMinor);

  final entries = owedToPayer.entries.where((e) => e.value > 0).toList();
  if (entries.isEmpty) return settled();

  if (entries.length == 1) {
    return Balance(
        currency: currency,
        creditorId: entries.first.key,
        debtorId: null,
        amountMinor: entries.first.value,
        disputedMinor: disputedMinor);
  }

  entries.sort((a, b) => b.value.compareTo(a.value));
  final net = entries[0].value - entries[1].value;
  if (net == 0) return settled();
  return Balance(
      currency: currency,
      creditorId: entries[0].key,
      debtorId: entries[1].key,
      amountMinor: net,
      disputedMinor: disputedMinor);
}
