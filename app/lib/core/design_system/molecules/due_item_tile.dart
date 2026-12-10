import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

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
    final p = context.palette;
    final tone = overdue ? p.danger : p.brandSecondary;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: p.hairlineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: overdue ? p.disputedBg : p.brandSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.event_repeat, color: tone, size: 20),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodyStrong.copyWith(color: p.ink),
                    ),
                    Text(
                      '$subtitle · $dueLabel',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption.copyWith(
                        color: overdue ? p.danger : p.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(amount, style: AppText.bodyStrong.copyWith(color: p.ink)),
            ],
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: Material(
                color: p.brandSoft,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: onAction,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Center(
                      child: Text(
                        actionLabel!,
                        style: AppText.label.copyWith(
                          color: p.onBrandSoft,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
