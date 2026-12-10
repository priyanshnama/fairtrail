import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/expense_payload.dart';
import 'package:fairtrail/domain/events/ledger_event.dart';
import 'package:fairtrail/domain/services/ledger_fold.dart';
import 'package:fairtrail/domain/services/version_diff.dart';
import 'package:flutter_test/flutter_test.dart';

LedgerEvent _event(
  int seq,
  EventType type,
  String actor, {
  String? ref,
  int amount = 1000,
  String? receipt,
}) => LedgerEvent(
  id: 'e$seq',
  familyId: 'f',
  seq: seq,
  type: type,
  actorId: actor,
  refEventId: ref,
  createdAt: DateTime.utc(2026, 12, 1, 0, seq),
  payload: buildExpensePayload(
    amountMinor: amount,
    currency: 'USD',
    date: DateTime(2026, 11, 30),
    childId: 'c',
    category: 'school',
    payerSharePercent: 50,
  ),
  prevHash: 'x',
  hash: 'x',
  receiptPath: receipt,
);

void main() {
  test('a correction without a new photo keeps the receipt on file', () {
    final state = foldLedger([
      _event(1, EventType.expenseCreated, 'a', receipt: 'f/1.png'),
      _event(2, EventType.expenseCorrected, 'a', ref: 'e1', amount: 2000),
    ]);
    final e = state.expenses.single;
    expect(e.versions.length, 2);
    expect(e.original.amountMinor, 1000);
    expect(e.original.receiptPath, 'f/1.png');
    expect(e.current.amountMinor, 2000);
    expect(e.current.receiptPath, 'f/1.png');
  });

  test('a correction with a new photo replaces the current receipt only', () {
    final e = foldLedger([
      _event(1, EventType.expenseCreated, 'a', receipt: 'f/1.png'),
      _event(
        2,
        EventType.expenseCorrected,
        'a',
        ref: 'e1',
        receipt: 'f/2.png',
      ),
    ]).expenses.single;
    expect(e.original.receiptPath, 'f/1.png');
    expect(e.current.receiptPath, 'f/2.png');
  });

  test('changedFields lists only what the correction changed', () {
    final e = foldLedger([
      _event(1, EventType.expenseCreated, 'a'),
      _event(2, EventType.expenseCorrected, 'a', ref: 'e1', amount: 2000),
    ]).expenses.single;
    expect(changedFields(e.original, e.current), [ExpenseField.amount]);
    expect(changedFields(e.current, e.current), isEmpty);
  });
}
