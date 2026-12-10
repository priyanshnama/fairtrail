import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../export/application/export_access.dart';
import 'billing_controller.dart';

/// Export is allowed for Pro, or while a single-export credit is unspent.
class PlayBillingExportAccess implements ExportAccess {
  PlayBillingExportAccess(this._ref);

  final Ref _ref;

  @override
  Future<bool> canExport() async {
    await _ref.read(billingControllerProvider.notifier).ready();
    return _ref.read(billingControllerProvider).entitlement.canExport;
  }

  @override
  Future<void> recordExport() =>
      _ref.read(billingControllerProvider.notifier).spendCredit();
}

/// Use as `exportAccessProvider.overrideWith(playBillingExportAccessFactory)`.
PlayBillingExportAccess playBillingExportAccessFactory(Ref ref) =>
    PlayBillingExportAccess(ref);
