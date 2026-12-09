/// Kinds of entries in the append-only ledger. [wire] is the exact value stored
/// in the database `events.type` column.
enum EventType {
  expenseCreated('expense_created'),
  expenseCorrected('expense_corrected'),
  approved('approved'),
  disputed('disputed'),
  markedPaid('marked_paid');

  const EventType(this.wire);

  final String wire;

  static EventType fromWire(String value) => EventType.values.firstWhere(
        (t) => t.wire == value,
        orElse: () => throw FormatException('Unknown event type: $value'),
      );
}
