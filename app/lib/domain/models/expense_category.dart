/// Short fixed list of expense categories (custom categories are a later
/// feature). [wire] is what is stored in the event payload.
enum ExpenseCategory {
  school('school', 'School'),
  medical('medical', 'Medical'),
  clothing('clothing', 'Clothing'),
  activities('activities', 'Activities'),
  other('other', 'Other');

  const ExpenseCategory(this.wire, this.label);

  final String wire;
  final String label;

  /// Unknown values (from a newer app version) show as [other].
  static ExpenseCategory fromWire(String value) => ExpenseCategory.values
      .firstWhere((c) => c.wire == value, orElse: () => ExpenseCategory.other);
}
