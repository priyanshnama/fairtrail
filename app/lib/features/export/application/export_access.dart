import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../billing/application/plan_providers.dart';

/// Decides whether the family may export the signed record. Pro or an active
/// trial; the server re-checks when it issues the certificate.
abstract class ExportAccess {
  /// False only when the server said the family is on the free plan. Throws
  /// when the plan could not be read, so the caller reports a failed export
  /// instead of sending a paying family to the paywall.
  Future<bool> canExport();
}

class PlanExportAccess implements ExportAccess {
  PlanExportAccess(this._ref);

  final Ref _ref;

  @override
  Future<bool> canExport() async {
    _ref.invalidate(familyPlanProvider);
    return (await _ref.read(familyPlanProvider.future)).isPaid;
  }
}

final exportAccessProvider = Provider<ExportAccess>(PlanExportAccess.new);
