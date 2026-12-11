import 'dart:typed_data';

import '../../../domain/events/hash_chain.dart';
import '../../../domain/events/ledger_event.dart';
import '../../../domain/models/family.dart';
import '../../../domain/models/record_certificate.dart';
import '../../../domain/services/ledger_fold.dart';

/// Everything the PDF needs, gathered up front so building it is pure.
class ExportData {
  const ExportData({
    required this.family,
    required this.events,
    required this.state,
    required this.verification,
    required this.exportedAt,
    required this.certificate,
    this.receipts = const {},
  });

  final Family family;

  /// Every event in the family's ledger.
  final List<LedgerEvent> events;
  final LedgerState state;
  final ChainVerification verification;

  /// When the export was made (device time; the ledger itself only uses
  /// server time).
  final DateTime exportedAt;

  /// Fairtrail's signature over this ledger's fingerprint.
  final RecordCertificate certificate;

  /// Receipt bytes by storage path. A path with no entry could not be fetched.
  final Map<String, Uint8List> receipts;
}
