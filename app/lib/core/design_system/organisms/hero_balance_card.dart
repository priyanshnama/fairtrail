import 'package:material_ui/material_ui.dart';

import '../atoms/amount_text.dart';
import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// The big teal card on Home: a title ("The other parent owes you"), a large
/// amount and a row of small chips ("1 expense", "Split 50/50"). Pure UI.
class HeroBalanceCard extends StatelessWidget {
  const HeroBalanceCard({
    super.key,
    required this.title,
    required this.amount,
    this.chips = const [],
    this.footer,
    this.onTap,
  });

  final String title;

  /// Already formatted, e.g. "$6.25".
  final String amount;
  final List<String> chips;

  /// Optional extra line under the chips (e.g. a disputed note).
  final String? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.sheet),
    );
    return Material(
      color: p.brand,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -40,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.brandSecondary.withValues(alpha: 0.55),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppText.label.copyWith(color: p.onBrandMuted),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AmountText(
                        amount,
                        size: AmountSize.display,
                        tone: AmountTone.onBrand,
                      ),
                    ),
                    if (chips.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final c in chips)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: p.onBrand.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(
                                  AppRadii.pill,
                                ),
                              ),
                              child: Text(
                                c,
                                style: AppText.chip.copyWith(color: p.onBrand),
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (footer != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        footer!,
                        style: AppText.caption.copyWith(color: p.onBrandMuted),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
