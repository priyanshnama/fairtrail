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
final familyPlanProvider = FutureProvider<FamilyPlan>((ref) async {
  final family = await ref.watch(familyProvider.future);
  if (family == null) return FamilyPlan.free;
  return ref.watch(familyPlanRepositoryProvider).fetch(family.id);
});

/// THE single switch for Pro-only extras (history search, new recurring
/// reminders, custom categories, the signed record). True for Pro and for an
/// active trial. While the plan is still loading it is false, so a locked
/// state may flash briefly; the server enforces the real limits either way.
final hasPaidPlanProvider = Provider<bool>(
  (ref) => ref.watch(familyPlanProvider).value?.isPaid ?? false,
);
