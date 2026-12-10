import 'package:material_ui/material_ui.dart';

import '../atoms/amount_text.dart';
import '../atoms/category_tile.dart';
import '../atoms/status_pill.dart';
import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// White rounded card for one expense in a list: category tile, title,
/// subtitle, amount and status pill. Pure UI: plain values in, tap out.
class ExpenseCard extends StatelessWidget {
  const ExpenseCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.status,
    this.statusLabel,
    this.categoryIcon = Icons.category_outlined,
    this.categoryTone = CategoryTone.teal,
    this.hasReceipt = false,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final String amount;
  final StatusKind status;
  final String? statusLabel;
  final IconData categoryIcon;
  final CategoryTone categoryTone;
  final bool hasReceipt;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.card),
      side: BorderSide(color: p.hairlineSoft),
    );
    return Material(
      color: p.card,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CategoryTile(icon: categoryIcon, tone: categoryTone),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.cardTitle.copyWith(color: p.ink),
                          ),
                        ),
                        const SizedBox(width: 12),
                        AmountText(amount),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(color: p.muted),
                          ),
                        ),
                        if (hasReceipt) ...[
                          const SizedBox(width: AppSpacing.xs),
                          Icon(
                            Icons.receipt_long,
                            size: 14,
                            color: p.brandSecondary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    StatusPill(kind: status, label: statusLabel),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
