import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Decides whether the user may export a PDF. Allows everything by default;
/// the billing feature overrides it.
abstract class ExportAccess {
  /// True if an export may go ahead now (Pro, or an unused single-export credit).
  Future<bool> canExport();

  /// Called after an export succeeded so a single-export credit can be used up.
  Future<void> recordExport();
}

class AllowAllExportAccess implements ExportAccess {
  const AllowAllExportAccess();

  @override
  Future<bool> canExport() async => true;

  @override
  Future<void> recordExport() async {}
}

final exportAccessProvider = Provider<ExportAccess>(
  (ref) => const AllowAllExportAccess(),
);
