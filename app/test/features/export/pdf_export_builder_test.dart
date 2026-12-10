import 'dart:convert';

import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/hash_chain.dart';
import 'package:fairtrail/domain/events/ledger_event.dart';
import 'package:fairtrail/domain/models/family.dart';
import 'package:fairtrail/domain/services/ledger_fold.dart';
import 'package:fairtrail/features/export/application/export_data.dart';
import 'package:fairtrail/features/export/application/pdf_export_builder.dart';
import 'package:flutter_test/flutter_test.dart';

const _family = Family(
  id: 'fam-1',
  defaultSplitA: 60,
  children: [Child(id: 'c1', name: 'Ava')],
  members: [
    FamilyMember(userId: 'a', role: ParentRole.parentA),
    FamilyMember(userId: 'b', role: ParentRole.parentB),
  ],
);

String _payload(int amount, {String description = 'Winter coat'}) =>
    canonicalJson({
      'amount_minor': amount,
      'currency': 'USD',
      'date': '2026-12-01',
      'child_id': 'c1',
      'category': 'clothing',
      'description': description,
      'payer_share_percent': 60,
    });

/// Builds a valid hash chain from (type, actor, ref, payload) steps.
List<LedgerEvent> _chain(List<(EventType, String, String?, String)> steps) {
  final out = <LedgerEvent>[];
  var prev = genesisHash;
  for (var i = 0; i < steps.length; i++) {
    final (type, actor, ref, payload) = steps[i];
    final draft = LedgerEvent(
      id: 'e${i + 1}',
      familyId: 'fam-1',
      seq: i + 1,
      type: type,
      actorId: actor,
      refEventId: ref,
      createdAt: DateTime.utc(2026, 12, 2, 9, i, 5),
      payload: payload,
      prevHash: prev,
      hash: '',
    );
    final e = LedgerEvent(
      id: draft.id,
      familyId: draft.familyId,
      seq: draft.seq,
      type: type,
      actorId: actor,
      refEventId: ref,
      createdAt: draft.createdAt,
      payload: payload,
      prevHash: prev,
      hash: computeEventHash(draft),
    );
    out.add(e);
    prev = e.hash;
  }
  return out;
}

ExportData _data(List<LedgerEvent> events) => ExportData(
  family: _family,
  events: events,
  state: foldLedger(events),
  verification: verifyChain(events),
  exportedAt: DateTime.utc(2026, 12, 10, 12, 30),
);

Future<String> _text(ExportData d) async {
  final bytes = await buildExportPdf(d, compress: false);
  // The PDF writer places each word separately: `[(word)]TJ`. Join them back.
  final raw = latin1.decode(bytes);
  return RegExp(r'\[\((.*?)\)\]TJ')
      .allMatches(raw)
      .map((m) => m.group(1)!)
      .join(' ');
}

void main() {
  final events = _chain([
    (EventType.expenseCreated, 'a', null, _payload(10000)),
    (EventType.expenseCorrected, 'a', 'e1', _payload(12000)),
    (EventType.disputed, 'b', 'e1', canonicalJson({'reason': 'Too high'})),
  ]);

  test('produces a valid PDF', () async {
    final bytes = await buildExportPdf(_data(events));
    expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
    expect(latin1.decode(bytes.sublist(bytes.length - 8)), contains('%%EOF'));
  });

  test('contains disclaimer and no legal-weight claims', () async {
    final text = await _text(_data(events));
    expect(text, contains('not legal advice'));
    final lower = text.toLowerCase();
    expect(lower, isNot(contains('court-approved')));
    expect(lower, isNot(contains('admissible')));
  });

  test('shows children, figures, history and integrity result', () async {
    final text = await _text(_data(events));
    expect(text, contains('Ava'));
    expect(text, contains('120.00 USD')); // current (corrected) amount
    expect(text, contains('100.00 USD')); // original amount in history
    expect(text, contains('Disputed'));
    expect(text, contains('Too high'));
    expect(text, contains('2026-12-02 09:00:05 UTC'));
    expect(text, contains('chain verified'));
    expect(text, contains(events.last.hash));
  });

  test('prints a custom category label', () async {
    final custom = _chain([
      (
        EventType.expenseCreated,
        'a',
        null,
        canonicalJson({
          'amount_minor': 5000,
          'currency': 'USD',
          'date': '2026-12-01',
          'child_id': 'c1',
          'category': 'custom:swim-club',
          'category_label': 'Swim Club',
          'payer_share_percent': 60,
        }),
      ),
    ]);
    final text = await _text(_data(custom));
    expect(text, contains('Swim'));
    expect(text, contains('Club'));
  });

  test('reports a broken chain', () async {
    final tampered = [
      events[0],
      LedgerEvent(
        id: events[1].id,
        familyId: events[1].familyId,
        seq: events[1].seq,
        type: events[1].type,
        actorId: events[1].actorId,
        refEventId: events[1].refEventId,
        createdAt: events[1].createdAt,
        payload: _payload(99999),
        prevHash: events[1].prevHash,
        hash: events[1].hash,
      ),
      events[2],
    ];
    final text = await _text(_data(tampered));
    expect(text, contains('chain check FAILED at entry #2'));
  });

  test('handles an empty ledger', () async {
    final text = await _text(_data(const []));
    expect(text, contains('No expenses have been logged'));
    expect(text, contains('chain verified'));
  });

  test('formatAmount groups thousands and uses the currency code', () {
    expect(formatAmount(120050, 'INR'), '1,200.50 INR');
  });
}
