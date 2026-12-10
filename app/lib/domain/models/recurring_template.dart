enum Cadence {
  weekly('weekly'),
  monthly('monthly');

  const Cadence(this.wire);
  final String wire;

  static Cadence fromWire(String v) =>
      Cadence.values.firstWhere((c) => c.wire == v);
}

/// One append-only entry of a recurring template. A template is a series of
/// entries sharing [templateId]; the entry with the highest [seq] is current.
class RecurringTemplateEntry {
  const RecurringTemplateEntry({
    required this.id,
    required this.templateId,
    required this.familyId,
    required this.seq,
    required this.createdBy,
    required this.createdAt,
    required this.ended,
    required this.payerId,
    required this.amountMinor,
    required this.currency,
    required this.childId,
    required this.category,
    required this.description,
    required this.payerSharePercent,
    required this.cadence,
    required this.day,
    required this.startDate,
  });

  final String id;
  final String templateId;
  final String familyId;

  /// Server-assigned order within the family.
  final int seq;
  final String createdBy;
  final DateTime createdAt;
  final bool ended;
  final String payerId;
  final int amountMinor;
  final String currency;
  final String childId;
  final String category;
  final String? description;

  /// Percent of the amount the payer bears.
  final int payerSharePercent;
  final Cadence cadence;

  /// Weekly: ISO weekday 1 (Mon) to 7 (Sun). Monthly: 1 to 31.
  final int day;

  /// Calendar date (UTC midnight) before which no occurrence is due.
  final DateTime startDate;
}

/// A template as it currently stands (its latest entry).
typedef RecurringTemplate = RecurringTemplateEntry;
