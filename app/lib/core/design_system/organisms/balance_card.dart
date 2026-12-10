import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';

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
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Balance', style: theme.textTheme.labelLarge),
            for (final line in lines) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                line.headline,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: switch (line.tone) {
                    BalanceTone.owedToYou => theme.colorScheme.primary,
                    BalanceTone.youOwe => theme.colorScheme.error,
                    BalanceTone.settled => null,
                  },
                ),
              ),
              if (line.disputed != null)
                Text(
                  line.disputed!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
