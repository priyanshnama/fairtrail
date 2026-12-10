import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../domain/models/recurring_template.dart';

/// Reads and appends recurring template entries. Append-only: there is no
/// update or delete. Replacing or ending a template appends an entry with the
/// same [RecurringTemplateEntry.templateId].
abstract class RecurringRepository {
  /// Every entry of the family's templates, oldest first.
  Future<List<RecurringTemplateEntry>> fetchEntries(String familyId);

  /// Appends an entry. For a brand-new template pass `id == templateId`.
  Future<void> append({
    required String id,
    required String templateId,
    required String familyId,
    required String createdBy,
    required bool ended,
    required String payerId,
    required int amountMinor,
    required String currency,
    required String childId,
    required String category,
    required String? description,
    required int payerSharePercent,
    required Cadence cadence,
    required int day,
    required DateTime startDate,
  });
}

class SupabaseRecurringRepository implements RecurringRepository {
  SupabaseRecurringRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<RecurringTemplateEntry>> fetchEntries(String familyId) async {
    final rows = await _client
        .from('recurring_templates')
        .select()
        .eq('family_id', familyId)
        .order('seq');
    return [for (final r in rows) _fromRow(r)];
  }

  @override
  Future<void> append({
    required String id,
    required String templateId,
    required String familyId,
    required String createdBy,
    required bool ended,
    required String payerId,
    required int amountMinor,
    required String currency,
    required String childId,
    required String category,
    required String? description,
    required int payerSharePercent,
    required Cadence cadence,
    required int day,
    required DateTime startDate,
  }) async {
    String two(int n) => n.toString().padLeft(2, '0');
    await _client.from('recurring_templates').insert({
      'id': id,
      'template_id': templateId,
      'family_id': familyId,
      'created_by': createdBy,
      'ended': ended,
      'payer_id': payerId,
      'amount_minor': amountMinor,
      'currency': currency,
      'child_id': childId,
      'category': category,
      'description': ?description,
      'payer_share_percent': payerSharePercent,
      'cadence': cadence.wire,
      'day': day,
      'start_date':
          '${startDate.year}-${two(startDate.month)}-${two(startDate.day)}',
    });
  }

  RecurringTemplateEntry _fromRow(Map<String, dynamic> r) {
    final start = DateTime.parse(r['start_date'] as String);
    return RecurringTemplateEntry(
      id: r['id'] as String,
      templateId: r['template_id'] as String,
      familyId: r['family_id'] as String,
      seq: (r['seq'] as num).toInt(),
      createdBy: r['created_by'] as String,
      createdAt: DateTime.parse(r['created_at'] as String).toUtc(),
      ended: r['ended'] as bool,
      payerId: r['payer_id'] as String,
      amountMinor: (r['amount_minor'] as num).toInt(),
      currency: r['currency'] as String,
      childId: r['child_id'] as String,
      category: r['category'] as String,
      description: r['description'] as String?,
      payerSharePercent: (r['payer_share_percent'] as num).toInt(),
      cadence: Cadence.fromWire(r['cadence'] as String),
      day: (r['day'] as num).toInt(),
      startDate: DateTime.utc(start.year, start.month, start.day),
    );
  }
}
