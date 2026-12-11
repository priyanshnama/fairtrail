import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'ledger_event.dart';

/// Hash of the first event in every family's chain: 64 zeros.
final String genesisHash = '0' * 64;

/// Serialises [value] to compact JSON with object keys sorted, so the same
/// data always produces the same text. The client sends this text as the event
/// payload and the server stores and hashes it verbatim.
String canonicalJson(Object? value) => jsonEncode(_sorted(value));

Object? _sorted(Object? v) {
  if (v is Map) {
    final keys = v.keys.map((k) => k.toString()).toList()..sort();
    return {for (final k in keys) k: _sorted(v[k])};
  }
  if (v is List) return v.map(_sorted).toList();
  return v;
}

/// Computes an event hash. Must match the Postgres trigger in
/// supabase/migrations/20261209000002_events_ledger.sql:
///
///   sha256(prev_hash|seq|id|family_id|type|actor_id|ref_event_id|
///          created_at_epoch_micros|payload)
String computeEventHash(LedgerEvent e) =>
    sha256.convert(utf8.encode(eventHashInput(e))).toString();

/// The exact text that is hashed for [e]. Printed in the signed export's
/// verification appendix so anyone can recompute the chain.
String eventHashInput(LedgerEvent e) => [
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

/// Result of checking a family's chain.
class ChainVerification {
  const ChainVerification.valid(this.headHash)
    : brokenAtSeq = null,
      reason = null;
  const ChainVerification.broken(this.brokenAtSeq, this.reason)
    : headHash = null;

  /// Hash of the last event; print it on exports as an integrity reference.
  final String? headHash;
  final int? brokenAtSeq;
  final String? reason;

  bool get isValid => brokenAtSeq == null;
}

/// Verifies one family's events: sequence numbers are 1..n with no gaps, every
/// `prevHash` equals the previous event's hash, and every stored hash matches a
/// fresh computation. An empty ledger is valid with the genesis hash as head.
ChainVerification verifyChain(Iterable<LedgerEvent> events) {
  final sorted = events.toList()..sort((a, b) => a.seq.compareTo(b.seq));
  var expectedSeq = 1;
  var previous = genesisHash;

  for (final e in sorted) {
    if (e.seq != expectedSeq) {
      return ChainVerification.broken(
        e.seq,
        'expected sequence $expectedSeq but found ${e.seq}',
      );
    }
    if (e.prevHash != previous) {
      return ChainVerification.broken(e.seq, 'prev_hash does not match');
    }
    if (computeEventHash(e) != e.hash) {
      return ChainVerification.broken(e.seq, 'hash does not match contents');
    }
    previous = e.hash;
    expectedSeq++;
  }
  return ChainVerification.valid(previous);
}
