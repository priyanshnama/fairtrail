import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/molecules/dismissible_note.dart';
import '../../../core/design_system/molecules/first_time_tip.dart';
import '../../../core/routing/app_router.dart';
import '../application/guide_providers.dart';
import '../data/seen_flags_store.dart';

const _homeTipText = {
  HomeTip.balance: 'This is what is owed between you.',
  HomeTip.add: 'Log an expense and attach a receipt.',
  HomeTip.invite: 'Invite the other parent so they can approve or dispute.',
  HomeTip.profile: 'Settings, notifications and sign out live here.',
};

/// Shows [tip] only while it is the current Home tip (one at a time, in
/// order). Dismissing marks it seen for good.
class HomeTipSlot extends ConsumerWidget {
  const HomeTipSlot({
    super.key,
    required this.tip,
    this.arrowOnTop = true,
    this.arrowAlignment = 0,
  });

  final HomeTip tip;
  final bool arrowOnTop;
  final double arrowAlignment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(homeTipProvider) != tip) return const SizedBox.shrink();
    return FirstTimeTip(
      text: _homeTipText[tip]!,
      arrowOnTop: arrowOnTop,
      arrowAlignment: arrowAlignment,
      onDismiss: () => ref.read(seenFlagsProvider.notifier).markSeen(tip.key),
    );
  }
}

/// The tip above the approve / dispute / paid buttons. Callers only build it
/// when the current user is not the payer and the actions are visible.
class ExpenseActionsTipSlot extends ConsumerWidget {
  const ExpenseActionsTipSlot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seen = ref.watch(seenFlagsProvider);
    if (seen.contains(SeenKeys.tipExpenseActions)) {
      return const SizedBox.shrink();
    }
    return FirstTimeTip(
      text: 'Approve, dispute or mark as paid here.',
      arrowOnTop: false,
      onDismiss: () => ref
          .read(seenFlagsProvider.notifier)
          .markSeen(SeenKeys.tipExpenseActions),
    );
  }
}

/// "New here? See how it works" on Home until the guide is opened or
/// dismissed.
class GuideBanner extends ConsumerWidget {
  const GuideBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seen = ref.watch(seenFlagsProvider);
    if (seen.contains(SeenKeys.guideDismissedBanner)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DismissibleNote(
        text: 'New here? See how it works',
        onTap: () => context.push(AppRoutes.guide),
        onDismiss: () => ref
            .read(seenFlagsProvider.notifier)
            .markSeen(SeenKeys.guideDismissedBanner),
      ),
    );
  }
}
