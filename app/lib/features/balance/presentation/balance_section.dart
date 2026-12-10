import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/organisms/balance_card.dart';
import '../../../domain/services/balance_summary.dart';
import '../../../domain/services/money.dart';
import '../application/balance_providers.dart';

/// The balance card for the home screen. Shows nothing until there is
/// something to show (no expenses, loading or error).
class BalanceSection extends ConsumerWidget {
  const BalanceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(balanceSummaryProvider).value;
    if (summary == null || summary.isEmpty) return const SizedBox.shrink();
    return BalanceCard(lines: [for (final l in summary.lines) _toCardLine(l)]);
  }
}

BalanceCardLine _toCardLine(BalanceLine l) {
  final amount = formatMinor(l.amountMinor, l.currency);
  return BalanceCardLine(
    headline: switch (l.direction) {
      BalanceDirection.owedToYou => 'Other parent owes you $amount',
      BalanceDirection.youOwe => 'You owe the other parent $amount',
      BalanceDirection.settled => 'All settled in ${l.currency}',
    },
    tone: switch (l.direction) {
      BalanceDirection.owedToYou => BalanceTone.owedToYou,
      BalanceDirection.youOwe => BalanceTone.youOwe,
      BalanceDirection.settled => BalanceTone.settled,
    },
    disputed: l.hasDisputed
        ? '${formatMinor(l.disputedMinor, l.currency)} disputed, '
              'not counted yet'
        : null,
  );
}
