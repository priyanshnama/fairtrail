import 'package:material_ui/material_ui.dart';

import '../atoms/status_pill.dart';
import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// Hero card at the top of an expense: "Category · Child", status pill, big
/// amount, description and small fact chips (date, split). Pure UI.
class ExpenseSummaryCard extends StatelessWidget {
  const ExpenseSummaryCard({
    super.key,
    required this.overline,
    required this.status,
    required this.amount,
    required this.title,
    this.facts = const [],
    this.statusLabel,
  });

  final String overline;
  final StatusKind status;
  final String? statusLabel;
  final String amount;
  final String title;
  final List<String> facts;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(AppRadii.sheet),
        border: Border.all(color: p.hairlineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  overline,
                  style: AppText.label.copyWith(color: p.muted),
                ),
              ),
              StatusPill(kind: status, label: statusLabel),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(amount, style: AppText.display.copyWith(color: p.ink)),
          Text(title, style: AppText.cardTitle.copyWith(color: p.ink)),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final f in facts)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: p.neutralChip,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(f, style: AppText.chip.copyWith(color: p.ink)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
