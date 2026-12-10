import 'package:fairtrail/domain/models/recurring_template.dart';
import 'package:fairtrail/domain/services/recurrence.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

RecurrenceRule monthly(int day, DateTime start) =>
    RecurrenceRule(cadence: Cadence.monthly, day: day, startDate: start);
RecurrenceRule weekly(int day, DateTime start) =>
    RecurrenceRule(cadence: Cadence.weekly, day: day, startDate: start);

void main() {
  group('calendar helpers', () {
    test('leap years', () {
      expect(isLeapYear(2024), isTrue);
      expect(isLeapYear(2100), isFalse);
      expect(isLeapYear(2000), isTrue);
      expect(isLeapYear(2026), isFalse);
    });
    test('days in month', () {
      expect(daysInMonth(2024, 2), 29);
      expect(daysInMonth(2026, 2), 28);
      expect(daysInMonth(2026, 4), 30);
      expect(daysInMonth(2026, 12), 31);
    });
    test('calendarDate drops time of day', () {
      expect(calendarDate(DateTime(2026, 12, 10, 23, 59)), d(2026, 12, 10));
    });
  });

  group('monthly', () {
    test('day 31 clamps to month end without drifting', () {
      final r = monthly(31, d(2026, 1, 1));
      expect(r.occurrencesBetween(d(2026, 1, 1), d(2026, 6, 30)), [
        d(2026, 1, 31),
        d(2026, 2, 28),
        d(2026, 3, 31),
        d(2026, 4, 30),
        d(2026, 5, 31),
        d(2026, 6, 30),
      ]);
    });
    test('leap year February', () {
      final r = monthly(30, d(2024, 1, 1));
      expect(r.occurrencesBetween(d(2024, 2, 1), d(2024, 2, 29)), [
        d(2024, 2, 29),
      ]);
      expect(
        monthly(
          29,
          d(2026, 1, 1),
        ).occurrencesBetween(d(2026, 2, 1), d(2026, 2, 28)),
        [d(2026, 2, 28)],
      );
      // Day 29 in a leap February is the 29th itself.
      expect(
        monthly(
          29,
          d(2028, 1, 1),
        ).occurrencesBetween(d(2028, 2, 1), d(2028, 2, 29)),
        [d(2028, 2, 29)],
      );
    });
    test('crosses the year boundary', () {
      final r = monthly(15, d(2026, 11, 20));
      expect(r.occurrencesBetween(d(2026, 11, 1), d(2027, 2, 28)), [
        d(2026, 12, 15),
        d(2027, 1, 15),
        d(2027, 2, 15),
      ]);
    });
    test('start date on the due day is included, day after is not', () {
      expect(
        monthly(
          10,
          d(2026, 12, 10),
        ).occurrencesBetween(d(2026, 12, 1), d(2026, 12, 31)),
        [d(2026, 12, 10)],
      );
      expect(
        monthly(
          10,
          d(2026, 12, 11),
        ).occurrencesBetween(d(2026, 12, 1), d(2026, 12, 31)),
        isEmpty,
      );
    });
    test('range edges are inclusive', () {
      final r = monthly(10, d(2026, 1, 1));
      expect(r.occurrencesBetween(d(2026, 3, 10), d(2026, 3, 10)), [
        d(2026, 3, 10),
      ]);
      expect(r.occurrencesBetween(d(2026, 3, 11), d(2026, 4, 9)), isEmpty);
    });
    test('empty and reversed ranges', () {
      final r = monthly(10, d(2026, 1, 1));
      expect(r.occurrencesBetween(d(2026, 5, 1), d(2026, 4, 1)), isEmpty);
    });
    test('time of day in inputs is ignored', () {
      final r = monthly(10, DateTime(2026, 1, 1, 18));
      expect(
        r.occurrencesBetween(
          DateTime(2026, 3, 10, 23),
          DateTime(2026, 3, 10, 1),
        ),
        [d(2026, 3, 10)],
      );
    });
  });

  group('weekly', () {
    test('every Friday', () {
      // 2026-12-10 is a Thursday.
      final r = weekly(DateTime.friday, d(2026, 12, 10));
      expect(r.occurrencesBetween(d(2026, 12, 10), d(2027, 1, 8)), [
        d(2026, 12, 11),
        d(2026, 12, 18),
        d(2026, 12, 25),
        d(2027, 1, 1),
        d(2027, 1, 8),
      ]);
    });
    test('start on the matching weekday counts', () {
      final r = weekly(DateTime.thursday, d(2026, 12, 10));
      expect(r.occurrencesBetween(d(2026, 12, 1), d(2026, 12, 17)), [
        d(2026, 12, 10),
        d(2026, 12, 17),
      ]);
    });
    test('Sunday and Monday ends of the week', () {
      expect(
        weekly(
          DateTime.sunday,
          d(2026, 12, 7),
        ).occurrencesBetween(d(2026, 12, 7), d(2026, 12, 14)),
        [d(2026, 12, 13)],
      );
      expect(
        weekly(
          DateTime.monday,
          d(2026, 12, 7),
        ).occurrencesBetween(d(2026, 12, 7), d(2026, 12, 14)),
        [d(2026, 12, 7), d(2026, 12, 14)],
      );
    });
    test('spans a leap day', () {
      final r = weekly(DateTime.thursday, d(2028, 2, 1));
      expect(r.occurrencesBetween(d(2028, 2, 20), d(2028, 3, 10)), [
        d(2028, 2, 24),
        d(2028, 3, 2),
        d(2028, 3, 9),
      ]);
    });
  });

  group('next and last', () {
    test('nextOnOrAfter', () {
      final r = monthly(15, d(2026, 1, 1));
      expect(r.nextOnOrAfter(d(2026, 12, 15)), d(2026, 12, 15));
      expect(r.nextOnOrAfter(d(2026, 12, 16)), d(2027, 1, 15));
      expect(
        weekly(DateTime.monday, d(2026, 1, 1)).nextOnOrAfter(d(2026, 12, 10)),
        d(2026, 12, 14),
      );
    });
    test('nextOnOrAfter before the start gives the first occurrence', () {
      expect(
        monthly(15, d(2026, 6, 1)).nextOnOrAfter(d(2026, 1, 1)),
        d(2026, 6, 15),
      );
    });
    test('lastOnOrBefore', () {
      final r = monthly(31, d(2026, 1, 1));
      expect(r.lastOnOrBefore(d(2026, 3, 30)), d(2026, 2, 28));
      expect(r.lastOnOrBefore(d(2026, 3, 31)), d(2026, 3, 31));
      expect(r.lastOnOrBefore(d(2025, 12, 31)), isNull);
    });
  });

  test('rejects an out-of-range day', () {
    expect(() => weekly(0, d(2026, 1, 1)), throwsArgumentError);
    expect(() => weekly(8, d(2026, 1, 1)), throwsArgumentError);
    expect(() => monthly(32, d(2026, 1, 1)), throwsArgumentError);
    expect(() => monthly(0, d(2026, 1, 1)), throwsArgumentError);
  });
}
