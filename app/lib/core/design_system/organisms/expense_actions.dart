import 'package:material_ui/material_ui.dart';

import '../atoms/pill_button.dart';
import '../tokens/app_tokens.dart';

/// Actions on an expense, as pill buttons. A null callback hides that action.
/// Pure UI: the caller decides which actions are allowed. Approve is the
/// primary action; the rest sit side by side beneath it.
class ExpenseActions extends StatelessWidget {
  const ExpenseActions({
    super.key,
    this.onApprove,
    this.onDispute,
    this.onMarkPaid,
    this.onCorrect,
    this.busy = false,
  });

  final VoidCallback? onApprove;
  final VoidCallback? onDispute;
  final VoidCallback? onMarkPaid;
  final VoidCallback? onCorrect;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    PillButton secondary(String label, VoidCallback cb) => PillButton(
      label: label,
      variant: PillButtonVariant.secondary,
      onPressed: busy ? null : cb,
    );
    final row = <Widget>[
      if (onCorrect != null) secondary('Correct', onCorrect!),
      if (onDispute != null) secondary('Dispute', onDispute!),
      if (onMarkPaid != null) secondary('Mark paid', onMarkPaid!),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onApprove != null)
          PillButton(
            label: 'Approve',
            onPressed: busy ? null : onApprove,
            busy: busy,
          ),
        if (onApprove != null && row.isNotEmpty)
          const SizedBox(height: AppSpacing.sm),
        if (row.isNotEmpty)
          Row(
            children: [
              for (var i = 0; i < row.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(child: row[i]),
              ],
            ],
          ),
      ],
    );
  }
}
