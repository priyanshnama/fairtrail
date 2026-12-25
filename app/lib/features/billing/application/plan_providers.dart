import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../domain/models/family_plan.dart';
import '../../family/application/family_providers.dart';
import '../data/family_plan_repository.dart';

final familyPlanRepositoryProvider = Provider<FamilyPlanRepository>(
  (ref) => SupabaseFamilyPlanRepository(ref.watch(supabaseClientProvider)),
);

/// The signed-in family's plan, read from the server. Invalidate it after
/// anything that can change it (a receipt, a trial, a purchase).
///
/// It also refreshes itself each time the app returns to the foreground,
/// because the other parent's purchase, the end of a trial or a new month can
/// change the answer while the app sits in the background. While any refresh
/// runs, and if one fails, `.value` keeps the last answer from the server.
///
/// A failed lookup is reported at once instead of being retried silently: the
/// pages that need the plan offer Retry, and awaiting `.future` (before a
/// save, before an export) must not hang on a bad connection.
final familyPlanProvider = FutureProvider<FamilyPlan>((ref) async {
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);

  final family = await ref.watch(familyProvider.future);
  if (family == null) return FamilyPlan.free;
  return ref.watch(familyPlanRepositoryProvider).fetch(family.id);
}, retry: (retryCount, error) => null);

/// THE single switch for Pro-only extras (history search, new recurring
/// reminders, custom categories, the signed record). True only when the server
/// has said Pro or an active trial. False does NOT mean free: it is also false
/// while the plan is unknown, so anything that shows a locked state or opens
/// the paywall must check [planAccessProvider] first.
final hasPaidPlanProvider = Provider<bool>(
  (ref) => ref.watch(planAccessProvider) == PlanAccess.paid,
);

/// What the app may assume about the family's plan.
enum PlanAccess {
  /// The server said Pro or an active trial.
  paid,

  /// The server said free.
  free,

  /// No answer yet: the first lookup is still running, or it failed. Never
  /// treat this as free.
  unknown,
}

/// Known paid, known free, or unknown. The last answer from the server is kept
/// while a refresh is running and when a refresh fails, so this only says
/// [PlanAccess.unknown] when there has been no answer at all.
final planAccessProvider = Provider<PlanAccess>((ref) {
  final plan = ref.watch(familyPlanProvider).value;
  if (plan == null) return PlanAccess.unknown;
  return plan.isPaid ? PlanAccess.paid : PlanAccess.free;
});

/// True when the plan is unknown because the lookup failed, as opposed to
/// still running. Show "Could not check your plan" with a Retry that
/// invalidates [familyPlanProvider]; false again while that retry runs.
final planLookupFailedProvider = Provider<bool>((ref) {
  final plan = ref.watch(familyPlanProvider);
  return !plan.hasValue && plan.hasError && !plan.isLoading;
});
