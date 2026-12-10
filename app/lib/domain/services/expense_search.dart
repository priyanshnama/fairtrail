import '../models/expense.dart';
import '../models/expense_category.dart';
import 'money.dart';

/// Structured filters for [searchExpenses]. They apply to an expense's
/// current values and status; only free text reaches into earlier versions.
class ExpenseFilter {
  const ExpenseFilter({
    this.query = '',
    this.childId,
    this.category,
    this.statuses = const {},
    this.from,
    this.to,
    this.payerId,
    this.notPayerId,
  });

  /// Free text. Whitespace-separated words must all match.
  final String query;
  final String? childId;

  /// Category wire value.
  final String? category;

  /// Empty means any status.
  final Set<ExpenseStatus> statuses;

  /// Inclusive calendar-date bounds.
  final DateTime? from;
  final DateTime? to;

  /// User id of the parent who logged (paid) the expense.
  final String? payerId;

  /// Excludes expenses logged by this user ("paid by the other parent").
  final String? notPayerId;

  bool get isEmpty =>
      query.trim().isEmpty &&
      childId == null &&
      category == null &&
      statuses.isEmpty &&
      from == null &&
      to == null &&
      payerId == null &&
      notPayerId == null;
}

class ExpenseSearchResult {
  const ExpenseSearchResult({required this.expense, required this.matched});

  final Expense expense;

  /// The version the free text matched (the current one when there is no text).
  final ExpenseVersion matched;

  /// True when the text matched only a value that a correction replaced.
  bool get viaEarlierVersion => !identical(matched, expense.current);
}

/// Filters and searches [expenses], newest logged first.
/// [childNames] maps child id to name so names can be searched.
List<ExpenseSearchResult> searchExpenses(
  Iterable<Expense> expenses,
  ExpenseFilter filter, {
  Map<String, String> childNames = const {},
}) {
  final tokens = filter.query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  final results = <ExpenseSearchResult>[];

  for (final e in expenses) {
    final c = e.current;
    if (filter.childId != null && c.childId != filter.childId) continue;
    if (filter.category != null && c.category != filter.category) continue;
    if (filter.statuses.isNotEmpty && !filter.statuses.contains(e.status)) {
      continue;
    }
    if (filter.payerId != null && e.payerId != filter.payerId) continue;
    if (filter.notPayerId != null && e.payerId == filter.notPayerId) continue;
    if (filter.from != null && c.date.isBefore(_day(filter.from!))) continue;
    if (filter.to != null && c.date.isAfter(_day(filter.to!))) continue;

    if (tokens.isEmpty) {
      results.add(ExpenseSearchResult(expense: e, matched: c));
      continue;
    }
    // Newest version first, so the current values win when both match.
    for (final v in e.versions.reversed) {
      final text = _searchText(v, childNames[v.childId]);
      if (tokens.every(text.contains)) {
        results.add(ExpenseSearchResult(expense: e, matched: v));
        break;
      }
    }
  }
  return results.reversed.toList();
}

DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

String _searchText(ExpenseVersion v, String? childName) {
  final whole = v.amountMinor ~/ 100;
  final cents = (v.amountMinor % 100).toString().padLeft(2, '0');
  final category = ExpenseCategory.fromWire(v.category);
  return [
    v.description,
    category.label,
    v.category,
    childName,
    '$whole.$cents',
    formatMinor(v.amountMinor, v.currency),
    v.currency,
  ].whereType<String>().join('\n').toLowerCase();
}
