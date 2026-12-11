import 'package:material_ui/material_ui.dart';

import '../atoms/pill_button.dart';
import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// A friendly "nothing here yet" card: soft round icon, title, one line of
/// help and an amber pill action. Pure UI.
class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
    this.icon = Icons.receipt_long_outlined,
  });

  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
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
            child: Icon(icon, color: p.onBrandSoft, size: 24),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(title, style: AppText.section.copyWith(color: p.ink)),
          const SizedBox(height: AppSpacing.xs),
          Text(body, style: AppText.body.copyWith(color: p.muted)),
          const SizedBox(height: AppSpacing.md),
          PillButton(
            label: actionLabel,
            variant: PillButtonVariant.amber,
            onPressed: onAction,
          ),
        ],
      ),
    );
  }
}
