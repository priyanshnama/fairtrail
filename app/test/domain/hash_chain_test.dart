import 'dart:convert';
import 'dart:io';

import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/hash_chain.dart';
import 'package:fairtrail/domain/events/ledger_event.dart';
import 'package:flutter_test/flutter_test.dart';

// Real rows produced by the Postgres trigger (supabase/tests/10_ledger_integrity.sql).
LedgerEvent _created() => LedgerEvent(
  id: 'c23334fb-3e10-4276-87f9-63c3725b54cf',
  familyId: '76cecc8a-0129-4851-8a9b-c6c5e38cc38d',
  seq: 1,
  type: EventType.expenseCreated,
  actorId: '11111111-1111-1111-1111-111111111111',
  refEventId: null,
  createdAt: DateTime.fromMicrosecondsSinceEpoch(1796836912476262, isUtc: true),
  payload: '{"amount_minor":5000,"category":"school","child_id":"c","currency":"USD","date":"2026-12-01","payer_share_percent":60}',
  prevHash: genesisHash,
  hash: 'fe76c67f5bd82d36652ea20c598f13ec47017a15d64c4e4573a8e369e5c917ad',
);

LedgerEvent _approved() => LedgerEvent(
  id: '404d7f81-c6c0-40bc-bb4a-8b61bf0fc9ac',
  familyId: '76cecc8a-0129-4851-8a9b-c6c5e38cc38d',
  seq: 2,
  type: EventType.approved,
  actorId: '22222222-2222-2222-2222-222222222222',
  refEventId: 'c23334fb-3e10-4276-87f9-63c3725b54cf',
  createdAt: DateTime.fromMicrosecondsSinceEpoch(1796836912478088, isUtc: true),
  payload: '{}',
  prevHash: 'fe76c67f5bd82d36652ea20c598f13ec47017a15d64c4e4573a8e369e5c917ad',
  hash: '165e50e0896bd78efdf1fea5a855f0b66284f179b67fb782ba4dd86688fc08f8',
);

LedgerEvent _copy(
  LedgerEvent e, {
  int? seq,
  String? prevHash,
  String? hash,
  String? payload,
}) => LedgerEvent(
  id: e.id,
  familyId: e.familyId,
  seq: seq ?? e.seq,
  type: e.type,
  actorId: e.actorId,
  refEventId: e.refEventId,
  createdAt: e.createdAt,
  payload: payload ?? e.payload,
  prevHash: prevHash ?? e.prevHash,
  hash: hash ?? e.hash,
);

void main() {
  test('hash recipe matches the shared vector used by the verify page', () {
    // landing/verify/recompute.js is the third copy of the recipe; this file
    // pins all three. Each input line is the exact text that is hashed.
    final vector = jsonDecode(
      File('../landing/verify/vector.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final events = (vector['events'] as List).cast<Map<String, dynamic>>();
    final built = [_created(), _approved()];
    for (var i = 0; i < events.length; i++) {
      final e = built[i];
      final input = [
        e.prevHash,
        e.seq,
        e.id,
        e.familyId,
        e.type.wire,
        e.actorId,
        e.refEventId ?? '',
        e.createdAt.toUtc().microsecondsSinceEpoch,
        e.payload,
      ].join('|');
      expect(input, events[i]['input']);
      expect(computeEventHash(e), events[i]['hash']);
    }
  });

  group('computeEventHash', () {
    test('matches the hashes Postgres produced', () {
      expect(computeEventHash(_created()), _created().hash);
      expect(computeEventHash(_approved()), _approved().hash);
    });

    test('changes if any content changes', () {
      final tampered = _copy(
        _created(),
        payload: _created().payload.replaceAll('5000', '1'),
      );
      expect(computeEventHash(tampered), isNot(_created().hash));
    });
  });

  group('canonicalJson', () {
    test('sorts keys and is compact', () {
      expect(
        canonicalJson({
          'b': 1,
          'a': {'d': 2, 'c': 3},
        }),
        '{"a":{"c":3,"d":2},"b":1}',
      );
    });

    test('same data in any key order gives the same text', () {
      expect(canonicalJson({'x': 1, 'y': 2}), canonicalJson({'y': 2, 'x': 1}));
    });

    test('reproduces the stored payload text', () {
      final e = _created();
      expect(canonicalJson(e.payloadMap), e.payload);
    });
  });

  group('verifyChain', () {
    test('empty ledger is valid with genesis head', () {
      final r = verifyChain([]);
      expect(r.isValid, isTrue);
      expect(r.headHash, genesisHash);
    });

    test('valid chain returns the last hash as head', () {
      final r = verifyChain([_approved(), _created()]); // order independent
      expect(r.isValid, isTrue);
      expect(r.headHash, _approved().hash);
    });

    test('detects edited payload', () {
      final r = verifyChain([
        _copy(_created(), payload: _created().payload.replaceAll('5000', '1')),
        _approved(),
      ]);
      expect(r.isValid, isFalse);
      expect(r.brokenAtSeq, 1);
    });

    test('detects a removed event (gap)', () {
      final r = verifyChain([_approved()]);
      expect(r.isValid, isFalse);
      expect(r.brokenAtSeq, 2);
    });

    test('detects a broken link', () {
      final r = verifyChain([
        _created(),
        _copy(_approved(), prevHash: genesisHash),
      ]);
      expect(r.isValid, isFalse);
      expect(r.brokenAtSeq, 2);
    });
  });
}
