import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/organisms/hero_balance_card.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../domain/services/balance_summary.dart';
import '../../../domain/services/money.dart';
import '../application/balance_providers.dart';

/// The hero balance card for the home screen, one per currency. Shows nothing
/// until there is something to show (no expenses, loading or error).
/// [chips] are small facts shown under the amount (e.g. "Split 50/50").
class BalanceSection extends ConsumerWidget {
  const BalanceSection({super.key, this.chips = const []});

  final List<String> chips;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(balanceSummaryProvider).value;
    if (summary == null || summary.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final l in summary.lines)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _hero(l),
          ),
      ],
    );
  }

  Widget _hero(BalanceLine l) {
    return HeroBalanceCard(
      title: switch (l.direction) {
        BalanceDirection.owedToYou => 'The other parent owes you',
        BalanceDirection.youOwe => 'You owe the other parent',
        BalanceDirection.settled => 'All settled in ${l.currency}',
      },
      amount: formatMinor(
        l.direction == BalanceDirection.settled ? 0 : l.amountMinor.abs(),
        l.currency,
      ),
      chips: chips,
      footer: l.hasDisputed
          ? '${formatMinor(l.disputedMinor, l.currency)} disputed, '
                'not counted yet'
          : null,
    );
  }
}
