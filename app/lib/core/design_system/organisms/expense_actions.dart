import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';

/// What the other parent can do about an expense. A null callback hides that
/// action. Pure UI: the caller decides which actions are allowed.
class ExpenseActions extends StatelessWidget {
  const ExpenseActions({
    super.key,
    this.onApprove,
    this.onDispute,
    this.onMarkPaid,
    this.busy = false,
  });

  final VoidCallback? onApprove;
  final VoidCallback? onDispute;
  final VoidCallback? onMarkPaid;
  final bool busy;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      if (onApprove != null)
        FilledButton(
          onPressed: busy ? null : onApprove,
          child: const Text('Approve'),
        ),
      if (onDispute != null)
        OutlinedButton(
          onPressed: busy ? null : onDispute,
          child: const Text('Dispute'),
        ),
      if (onMarkPaid != null)
        OutlinedButton(
          onPressed: busy ? null : onMarkPaid,
          child: const Text('Mark paid'),
        ),
    ],
  );
}
