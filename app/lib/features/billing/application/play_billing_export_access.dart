import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../export/application/export_access.dart';
import 'billing_controller.dart';

/// Debug-only switch behind the paywall's "Test" button: lets exports go
/// through without a purchase for the rest of this app session. Only the
/// paywall page sets it, and only in debug builds.
class TestExportUnlock extends Notifier<bool> {
  @override
  bool build() => false;

  void unlock() => state = true;
}

final testExportUnlockProvider = NotifierProvider<TestExportUnlock, bool>(
  TestExportUnlock.new,
);

/// Export is allowed for Pro, or while a single-export credit is unspent.
class PlayBillingExportAccess implements ExportAccess {
  PlayBillingExportAccess(this._ref);

  final Ref _ref;

  @override
  Future<bool> canExport() async {
    if (_ref.read(testExportUnlockProvider)) return true;
    await _ref.read(billingControllerProvider.notifier).ready();
    return _ref.read(billingControllerProvider).entitlement.canExport;
  }

  @override
  Future<void> recordExport() async {
    if (_ref.read(testExportUnlockProvider)) return;
    await _ref.read(billingControllerProvider.notifier).spendCredit();
  }
}

/// Use as `exportAccessProvider.overrideWith(playBillingExportAccessFactory)`.
PlayBillingExportAccess playBillingExportAccessFactory(Ref ref) =>
    PlayBillingExportAccess(ref);
