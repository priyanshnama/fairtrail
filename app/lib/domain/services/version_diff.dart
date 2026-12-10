import '../models/expense.dart';

enum ExpenseField {
  amount,
  currency,
  date,
  child,
  category,
  description,
  split,
  receipt,
}

/// Which fields a correction changed compared with the version before it.
/// Pure comparison; the original is never touched.
List<ExpenseField> changedFields(
  ExpenseVersion before,
  ExpenseVersion after,
) => [
  if (before.amountMinor != after.amountMinor) ExpenseField.amount,
  if (before.currency != after.currency) ExpenseField.currency,
  if (before.date != after.date) ExpenseField.date,
  if (before.childId != after.childId) ExpenseField.child,
  if (before.category != after.category ||
      before.categoryName != after.categoryName)
    ExpenseField.category,
  if (before.description != after.description) ExpenseField.description,
  if (before.payerSharePercent != after.payerSharePercent) ExpenseField.split,
  if (before.receiptPath != after.receiptPath) ExpenseField.receipt,
];
