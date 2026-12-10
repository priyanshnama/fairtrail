import 'package:material_ui/material_ui.dart';

import '../atoms/status_pill.dart';
import 'expense_card.dart';

/// One expense in a list. Kept for existing callers that pass display text;
/// new screens should use [ExpenseCard] directly. Pure UI.
class ExpenseRow extends StatelessWidget {
  const ExpenseRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.status,
    required this.hasReceipt,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final String amount;
  final String status;
  final bool hasReceipt;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
      child: ExpenseCard(
        title: title,
        subtitle: subtitle,
        amount: amount,
        status: StatusKind.fromLabel(status),
        statusLabel: status,
        hasReceipt: hasReceipt,
        categoryIcon: hasReceipt
            ? Icons.receipt_long
            : Icons.receipt_long_outlined,
        onTap: onTap,
      ),
    );
  }
}
