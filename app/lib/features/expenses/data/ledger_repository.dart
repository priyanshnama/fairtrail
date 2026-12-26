import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../domain/events/event_type.dart';
import '../../../domain/events/ledger_event.dart';
import 'receipt_image.dart';

/// Reads and appends to a family's ledger. There is deliberately no update or
/// delete here: the ledger is append-only.
abstract class LedgerRepository {
  /// Every event in the family's ledger, oldest first.
  Future<List<LedgerEvent>> fetchEvents(String familyId);

  /// Appends an `expense_created` event. If [receipt] is given it is uploaded
  /// first and linked to the event. [payload] is the canonical JSON text.
  Future<void> addExpense({
    required String familyId,
    required String actorId,
    required String payload,
    ReceiptImage? receipt,
  });

  /// Appends any event. [refEventId] is the expense id for everything except
  /// `expense_created`. If [receipt] is given it is uploaded first and linked.
  Future<void> appendEvent({
    required String familyId,
    required String actorId,
    required EventType type,
    required String? refEventId,
    required String payload,
    ReceiptImage? receipt,
  });

  /// A short-lived link to view a stored receipt.
  Future<String> receiptUrl(String path);
}

class SupabaseLedgerRepository implements LedgerRepository {
  SupabaseLedgerRepository(this._client);

  final SupabaseClient _client;
  static const _bucket = 'receipts';

  @override
  Future<List<LedgerEvent>> fetchEvents(String familyId) async {
    final rows = await _client
        .from('events')
        .select()
        .eq('family_id', familyId)
        // Oldest first. The client library's default is newest first.
        .order('seq', ascending: true);
    return [for (final r in rows) _fromRow(r)];
  }

  @override
  Future<void> addExpense({
    required String familyId,
    required String actorId,
    required String payload,
    ReceiptImage? receipt,
  }) => appendEvent(
    familyId: familyId,
    actorId: actorId,
    type: EventType.expenseCreated,
    refEventId: null,
    payload: payload,
    receipt: receipt,
  );

  @override
  Future<void> appendEvent({
    required String familyId,
    required String actorId,
    required EventType type,
    required String? refEventId,
    required String payload,
    ReceiptImage? receipt,
  }) async {
    String? path;
    if (receipt != null) {
      // Upload first so the event never points at a missing file. The bucket
      // is insert-only, so a failed event insert leaves an unused file behind.
      path = '$familyId/${const Uuid().v4()}.${receipt.extension}';
      await _client.storage
          .from(_bucket)
          .uploadBinary(
            path,
            receipt.bytes,
            fileOptions: FileOptions(contentType: receipt.contentType),
          );
    }
    await _client.from('events').insert({
      'family_id': familyId,
      'type': type.wire,
      'actor_id': actorId,
      'ref_event_id': ?refEventId,
      'payload': payload,
      'receipt_path': ?path,
    });
  }

  @override
  Future<String> receiptUrl(String path) =>
      _client.storage.from(_bucket).createSignedUrl(path, 3600);

  LedgerEvent _fromRow(Map<String, dynamic> r) => LedgerEvent(
    id: r['id'] as String,
    familyId: r['family_id'] as String,
    seq: (r['seq'] as num).toInt(),
    type: EventType.fromWire(r['type'] as String),
    actorId: r['actor_id'] as String,
    refEventId: r['ref_event_id'] as String?,
    createdAt: DateTime.parse(r['created_at'] as String).toUtc(),
    payload: r['payload'] as String,
    prevHash: r['prev_hash'] as String,
    hash: r['hash'] as String,
    receiptPath: r['receipt_path'] as String?,
  );
}
