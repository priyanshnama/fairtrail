import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../balance/application/balance_providers.dart';
import '../../expenses/application/expense_providers.dart';
import '../../family/application/family_providers.dart';
import '../data/seen_flags_store.dart';

/// The flags store. `main.dart` overrides it with the SharedPreferences one.
/// The default has every flag already seen, so tests of other features are
/// not interrupted by the intro or tips; guide tests override it.
final seenFlagsStoreProvider = Provider<SeenFlagsStore>(
  (ref) => InMemorySeenFlagsStore(SeenKeys.all),
);

/// The set of keys already seen, kept in step with the store so the router
/// and tips react when one changes.
final seenFlagsProvider = NotifierProvider<SeenFlagsNotifier, Set<String>>(
  SeenFlagsNotifier.new,
);

class SeenFlagsNotifier extends Notifier<Set<String>> {
  SeenFlagsStore get _store => ref.read(seenFlagsStoreProvider);

  @override
  Set<String> build() {
    final store = ref.watch(seenFlagsStoreProvider);
    return {
      for (final k in SeenKeys.all)
        if (store.isSeen(k)) k,
    };
  }

  Future<void> markSeen(String key) async {
    state = {...state, key};
    await _store.markSeen(key);
  }

  Future<void> reset([Set<String>? keys]) async {
    state = keys == null ? {} : state.difference(keys);
    await _store.reset(keys);
  }
}

enum HomeTip {
  balance(SeenKeys.tipBalance),
  add(SeenKeys.tipAdd),
  invite(SeenKeys.tipInvite),
  profile(SeenKeys.tipProfile);

  const HomeTip(this.key);
  final String key;
}

/// The one Home tip to show now: the first unseen one that applies, in order.
/// The add tip waits until there is an expense: with none, Home already shows
/// the "Log your first expense" card.
HomeTip? nextHomeTip({
  required Set<String> seen,
  required bool hasBalance,
  required bool isSolo,
  required bool hasExpenses,
}) {
  for (final tip in HomeTip.values) {
    if (seen.contains(tip.key)) continue;
    if (tip == HomeTip.balance && !hasBalance) continue;
    if (tip == HomeTip.add && !hasExpenses) continue;
    if (tip == HomeTip.invite && !isSolo) continue;
    return tip;
  }
  return null;
}

final homeTipProvider = Provider<HomeTip?>((ref) {
  final family = ref.watch(familyProvider).value;
  if (family == null) return null;
  final summary = ref.watch(balanceSummaryProvider).value;
  final expenses = ref.watch(ledgerStateProvider).value?.expenses;
  return nextHomeTip(
    seen: ref.watch(seenFlagsProvider),
    hasBalance: summary != null && !summary.isEmpty,
    isSolo: family.isSolo,
    hasExpenses: expenses != null && expenses.isNotEmpty,
  );
});
