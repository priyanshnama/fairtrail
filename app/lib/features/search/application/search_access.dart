import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../billing/application/plan_providers.dart';

/// THE single switch for who may use full history search: Pro or an active
/// trial. Reading history (the timeline and balance) is always free and never
/// reads this. The search page shows a locked state with a link to the paywall
/// when this is false.
final canSearchHistoryProvider = Provider<bool>(
  (ref) => ref.watch(hasPaidPlanProvider),
);
