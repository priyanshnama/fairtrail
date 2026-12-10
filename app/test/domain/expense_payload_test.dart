import 'dart:convert';
import 'dart:typed_data';

import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/expense_payload.dart';
import 'package:fairtrail/domain/events/ledger_event.dart';
import 'package:fairtrail/domain/models/expense_category.dart';
import 'package:fairtrail/domain/models/family.dart';
import 'package:fairtrail/domain/services/ledger_fold.dart';
import 'package:flutter_test/flutter_test.dart';

LedgerEvent _event(String payload) => LedgerEvent(
  id: 'e1',
  familyId: 'f1',
  seq: 1,
  type: EventType.expenseCreated,
  actorId: 'u1',
  refEventId: null,
  createdAt: DateTime.utc(2026, 12, 10),
  payload: payload,
  prevHash: '0' * 64,
  hash: 'x',
);

void main() {
  test('payload is canonical: sorted keys, compact', () {
    final p = buildExpensePayload(
      amountMinor: 5000,
      currency: 'USD',
      date: DateTime(2026, 12, 1),
      childId: 'c1',
      category: 'school',
      payerSharePercent: 60,
    );
    expect(
      p,
      '{"amount_minor":5000,"category":"school","child_id":"c1","currency":"USD",'
      '"date":"2026-12-01","payer_share_percent":60}',
    );
  });

  test('optional fields only appear when present', () {
    final p = jsonDecode(
      buildExpensePayload(
        amountMinor: 100,
        currency: 'USD',
        date: DateTime(2026, 1, 5),
        childId: 'c1',
        category: 'other',
        payerSharePercent: 50,
        description: '  Shoes  ',
        receiptHash: 'abc',
      ),
    ) as Map;
    expect(p['description'], 'Shoes');
    expect(p['receipt_sha256'], 'abc');
    expect(p['date'], '2026-01-05');

    final bare = jsonDecode(
      buildExpensePayload(
        amountMinor: 100,
        currency: 'USD',
        date: DateTime(2026, 1, 5),
        childId: 'c1',
        category: 'other',
        payerSharePercent: 50,
        description: '   ',
      ),
    ) as Map;
    expect(bare.containsKey('description'), isFalse);
    expect(bare.containsKey('receipt_sha256'), isFalse);
  });

  test('the fold accepts what the builder produces', () {
    final state = foldLedger([
      _event(
        buildExpensePayload(
          amountMinor: 1999,
          currency: 'GBP',
          date: DateTime(2026, 12, 1),
          childId: 'c1',
          category: ExpenseCategory.medical.wire,
          payerSharePercent: 70,
          description: 'Check-up',
        ),
      ),
    ]);
    expect(state.ignored, isEmpty);
    final v = state.expenses.single.current;
    expect(v.amountMinor, 1999);
    expect(v.currency, 'GBP');
    expect(v.category, 'medical');
    expect(v.description, 'Check-up');
    expect(v.date, DateTime.utc(2026, 12, 1));
    expect(state.expenses.single.otherParentShareMinor, 600);
  });

  test('receipt hash is the SHA-256 of the bytes', () {
    expect(
      receiptSha256(Uint8List.fromList(utf8.encode('abc'))),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  test('Family.shareFor gives each parent their side of the split', () {
    const family = Family(
      id: 'f',
      defaultSplitA: 60,
      children: [],
      members: [
        FamilyMember(userId: 'a', role: ParentRole.parentA),
        FamilyMember(userId: 'b', role: ParentRole.parentB),
      ],
    );
    expect(family.shareFor('a'), 60);
    expect(family.shareFor('b'), 40);
    expect(family.shareFor('stranger'), 50);
  });

  test('unknown category falls back to other', () {
    expect(ExpenseCategory.fromWire('school'), ExpenseCategory.school);
    expect(ExpenseCategory.fromWire('spaceship'), ExpenseCategory.other);
  });

  test('approve and paid payloads are empty; dispute keeps the reason', () {
    expect(buildEmptyPayload(), '{}');
    expect(buildDisputePayload('  too high '), '{"reason":"too high"}');
  });
}
