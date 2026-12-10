import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

enum BalanceTone { owedToYou, youOwe, settled }

/// One currency's already formatted balance text.
class BalanceCardLine {
  const BalanceCardLine({
    required this.headline,
    required this.tone,
    this.disputed,
  });

  /// e.g. "Other parent owes you $120.00".
  final String headline;
  final BalanceTone tone;

  /// e.g. "$30.00 disputed, not counted yet". Null when nothing is disputed.
  final String? disputed;
}

/// Who owes whom, one row per currency. Pure UI: plain values in.
class BalanceCard extends StatelessWidget {
  const BalanceCard({super.key, required this.lines});

  final List<BalanceCardLine> lines;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutter,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: p.brand,
        borderRadius: BorderRadius.circular(AppRadii.sheet),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Balance',
              style: AppText.label.copyWith(color: p.onBrandMuted),
            ),
            for (final line in lines) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                line.headline,
                style: AppText.title.copyWith(
                  color: switch (line.tone) {
                    BalanceTone.owedToYou => p.onBrand,
                    BalanceTone.youOwe => p.accent,
                    BalanceTone.settled => p.onBrandMuted,
                  },
                ),
              ),
              if (line.disputed != null)
                Text(
                  line.disputed!,
                  style: AppText.caption.copyWith(color: p.onBrandMuted),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
