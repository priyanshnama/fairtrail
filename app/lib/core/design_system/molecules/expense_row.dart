import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';

/// One expense in a list: what it was, who it is for, the amount and its
/// status. Pure UI: plain values in, a tap callback out.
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
    final theme = Theme.of(context);
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      leading: Icon(
        hasReceipt ? Icons.receipt_long : Icons.receipt_long_outlined,
        color: hasReceipt ? theme.colorScheme.primary : theme.disabledColor,
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(amount, style: theme.textTheme.titleMedium),
          Text(status, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
