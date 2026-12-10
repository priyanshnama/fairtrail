import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/hash_chain.dart';
import 'package:fairtrail/domain/events/ledger_event.dart';
import 'package:fairtrail/domain/models/expense.dart';
import 'package:fairtrail/domain/services/balance_calculator.dart';
import 'package:fairtrail/domain/services/ledger_fold.dart';
import 'package:flutter_test/flutter_test.dart';

const a = 'parent-a';
const b = 'parent-b';

/// Builds ledger events with increasing seq numbers. Hashes are irrelevant to
/// folding, so they are placeholders here (see hash_chain_test.dart).
class Ledger {
  final events = <LedgerEvent>[];

  LedgerEvent add(
    EventType type,
    String actor, {
    String? ref,
    Map<String, Object?> payload = const {},
  }) {
    final seq = events.length + 1;
    final e = LedgerEvent(
      id: 'e$seq',
      familyId: 'fam',
      seq: seq,
      type: type,
      actorId: actor,
      refEventId: ref,
      createdAt: DateTime.utc(2026, 12, 1).add(Duration(minutes: seq)),
      payload: canonicalJson(payload),
      prevHash: 'x',
      hash: 'x',
    );
    events.add(e);
    return e;
  }

  LedgerEvent expense(
    String payer, {
    int amount = 10000,
    int share = 50,
    String currency = 'USD',
  }) => add(
    EventType.expenseCreated,
    payer,
    payload: _details(amount: amount, share: share, currency: currency),
  );

  LedgerEvent correct(
    LedgerEvent exp,
    String actor, {
    int amount = 12000,
    int share = 50,
  }) => add(
    EventType.expenseCorrected,
    actor,
    ref: exp.id,
    payload: _details(amount: amount, share: share),
  );

  LedgerEvent approve(LedgerEvent exp, String actor) =>
      add(EventType.approved, actor, ref: exp.id);

  LedgerEvent dispute(
    LedgerEvent exp,
    String actor, {
    Object? reason = 'wrong',
  }) =>
      add(EventType.disputed, actor, ref: exp.id, payload: {'reason': reason});

  LedgerEvent pay(LedgerEvent exp, String actor) =>
      add(EventType.markedPaid, actor, ref: exp.id);
}

Map<String, Object?> _details({
  required int amount,
  required int share,
  String currency = 'USD',
}) => {
  'amount_minor': amount,
  'currency': currency,
  'date': '2026-12-01',
  'child_id': 'c1',
  'category': 'school',
  'payer_share_percent': share,
};

