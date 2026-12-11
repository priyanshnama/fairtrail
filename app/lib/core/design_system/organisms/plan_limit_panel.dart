import 'package:material_ui/material_ui.dart';

import '../atoms/pill_button.dart';
import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// Shown instead of a form when a free family has used its monthly allowance.
/// States why logging is paused, how much was used, when it resets and that
/// either parent can unlock it. Plain data and callbacks only.
class PlanLimitPanel extends StatelessWidget {
  const PlanLimitPanel({
    super.key,
    required this.used,
    required this.limit,
    required this.resetsOn,
    required this.onSeePro,
    this.onStartTrial,
    this.onAskOtherParent,
  });

  /// Receipts used this month, and the free allowance.
  final int used;
  final int limit;

  /// Already formatted, e.g. "1 January".
  final String resetsOn;

  /// Opens the Pro page.
  final VoidCallback onSeePro;

  /// Null when the family's trial has already been used.
  final VoidCallback? onStartTrial;

  /// Null hides the button (for example, when there is no other parent).
  final VoidCallback? onAskOtherParent;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      key: const Key('plan-limit-panel'),
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: p.hairlineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: p.brandSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.lock_clock_outlined, color: p.onBrandSoft),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'This month’s free receipts are used',
            style: AppText.section.copyWith(color: p.ink),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '$used of $limit used. You can log again from $resetsOn, or '
            'unlock Fairtrail Pro now. Either parent can unlock it for the '
            'whole family. Your history and the balance stay open, and you '
            'can still approve, dispute and mark expenses paid.',
            style: AppText.body.copyWith(color: p.muted),
          ),
          const SizedBox(height: AppSpacing.md),
          if (onStartTrial != null) ...[
            PillButton(
              label: 'Start 7-day free trial',
              variant: PillButtonVariant.amber,
              onPressed: onStartTrial,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          PillButton(
            label: 'See Pro',
            variant: onStartTrial == null
                ? PillButtonVariant.amber
                : PillButtonVariant.secondary,
            onPressed: onSeePro,
          ),
          if (onAskOtherParent != null)
            TextButton(
              onPressed: onAskOtherParent,
              child: const Text('Ask the other parent'),
            ),
        ],
      ),
    );
  }
}
