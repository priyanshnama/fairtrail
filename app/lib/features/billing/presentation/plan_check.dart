import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../domain/models/family_plan.dart';
import '../application/plan_providers.dart';

const _couldNotCheck = 'Could not check your plan.';

/// Shown where a page needs the family's plan and the lookup failed. A plan
/// that could not be read is not the free plan: never show a locked state or
/// the paywall in its place.
class PlanCheckFailed extends ConsumerWidget {
  const PlanCheckFailed({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    key: const Key('plan-check-failed'),
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(_couldNotCheck, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: () => ref.invalidate(familyPlanProvider),
          child: const Text('Retry'),
        ),
      ],
    ),
  );
}

/// For a button whose action depends on the plan: runs [then] with the plan
/// once the server has answered (at once when it already has). If the lookup
/// fails, nothing is run; a message with Retry is shown instead, and Retry
/// looks the plan up again and carries on.
Future<void> withKnownPlan(
  BuildContext context,
  WidgetRef ref,
  void Function(FamilyPlan plan) then,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final FamilyPlan plan;
  try {
    plan =
        ref.read(familyPlanProvider).value ??
        await ref.read(familyPlanProvider.future);
  } catch (_) {
    if (!context.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(_couldNotCheck),
          persist: false,
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () {
              if (!context.mounted) return;
              ref.invalidate(familyPlanProvider);
              withKnownPlan(context, ref, then);
            },
          ),
        ),
      );
    return;
  }
  if (context.mounted) then(plan);
}
