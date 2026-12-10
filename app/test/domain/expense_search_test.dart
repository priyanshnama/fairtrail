import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/models/expense.dart';
import 'package:fairtrail/domain/services/expense_search.dart';
import 'package:fairtrail/domain/services/ledger_fold.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ledger_fold_test.dart' show Ledger, a, b;

const names = {'c1': 'Ava', 'c2': 'Ben'};

Map<String, Object?> d({
  int amount = 10000,
  String child = 'c1',
  String category = 'school',
  String date = '2026-12-01',
  String? note,
}) => {
  'amount_minor': amount,
  'currency': 'USD',
  'date': date,
  'child_id': child,
  'category': category,
  'payer_share_percent': 50,
  'description': ?note,
};

void main() {
  late Ledger l;
  setUp(() => l = Ledger());

  List<Expense> fold() => foldLedger(l.events).expenses;
  List<String> ids(ExpenseFilter f) => [
    for (final r in searchExpenses(fold(), f, childNames: names)) r.expense.id,
  ];

  test('empty filter returns everything, newest logged first', () {
    l.add(EventType.expenseCreated, a, payload: d());
    l.add(EventType.expenseCreated, a, payload: d());
    expect(ids(const ExpenseFilter()), ['e2', 'e1']);
    expect(const ExpenseFilter().isEmpty, isTrue);
  });

  test('text matches note, category, child and amount forms', () {
    l.add(
      EventType.expenseCreated,
      a,
      payload: d(amount: 125050, note: 'Science museum trip'),
    );
    l.add(
      EventType.expenseCreated,
      a,
      payload: d(child: 'c2', category: 'medical'),
    );
    expect(ids(const ExpenseFilter(query: 'MUSEUM')), ['e1']);
    expect(ids(const ExpenseFilter(query: 'medical')), ['e2']);
    expect(ids(const ExpenseFilter(query: 'ben')), ['e2']);
    expect(ids(const ExpenseFilter(query: '1250.50')), ['e1']);
    expect(ids(const ExpenseFilter(query: r'$1,250.50')), ['e1']);
    expect(ids(const ExpenseFilter(query: 'nothing')), isEmpty);
  });

  test('every word must match', () {
    l.add(EventType.expenseCreated, a, payload: d(note: 'Piano lessons'));
    expect(ids(const ExpenseFilter(query: 'piano ava')), ['e1']);
    expect(ids(const ExpenseFilter(query: 'piano ben')), isEmpty);
  });

  test('an old amount still finds a corrected expense and says so', () {
    final e = l.add(EventType.expenseCreated, a, payload: d(amount: 5000));
    l.add(EventType.expenseCorrected, a, ref: e.id, payload: d(amount: 7500));
    final old = searchExpenses(
      fold(),
      const ExpenseFilter(query: '50.00'),
      childNames: names,
    ).single;
    expect(old.viaEarlierVersion, isTrue);
    expect(old.matched.amountMinor, 5000);
    expect(old.expense.wasCorrected, isTrue);

    final now = searchExpenses(
      fold(),
      const ExpenseFilter(query: '75.00'),
      childNames: names,
    ).single;
    expect(now.viaEarlierVersion, isFalse);
  });

  test('current values win when old and new both match', () {
    final e = l.add(EventType.expenseCreated, a, payload: d(note: 'Shoes'));
    l.add(
      EventType.expenseCorrected,
      a,
      ref: e.id,
      payload: d(note: 'Shoes', amount: 9000),
    );
    final r = searchExpenses(
      fold(),
      const ExpenseFilter(query: 'shoes'),
    ).single;
    expect(r.viaEarlierVersion, isFalse);
  });

  test('structured filters use current values', () {
    final e = l.add(EventType.expenseCreated, a, payload: d(child: 'c1'));
    l.add(
      EventType.expenseCorrected,
      a,
      ref: e.id,
      payload: d(child: 'c2', category: 'clothing'),
    );
    expect(ids(const ExpenseFilter(childId: 'c1')), isEmpty);
    expect(ids(const ExpenseFilter(childId: 'c2')), ['e1']);
    expect(ids(const ExpenseFilter(category: 'clothing')), ['e1']);
    expect(ids(const ExpenseFilter(category: 'school')), isEmpty);
  });

  test('status and payer filters', () {
    final e1 = l.add(EventType.expenseCreated, a, payload: d());
    l.add(EventType.expenseCreated, b, payload: d());
    final e3 = l.add(EventType.expenseCreated, a, payload: d());
    l.approve(e1, b);
    l.dispute(e3, b);
    expect(ids(const ExpenseFilter(statuses: {ExpenseStatus.approved})), [
      'e1',
    ]);
    expect(
      ids(
        const ExpenseFilter(
          statuses: {ExpenseStatus.pending, ExpenseStatus.disputed},
        ),
      ),
      ['e3', 'e2'],
    );
    expect(ids(const ExpenseFilter(payerId: b)), ['e2']);
    expect(ids(const ExpenseFilter(notPayerId: a)), ['e2']);
  });

  test('date range is inclusive on both ends', () {
    l.add(EventType.expenseCreated, a, payload: d(date: '2026-11-30'));
    l.add(EventType.expenseCreated, a, payload: d(date: '2026-12-01'));
    l.add(EventType.expenseCreated, a, payload: d(date: '2026-12-15'));
    l.add(EventType.expenseCreated, a, payload: d(date: '2026-12-16'));
    final f = ExpenseFilter(
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 15, 18),
    );
    expect(ids(f), ['e3', 'e2']);
  });

  test('text and filters combine', () {
    l.add(EventType.expenseCreated, a, payload: d(note: 'Books'));
    l.add(
      EventType.expenseCreated,
      a,
      payload: d(note: 'Books', category: 'other'),
    );
    expect(ids(const ExpenseFilter(query: 'books', category: 'other')), ['e2']);
  });
}
