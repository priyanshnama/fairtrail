import '../models/recurring_template.dart';

/// Due-date maths for recurring expenses. Pure calendar arithmetic.
///
/// Time zones are deliberately out of scope: every date is a calendar date
/// held as a UTC-midnight [DateTime] (see [calendarDate]), and "today" is the
/// device's local calendar date supplied by the caller. A monthly day beyond
/// the month's length uses the month's last day, without drifting: day 31 gives
/// Jan 31, Feb 28 (29 in a leap year), Mar 31.

/// The calendar date of [d] as UTC midnight, ignoring its time of day.
DateTime calendarDate(DateTime d) => DateTime.utc(d.year, d.month, d.day);

bool isLeapYear(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

int daysInMonth(int year, int month) => switch (month) {
  2 => isLeapYear(year) ? 29 : 28,
  4 || 6 || 9 || 11 => 30,
  _ => 31,
};

class RecurrenceRule {
  RecurrenceRule({
    required this.cadence,
    required this.day,
    required DateTime startDate,
  }) : startDate = calendarDate(startDate) {
    final ok = cadence == Cadence.weekly
        ? day >= 1 && day <= 7
        : day >= 1 && day <= 31;
    if (!ok) throw ArgumentError.value(day, 'day', 'out of range for $cadence');
  }

  final Cadence cadence;
  final int day;
  final DateTime startDate;

  /// Occurrences on or after [from] and on or before [to], oldest first.
  /// Occurrences before [startDate] never exist.
  List<DateTime> occurrencesBetween(DateTime from, DateTime to) {
    final lo = _max(calendarDate(from), startDate);
    final hi = calendarDate(to);
    if (hi.isBefore(lo)) return const [];
    final out = <DateTime>[];
    switch (cadence) {
      case Cadence.weekly:
        var d = lo.add(Duration(days: (day - lo.weekday) % 7));
        // add(Duration) is exact in UTC, so there is no DST drift.
        while (!d.isAfter(hi)) {
          out.add(d);
          d = d.add(const Duration(days: 7));
        }
      case Cadence.monthly:
        var y = lo.year;
        var m = lo.month;
        while (true) {
          final d = _monthly(y, m);
          if (d.isAfter(hi)) break;
          if (!d.isBefore(lo)) out.add(d);
          m++;
          if (m > 12) {
            m = 1;
            y++;
          }
        }
    }
    return out;
  }

  /// First occurrence on or after [date] (and on or after the start date).
  /// Rules are endless, so there always is one.
  DateTime nextOnOrAfter(DateTime date) {
    final from = _max(calendarDate(date), startDate);
    // A monthly rule has an occurrence within 31 days, a weekly within 7.
    return occurrencesBetween(from, from.add(const Duration(days: 62))).first;
  }

  /// Last occurrence on or before [date], or null if none yet.
  DateTime? lastOnOrBefore(DateTime date) {
    final to = calendarDate(date);
    if (to.isBefore(startDate)) return null;
    final list = occurrencesBetween(to.subtract(const Duration(days: 62)), to);
    return list.isEmpty ? null : list.last;
  }

  DateTime _monthly(int y, int m) {
    final d = day > daysInMonth(y, m) ? daysInMonth(y, m) : day;
    return DateTime.utc(y, m, d);
  }
}

DateTime _max(DateTime a, DateTime b) => a.isAfter(b) ? a : b;
