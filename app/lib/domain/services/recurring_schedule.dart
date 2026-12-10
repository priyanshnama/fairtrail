import '../models/recurring_template.dart';
import 'recurrence.dart';

/// How far back an unlogged occurrence still counts as overdue.
const overdueLookbackDays = 60;

/// How far ahead an occurrence counts as upcoming.
const upcomingWindowDays = 14;

enum DueKind { overdue, dueToday, upcoming }

class DueItem {
  const DueItem({
    required this.template,
    required this.dueDate,
    required this.kind,
  });
  final RecurringTemplate template;
  final DateTime dueDate;
  final DueKind kind;
}

String dateKey(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';
}

/// Key for an occurrence already logged, so it is not offered again.
String loggedKey(String templateId, DateTime due) =>
    '$templateId@${dateKey(calendarDate(due))}';

/// Due items for [templates] (active ones only), given the occurrences that
/// have already been logged ([logged], from [loggedKey]) and today's date.
/// Overdue first (oldest first), then today, then upcoming, soonest first.
List<DueItem> dueItems({
  required Iterable<RecurringTemplate> templates,
  required Set<String> logged,
  required DateTime today,
  String? payerId,
}) {
  final t0 = calendarDate(today);
  final items = <DueItem>[];
  for (final t in templates) {
    if (t.ended) continue;
    if (payerId != null && t.payerId != payerId) continue;
    final rule = RecurrenceRule(
      cadence: t.cadence,
      day: t.day,
      startDate: t.startDate,
    );
    final occ = rule.occurrencesBetween(
      t0.subtract(const Duration(days: overdueLookbackDays)),
      t0.add(const Duration(days: upcomingWindowDays)),
    );
    for (final d in occ) {
      if (logged.contains(loggedKey(t.templateId, d))) continue;
      final kind = d.isBefore(t0)
          ? DueKind.overdue
          : d.isAfter(t0)
          ? DueKind.upcoming
          : DueKind.dueToday;
      items.add(DueItem(template: t, dueDate: d, kind: kind));
    }
  }
  items.sort((a, b) => a.dueDate.compareTo(b.dueDate));
  return items;
}

/// Future occurrences to remind about: for each active template of [payerId],
/// the next [perTemplate] occurrences on or after [today] not yet logged.
List<DueItem> reminderOccurrences({
  required Iterable<RecurringTemplate> templates,
  required Set<String> logged,
  required DateTime today,
  required String payerId,
  int perTemplate = 8,
}) {
  final t0 = calendarDate(today);
  final out = <DueItem>[];
  for (final t in templates) {
    if (t.ended || t.payerId != payerId) continue;
    final rule = RecurrenceRule(
      cadence: t.cadence,
      day: t.day,
      startDate: t.startDate,
    );
    var count = 0;
    // 12 months covers 8 monthly occurrences; weekly needs only 8 weeks.
    for (final d in rule.occurrencesBetween(
      t0,
      t0.add(const Duration(days: 400)),
    )) {
      if (logged.contains(loggedKey(t.templateId, d))) continue;
      out.add(
        DueItem(
          template: t,
          dueDate: d,
          kind: d == t0 ? DueKind.dueToday : DueKind.upcoming,
        ),
      );
      if (++count >= perTemplate) break;
    }
  }
  return out;
}
