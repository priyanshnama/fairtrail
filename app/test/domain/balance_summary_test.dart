import 'package:fairtrail/domain/services/balance_calculator.dart';
import 'package:fairtrail/domain/services/balance_summary.dart';
import 'package:flutter_test/flutter_test.dart';

Balance _b(
  String currency, {
  String? creditor,
  String? debtor,
  int amount = 0,
  int disputed = 0,
}) => Balance(
  currency: currency,
  creditorId: creditor,
  debtorId: debtor,
  amountMinor: amount,
  disputedMinor: disputed,
);

void main() {
  test('no balances gives an empty summary', () {
    expect(summarizeBalances(const [], 'me').isEmpty, isTrue);
  });

  test('viewer is the creditor: owed to you', () {
    final l = summarizeBalances([
      _b('USD', creditor: 'me', debtor: 'them', amount: 500),
    ], 'me').lines.single;
    expect(l.direction, BalanceDirection.owedToYou);
    expect(l.amountMinor, 500);
  });

  test('solo: lone payer is the creditor, other parent has no id', () {
    final l = summarizeBalances([
      _b('USD', creditor: 'me', amount: 1020),
    ], 'me').lines.single;
    expect(l.direction, BalanceDirection.owedToYou);
    expect(l.amountMinor, 1020);
  });

  test('other parent is the creditor: you owe', () {
    final l = summarizeBalances([
      _b('USD', creditor: 'them', debtor: 'me', amount: 700),
    ], 'me').lines.single;
    expect(l.direction, BalanceDirection.youOwe);
    expect(l.amountMinor, 700);
  });

  test('settled', () {
    final l = summarizeBalances([_b('USD')], 'me').lines.single;
    expect(l.direction, BalanceDirection.settled);
    expect(l.amountMinor, 0);
    expect(l.hasDisputed, isFalse);
  });

  test('disputed amount is kept separate, even when otherwise settled', () {
    final l = summarizeBalances([_b('USD', disputed: 300)], 'me').lines.single;
    expect(l.direction, BalanceDirection.settled);
    expect(l.disputedMinor, 300);
    expect(l.hasDisputed, isTrue);
  });

  test('currencies stay separate with their own directions', () {
    final s = summarizeBalances([
      _b('EUR', creditor: 'them', debtor: 'me', amount: 100),
      _b('USD', creditor: 'me', amount: 200),
    ], 'me');
    expect(s.lines.map((l) => (l.currency, l.direction)), [
      ('EUR', BalanceDirection.youOwe),
      ('USD', BalanceDirection.owedToYou),
    ]);
  });

  test('payments by both parents net out via computeBalances input', () {
    // computeBalances nets two payers; the summary just reads its result.
    final l = summarizeBalances([
      _b('USD', creditor: 'them', debtor: 'me', amount: 250),
    ], 'me').lines.single;
    expect(l.direction, BalanceDirection.youOwe);
    expect(l.amountMinor, 250);
  });
}
