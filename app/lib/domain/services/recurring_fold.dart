import '../models/recurring_template.dart';

/// Folds append-only template entries into each template's current state: the
/// entry with the highest seq per template. Ended templates are kept (with
/// `ended` true) so callers can show them as ended.
///
/// Entries of different families are not mixed by the caller; seq is only
/// ordered within a family.
List<RecurringTemplate> foldTemplates(
  Iterable<RecurringTemplateEntry> entries,
) {
  final latest = <String, RecurringTemplateEntry>{};
  for (final e in entries) {
    final cur = latest[e.templateId];
    if (cur == null || e.seq > cur.seq) latest[e.templateId] = e;
  }
  final list = latest.values.toList()..sort((a, b) => a.seq.compareTo(b.seq));
  return list;
}
