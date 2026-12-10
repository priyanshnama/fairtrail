import '../events/ledger_event.dart';
import 'expense_category.dart';

enum ExpenseStatus {
  /// Logged (or corrected) and waiting on the other parent, or logged solo.
  pending,
  approved,
  disputed,

  /// The other parent marked their share as paid. Settled.
  paid,
}

/// The values of an expense at one point in time (the original or a correction).
class ExpenseVersion {
  const ExpenseVersion({
    required this.eventId,
    required this.recordedAt,
    required this.amountMinor,
    required this.currency,
    required this.date,
    required this.childId,
    required this.category,
    required this.description,
    required this.payerSharePercent,
    required this.receiptPath,
    this.recurringTemplateId,
    this.recurringDueDate,
    this.categoryLabel,
  });

  final String eventId;

  /// Server time the version was recorded.
  final DateTime recordedAt;

  /// Amount in minor units (cents/paise).
  final int amountMinor;
  final String currency;

  /// Calendar date of the expense (UTC midnight).
  final DateTime date;
  final String childId;
  final String category;

  /// Name of a custom category (`category` is `custom:<slug>`), as typed.
  final String? categoryLabel;
  final String? description;

  /// Percent of the amount the payer bears. The other parent owes the rest.
  final int payerSharePercent;
  final String? receiptPath;

  /// Set when the expense was logged from a recurring template: the template
  /// and the calendar date (UTC midnight) of the occurrence it covers.
  final String? recurringTemplateId;
  final DateTime? recurringDueDate;

  /// Text to show for the category, fixed or custom.
  String get categoryName =>
      CategoryRef.resolve(category, label: categoryLabel).label;

  ExpenseVersion withReceiptPath(String? path) => ExpenseVersion(
    eventId: eventId,
    recordedAt: recordedAt,
    amountMinor: amountMinor,
    currency: currency,
    date: date,
    childId: childId,
    category: category,
    categoryLabel: categoryLabel,
    description: description,
    payerSharePercent: payerSharePercent,
    receiptPath: path,
    recurringTemplateId: recurringTemplateId,
    recurringDueDate: recurringDueDate,
  );
}

/// An expense as derived by folding its events. Never stored; always recomputed.
class Expense {
  const Expense({
    required this.id,
    required this.payerId,
    required this.versions,
    required this.status,
    required this.disputeReason,
    required this.events,
  });

  /// Id of the `expense_created` event.
  final String id;

  /// The parent who logged and paid for the expense.
  final String payerId;

  /// Every version, oldest first. The first is the original; none are removed.
  final List<ExpenseVersion> versions;
  final ExpenseStatus status;
  final String? disputeReason;

  /// Every accepted event about this expense, in ledger order.
  final List<LedgerEvent> events;

  ExpenseVersion get current => versions.last;
  ExpenseVersion get original => versions.first;
  bool get wasCorrected => versions.length > 1;

  /// What the other parent owes for this expense, in minor units.
  /// Rounds half up, so shares never differ from the total by more than one unit.
  int get otherParentShareMinor {
    final v = current;
    return (v.amountMinor * (100 - v.payerSharePercent) + 50) ~/ 100;
  }
}
