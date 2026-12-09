import 'dart:convert';

import 'event_type.dart';

/// One immutable entry from the ledger, exactly as stored by the server.
///
/// [payload] is the canonical JSON text that was hashed. Decode it with
/// [payloadMap] when reading values.
class LedgerEvent {
  const LedgerEvent({
    required this.id,
    required this.familyId,
    required this.seq,
    required this.type,
    required this.actorId,
    required this.refEventId,
    required this.createdAt,
    required this.payload,
    required this.prevHash,
    required this.hash,
    this.receiptPath,
  });

  final String id;
  final String familyId;
  final int seq;
  final EventType type;
  final String actorId;

  /// For everything except `expense_created`: the id of the expense this
  /// event is about (the id of its `expense_created` event).
  final String? refEventId;

  /// Server time, UTC.
  final DateTime createdAt;

  final String payload;
  final String prevHash;
  final String hash;
  final String? receiptPath;

  Map<String, dynamic> get payloadMap =>
      jsonDecode(payload) as Map<String, dynamic>;

  /// The expense this event belongs to.
  String get expenseId => refEventId ?? id;
}
