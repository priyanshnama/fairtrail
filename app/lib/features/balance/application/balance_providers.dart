import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/services/balance_calculator.dart';
import '../../../domain/services/balance_summary.dart';
import '../../auth/application/auth_providers.dart';
import '../../expenses/application/expense_providers.dart';

/// The running balance for the signed-in parent, derived from the folded
/// ledger. Never stored: it recomputes whenever the ledger is refetched.
final balanceSummaryProvider = Provider<AsyncValue<BalanceSummary>>((ref) {
  final myId = ref.watch(authUserIdProvider).value;
  // Without a viewer id every creditor would read as "someone else", so wait.
  if (myId == null) return const AsyncLoading();
  return ref
      .watch(ledgerStateProvider)
      .whenData(
        (state) => summarizeBalances(computeBalances(state.expenses), myId),
      );
});
