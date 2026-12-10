import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';

/// A recurring expense that is due, overdue or coming up, with a one-tap
/// action. Pure UI: plain values in, a callback out.
class DueItemTile extends StatelessWidget {
  const DueItemTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.dueLabel,
    required this.overdue,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String amount;

  /// For example "Overdue since 2026-12-01", "Due today", "Due 2026-12-20".
  final String dueLabel;
  final bool overdue;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      leading: Icon(
        Icons.event_repeat,
        color: overdue ? AppColors.danger : AppColors.teal,
      ),
      title: Text('$title · $amount'),
      subtitle: Text(
        '$subtitle\n$dueLabel',
        style: overdue
            ? theme.textTheme.bodyMedium?.copyWith(color: AppColors.danger)
            : null,
      ),
      isThreeLine: true,
      trailing: actionLabel == null
          ? null
          : TextButton(onPressed: onAction, child: Text(actionLabel!)),
    );
  }
}
