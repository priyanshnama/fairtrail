import 'package:fairtrail/domain/models/recurring_template.dart';
import 'package:fairtrail/domain/services/recurring_fold.dart';
import 'package:fairtrail/domain/services/recurring_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

RecurringTemplateEntry entry({
  String id = 'e1',
  String templateId = 't1',
  int seq = 1,
  bool ended = false,
  String payerId = 'u1',
  Cadence cadence = Cadence.monthly,
  int day = 10,
  DateTime? start,
  int amount = 5000,
}) => RecurringTemplateEntry(
  id: id,
  templateId: templateId,
  familyId: 'f1',
  seq: seq,
  createdBy: 'u1',
  createdAt: DateTime.utc(2026, 1, seq),
  ended: ended,
  payerId: payerId,
  amountMinor: amount,
  currency: 'USD',
  childId: 'c1',
  category: 'school',
  description: null,
  payerSharePercent: 60,
  cadence: cadence,
  day: day,
  startDate: start ?? d(2026, 1, 1),
);

void main() {
  group('foldTemplates', () {
    test('latest seq wins; replace changes the values', () {
      final list = foldTemplates([
        entry(id: 't1', seq: 1, amount: 5000),
        entry(id: 'e2', seq: 2, amount: 7000),
      ]);
      expect(list, hasLength(1));
      expect(list.single.amountMinor, 7000);
    });
    test('an ending entry ends it, order of input does not matter', () {
      final list = foldTemplates([
        entry(id: 'e2', seq: 2, ended: true),
        entry(id: 't1', seq: 1),
      ]);
      expect(list.single.ended, isTrue);
    });
    test('independent templates, ordered by seq', () {
      final list = foldTemplates([
        entry(id: 'b', templateId: 'b', seq: 3),
        entry(id: 'a', templateId: 'a', seq: 1),
      ]);
      expect(list.map((t) => t.templateId), ['a', 'b']);
    });
  });

  group('dueItems', () {
    final today = d(2026, 12, 10);

    test('due today, upcoming and overdue are classified and sorted', () {
      final items = dueItems(
        templates: [
          entry(templateId: 'today', day: 10, start: d(2026, 12, 1)),
          entry(templateId: 'soon', day: 20, start: d(2026, 12, 1)),
          entry(templateId: 'late', day: 5, start: d(2026, 12, 1)),
        ],
        logged: const {},
        today: today,
      );
      expect(
        [
          for (final i in items)
            '${i.template.templateId}:${i.kind.name}:${dateKey(i.dueDate)}',
        ],
        [
          'late:overdue:2026-12-05',
          'today:dueToday:2026-12-10',
          'soon:upcoming:2026-12-20',
        ],
      );
    });

    test('a logged occurrence is not offered again', () {
      final items = dueItems(
        templates: [entry(day: 5)],
        logged: {
          loggedKey('t1', d(2026, 12, 5)),
          loggedKey('t1', d(2026, 11, 5)),
        },
        today: today,
      );
      expect(items, isEmpty);
    });

    test('missed months stay overdue until logged, within the lookback', () {
      final items = dueItems(
        templates: [entry(day: 5)],
        logged: const {},
        today: today,
      );
      expect(items.map((i) => dateKey(i.dueDate)), [
        '2026-11-05',
        '2026-12-05',
      ]);
      expect(items.every((i) => i.kind == DueKind.overdue), isTrue);
    });

    test('occurrences before the start date never appear', () {
      final items = dueItems(
        templates: [entry(day: 5, start: d(2026, 12, 8))],
        logged: const {},
        today: today,
      );
      expect(items, isEmpty);
    });

    test('ended templates and other payers are skipped', () {
      expect(
        dueItems(
          templates: [entry(ended: true)],
          logged: const {},
          today: today,
        ),
        isEmpty,
      );
      expect(
        dueItems(
          templates: [entry(day: 10, payerId: 'u2')],
          logged: const {},
          today: today,
          payerId: 'u1',
        ),
        isEmpty,
      );
    });

    test('upcoming window is 14 days', () {
      final items = dueItems(
        templates: [
          entry(day: 24, start: d(2026, 12, 1)),
          entry(templateId: 'x', day: 25, start: d(2026, 12, 1)),
        ],
        logged: const {},
        today: today,
      );
      expect(items.map((i) => dateKey(i.dueDate)), ['2026-12-24']);
    });

    test('weekly overdue', () {
      final items = dueItems(
        templates: [entry(cadence: Cadence.weekly, day: DateTime.monday)],
        logged: {loggedKey('t1', d(2026, 12, 7))},
        today: today,
      );
      // Mondays: Dec 7 logged, Dec 14 and Dec 21 upcoming, older ones overdue.
      expect(
        items
            .where((i) => i.kind == DueKind.upcoming)
            .map((i) => dateKey(i.dueDate)),
        ['2026-12-14', '2026-12-21'],
      );
      expect(items.any((i) => dateKey(i.dueDate) == '2026-12-07'), isFalse);
      expect(items.where((i) => i.kind == DueKind.overdue), isNotEmpty);
    });
  });

  group('reminderOccurrences', () {
    test('next 8 unlogged for the payer only, including today', () {
      final r = reminderOccurrences(
        templates: [
          entry(cadence: Cadence.weekly, day: DateTime.thursday),
          entry(templateId: 'other', payerId: 'u2'),
          entry(templateId: 'gone', ended: true),
        ],
        logged: {loggedKey('t1', d(2026, 12, 10))},
        today: d(2026, 12, 10),
        payerId: 'u1',
      );
      expect(r, hasLength(8));
      expect(dateKey(r.first.dueDate), '2026-12-17');
      expect(r.every((i) => i.template.templateId == 't1'), isTrue);
    });
  });
}