void main() {
  group('foldLedger', () {
    test('empty ledger has no expenses', () {
      final s = foldLedger([]);
      expect(s.expenses, isEmpty);
      expect(s.ignored, isEmpty);
    });

    test('a logged expense is pending, with the logger as payer', () {
      final l = Ledger()..expense(a);
      final x = foldLedger(l.events).expenses.single;
      expect(x.payerId, a);
      expect(x.status, ExpenseStatus.pending);
      expect(x.current.amountMinor, 10000);
      expect(x.current.date, DateTime.utc(2026, 12, 1));
      expect(x.wasCorrected, isFalse);
    });

    test('works solo: no other parent needed', () {
      final l = Ledger()
        ..expense(a)
        ..expense(a, amount: 2000);
      final s = foldLedger(l.events);
      expect(s.expenses, hasLength(2));
      expect(s.ignored, isEmpty);
    });

    test('input order does not matter, seq decides', () {
      final l = Ledger();
      final x = l.expense(a);
      l.approve(x, b);
      final s = foldLedger(l.events.reversed);
      expect(s.expenses.single.status, ExpenseStatus.approved);
    });

    test('other parent can approve', () {
      final l = Ledger();
      l.approve(l.expense(a), b);
      expect(
        foldLedger(l.events).expenses.single.status,
        ExpenseStatus.approved,
      );
    });

    test('payer cannot approve their own expense', () {
      final l = Ledger();
      l.approve(l.expense(a), a);
      final s = foldLedger(l.events);
      expect(s.expenses.single.status, ExpenseStatus.pending);
      expect(s.ignored.single.reason, contains('own expense'));
    });

    test('dispute needs a reason and keeps it', () {
      final l = Ledger();
      final x = l.expense(a);
      l.dispute(x, b, reason: '   ');
      l.dispute(x, b, reason: ' not my school ');
      final s = foldLedger(l.events);
      expect(s.expenses.single.status, ExpenseStatus.disputed);
      expect(s.expenses.single.disputeReason, 'not my school');
      expect(s.ignored.single.reason, contains('reason'));
    });

    test('a disputed expense can later be approved', () {
      final l = Ledger();
      final x = l.expense(a);
      l.dispute(x, b);
      l.approve(x, b);
      final e = foldLedger(l.events).expenses.single;
      expect(e.status, ExpenseStatus.approved);
      expect(e.disputeReason, isNull);
    });

    test(
      'correction adds a version, keeps the original, resets to pending',
      () {
        final l = Ledger();
        final x = l.expense(a, amount: 10000);
        l.approve(x, b);
        l.correct(x, a, amount: 12000);
        final e = foldLedger(l.events).expenses.single;
        expect(e.versions.map((v) => v.amountMinor), [10000, 12000]);
        expect(e.original.amountMinor, 10000);
        expect(e.current.amountMinor, 12000);
        expect(e.status, ExpenseStatus.pending);
        expect(e.wasCorrected, isTrue);
        expect(e.events, hasLength(3));
      },
    );

    test('only the payer can correct', () {
      final l = Ledger();
      final x = l.expense(a);
      l.correct(x, b);
      final s = foldLedger(l.events);
      expect(s.expenses.single.versions, hasLength(1));
      expect(s.ignored.single.reason, contains('payer'));
    });

    test('paid is final: later events are ignored', () {
      final l = Ledger();
      final x = l.expense(a);
      l.pay(x, b);
      l.correct(x, a);
      l.dispute(x, b);
      final s = foldLedger(l.events);
      expect(s.expenses.single.status, ExpenseStatus.paid);
      expect(s.expenses.single.versions, hasLength(1));
      expect(s.ignored, hasLength(2));
    });

    test('payer cannot mark their own expense paid', () {
      final l = Ledger();
      l.pay(l.expense(a), a);
      expect(
        foldLedger(l.events).expenses.single.status,
        ExpenseStatus.pending,
      );
    });

    test('events about unknown expenses are ignored', () {
      final l = Ledger();
      l.add(EventType.approved, b, ref: 'nope');
      final s = foldLedger(l.events);
      expect(s.expenses, isEmpty);
      expect(s.ignored.single.reason, contains('unknown'));
    });

    test('invalid expense details are ignored', () {
      final l = Ledger();
      l.add(EventType.expenseCreated, a, payload: {'amount_minor': -5});
      l.add(
        EventType.expenseCreated,
        a,
        payload: _details(amount: 100, share: 150),
      );
      final s = foldLedger(l.events);
      expect(s.expenses, isEmpty);
      expect(s.ignored, hasLength(2));
    });

    test('nothing is lost: every event is either applied or ignored', () {
      final l = Ledger();
      final x = l.expense(a);
      l.approve(x, a); // ignored
      l.dispute(x, b);
      l.correct(x, a);
      l.pay(x, b);
      final s = foldLedger(l.events);
      final applied = s.expenses.fold<int>(0, (n, e) => n + e.events.length);
      expect(applied + s.ignored.length, l.events.length);
    });
  });

  group('otherParentShareMinor', () {
    int share(int amount, int payerPct) {
      final l = Ledger()..expense(a, amount: amount, share: payerPct);
      return foldLedger(l.events).expenses.single.otherParentShareMinor;
    }

    test('50/50', () => expect(share(10000, 50), 5000));
    test('60/40 payer bears 60', () => expect(share(10000, 60), 4000));
    test(
      'payer bears 100 means nothing owed',
      () => expect(share(10000, 100), 0),
    );
    test(
      'payer bears 0 means other owes all',
      () => expect(share(10000, 0), 10000),
    );
    test('rounds half up', () => expect(share(1, 50), 1)); // 0.5 -> 1
    test('rounds down below half', () => expect(share(1, 70), 0)); // 0.3 -> 0
  });

  group('computeBalances', () {
    Balance only(Ledger l) =>
        computeBalances(foldLedger(l.events).expenses).single;

    test('no expenses gives no balances', () {
      expect(computeBalances([]), isEmpty);
    });

    test('solo parent: creditor is the payer, debtor unknown', () {
      final l = Ledger()..expense(a, amount: 10000);
      final bal = only(l);
      expect(bal.creditorId, a);
      expect(bal.debtorId, isNull);
      expect(bal.amountMinor, 5000);
    });

    test('two parents net against each other', () {
      final l = Ledger()
        ..expense(a, amount: 10000) // B owes A 5000
        ..expense(b, amount: 4000); // A owes B 2000
      final bal = only(l);
      expect(bal.creditorId, a);
      expect(bal.debtorId, b);
      expect(bal.amountMinor, 3000);
    });

    test('equal debts cancel to settled', () {
      final l = Ledger()
        ..expense(a, amount: 10000)
        ..expense(b, amount: 10000);
      expect(only(l).isSettled, isTrue);
    });

    test('paid expenses are settled and excluded', () {
      final l = Ledger();
      final x = l.expense(a, amount: 10000);
      l.expense(a, amount: 2000);
      l.pay(x, b);
      expect(only(l).amountMinor, 1000);
    });

    test('disputed expenses are held out of the balance', () {
      final l = Ledger();
      final x = l.expense(a, amount: 10000);
      l.expense(a, amount: 2000);
      l.dispute(x, b);
      final bal = only(l);
      expect(bal.amountMinor, 1000);
      expect(bal.disputedMinor, 5000);
    });

    test('a correction changes the balance; the old amount stops counting', () {
      final l = Ledger();
      final x = l.expense(a, amount: 10000);
      l.correct(x, a, amount: 20000);
      expect(only(l).amountMinor, 10000);
    });

    test('uneven split uses the split stored on the expense', () {
      final l = Ledger()..expense(a, amount: 10000, share: 70);
      expect(only(l).amountMinor, 3000);
    });

    test('currencies are never mixed', () {
      final l = Ledger()
        ..expense(a, amount: 10000, currency: 'USD')
        ..expense(a, amount: 10000, currency: 'GBP');
      final bals = computeBalances(foldLedger(l.events).expenses);
      expect(bals.map((x) => x.currency), ['GBP', 'USD']);
      expect(bals.every((x) => x.amountMinor == 5000), isTrue);
    });
  });
}
