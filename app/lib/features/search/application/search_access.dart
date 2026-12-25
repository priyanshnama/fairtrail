import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../billing/application/plan_providers.dart';

/// Where the search page stands with the family's plan.
enum SearchAccess {
  /// Pro or an active trial: search is open.
  allowed,

  /// The server said free: show the locked state with a link to the paywall.
  locked,

  /// The first plan lookup is still running.
  checking,

  /// The plan lookup failed. Offer Retry; never show the locked state.
  checkFailed,
}

/// THE single switch for who may use full history search: Pro or an active
/// trial. Reading history (the timeline and balance) is always free and never
/// reads this. A plan that could not be read is not treated as free.
final searchAccessProvider = Provider<SearchAccess>((ref) {
  switch (ref.watch(planAccessProvider)) {
    case PlanAccess.paid:
      return SearchAccess.allowed;
    case PlanAccess.free:
      return SearchAccess.locked;
    case PlanAccess.unknown:
      return ref.watch(planLookupFailedProvider)
          ? SearchAccess.checkFailed
          : SearchAccess.checking;
  }
});
