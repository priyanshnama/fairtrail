import 'dart:convert';

import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/expense_payload.dart';
import 'package:fairtrail/domain/events/ledger_event.dart';
import 'package:fairtrail/domain/services/ledger_fold.dart';
import 'package:flutter_test/flutter_test.dart';

LedgerEvent ev(int n, EventType t, String payload, {String? ref}) =>
    LedgerEvent(
      id: 'e$n',
      familyId: 'f',
      seq: n,
      type: t,
      actorId: 'u1',
      refEventId: ref,
      createdAt: DateTime.utc(2026, 12, 10, 8, n),
      payload: payload,
      prevHash: '0' * 64,
      hash: 'h$n',
    );

String payload({String? tid, DateTime? due}) => buildExpensePayload(
  amountMinor: 100,
  currency: 'USD',
  date: DateTime(2026, 12, 5),
  childId: 'c',
  category: 'school',
  payerSharePercent: 50,
  recurringTemplateId: tid,
  recurringDueDate: due,
);

void main() {
  test('payload without recurring fields is unchanged', () {
    final p = jsonDecode(payload()) as Map<String, dynamic>;
    expect(p.containsKey('recurring_template_id'), isFalse);
    expect(p.containsKey('recurring_due_date'), isFalse);
  });

  test('payload carries template id and due date', () {
    final p = jsonDecode(
      payload(tid: 't1', due: DateTime.utc(2026, 12, 5)),
    ) as Map<String, dynamic>;
    expect(p['recurring_template_id'], 't1');
    expect(p['recurring_due_date'], '2026-12-05');
  });

  test(
    'fold exposes the recurring tag, and a correction keeps the original tag',
    () {
      final state = foldLedger([
        ev(
          1,
          EventType.expenseCreated,
          payload(tid: 't1', due: DateTime.utc(2026, 12, 5)),
        ),
        ev(2, EventType.expenseCorrected, payload(), ref: 'e1'),
      ]);
      final e = state.expenses.single;
      expect(e.original.recurringTemplateId, 't1');
      expect(e.original.recurringDueDate, DateTime.utc(2026, 12, 5));
      expect(e.current.recurringTemplateId, isNull);
      expect(e.versions.any((v) => v.recurringTemplateId == 't1'), isTrue);
    },
  );

  test('a tag with an unreadable date is ignored, the expense stays valid', () {
    final bad = jsonEncode({
      ...jsonDecode(payload()) as Map<String, dynamic>,
      'recurring_template_id': 't1',
      'recurring_due_date': 'nope',
    });
    final state = foldLedger([ev(1, EventType.expenseCreated, bad)]);
    expect(state.expenses.single.current.recurringTemplateId, isNull);
  });
}
