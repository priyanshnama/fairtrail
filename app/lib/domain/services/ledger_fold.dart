import '../events/event_type.dart';
import '../events/ledger_event.dart';
import '../models/expense.dart';

/// An event that is stored in the ledger but has no effect, with the reason.
/// The ledger is never edited, so invalid events stay on record and are only
/// skipped when deriving state.
class IgnoredEvent {
  const IgnoredEvent(this.event, this.reason);
  final LedgerEvent event;
  final String reason;
}

class LedgerState {
  const LedgerState({required this.expenses, required this.ignored});

  /// In the order the expenses were first logged.
  final List<Expense> expenses;
  final List<IgnoredEvent> ignored;
}

/// Derives the current expenses from a family's events.
///
/// Rules:
///  * The payer is the actor of `expense_created`.
///  * Only the payer can correct their expense, and not once it is paid.
///    A correction adds a new version and returns the expense to `pending`.
///  * Only the *other* parent can approve, dispute (with a reason) or mark paid.
///  * `paid` is final: later events about that expense are ignored.
///  * Events about unknown expenses, or that break these rules, are ignored.
LedgerState foldLedger(Iterable<LedgerEvent> events) {
  final sorted = events.toList()..sort((a, b) => a.seq.compareTo(b.seq));
  final order = <String>[];
  final builders = <String, _Builder>{};
  final ignored = <IgnoredEvent>[];

  void skip(LedgerEvent e, String why) => ignored.add(IgnoredEvent(e, why));

  for (final e in sorted) {
    if (e.type == EventType.expenseCreated) {
      final version = _parseVersion(e);
      if (version == null) {
        skip(e, 'invalid expense details');
        continue;
      }
      order.add(e.id);
      builders[e.id] = _Builder(e.id, e.actorId, version, e);
      continue;
    }

    final b = builders[e.expenseId];
    if (b == null) {
      skip(e, 'refers to an unknown expense');
      continue;
    }
    if (b.status == ExpenseStatus.paid) {
      skip(e, 'expense is already paid');
      continue;
    }

    switch (e.type) {
      case EventType.expenseCreated:
        break; // handled above
      case EventType.expenseCorrected:
        if (e.actorId != b.payerId) {
          skip(e, 'only the payer can correct an expense');
          continue;
        }
        final parsed = _parseVersion(e);
        if (parsed == null) {
          skip(e, 'invalid expense details');
          continue;
        }
        // A correction without a new photo keeps the receipt already on file.
        final version = parsed.receiptPath != null
            ? parsed
            : parsed.withReceiptPath(b.versions.last.receiptPath);
        b.versions.add(version);
        b.status = ExpenseStatus.pending;
        b.disputeReason = null;
        b.events.add(e);
      case EventType.approved:
        if (e.actorId == b.payerId) {
          skip(e, 'the payer cannot approve their own expense');
          continue;
        }
        b.status = ExpenseStatus.approved;
        b.disputeReason = null;
        b.events.add(e);
      case EventType.disputed:
        if (e.actorId == b.payerId) {
          skip(e, 'the payer cannot dispute their own expense');
          continue;
        }
        final reason = e.payloadMap['reason'];
        if (reason is! String || reason.trim().isEmpty) {
          skip(e, 'a dispute needs a reason');
          continue;
        }
        b.status = ExpenseStatus.disputed;
        b.disputeReason = reason.trim();
        b.events.add(e);
      case EventType.markedPaid:
        if (e.actorId == b.payerId) {
          skip(e, 'only the other parent can mark an expense paid');
          continue;
        }
        b.status = ExpenseStatus.paid;
        b.events.add(e);
    }
  }

  return LedgerState(
    expenses: [for (final id in order) builders[id]!.build()],
    ignored: ignored,
  );
}

class _Builder {
  _Builder(this.id, this.payerId, ExpenseVersion first, LedgerEvent created)
    : versions = [first],
      events = [created];

  final String id;
  final String payerId;
  final List<ExpenseVersion> versions;
  final List<LedgerEvent> events;
  ExpenseStatus status = ExpenseStatus.pending;
  String? disputeReason;

  Expense build() => Expense(
    id: id,
    payerId: payerId,
    versions: List.unmodifiable(versions),
    status: status,
    disputeReason: disputeReason,
    events: List.unmodifiable(events),
  );
}

/// Reads the expense fields from an event payload, or null if invalid.
ExpenseVersion? _parseVersion(LedgerEvent e) {
  try {
    final p = e.payloadMap;
    final amount = p['amount_minor'];
    final share = p['payer_share_percent'];
    final currency = p['currency'];
    final childId = p['child_id'];
    final category = p['category'];
    final dateText = p['date'];
    if (amount is! int || amount <= 0) return null;
    if (share is! int || share < 0 || share > 100) return null;
    if (currency is! String || currency.isEmpty) return null;
    if (childId is! String || childId.isEmpty) return null;
    if (category is! String || category.isEmpty) return null;
    if (dateText is! String) return null;
    final d = DateTime.parse(dateText);
    final description = p['description'];
    final recId = p['recurring_template_id'];
    final recDue = p['recurring_due_date'];
    DateTime? recDate;
    if (recId is String && recDue is String) {
      final rd = DateTime.tryParse(recDue);
      if (rd != null) recDate = DateTime.utc(rd.year, rd.month, rd.day);
    }
    final categoryLabel = p['category_label'];
    return ExpenseVersion(
      eventId: e.id,
      recordedAt: e.createdAt,
      amountMinor: amount,
      currency: currency,
      date: DateTime.utc(d.year, d.month, d.day),
      childId: childId,
      category: category,
      categoryLabel: categoryLabel is String && categoryLabel.isNotEmpty
          ? categoryLabel
          : null,
      description: description is String && description.isNotEmpty
          ? description
          : null,
      payerSharePercent: share,
      receiptPath: e.receiptPath,
      recurringTemplateId: recDate == null ? null : recId as String,
      recurringDueDate: recDate,
    );
  } on FormatException {
    return null;
  }
}
