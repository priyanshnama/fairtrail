import 'dart:typed_data';

import '../../../domain/events/hash_chain.dart';
import '../../../domain/events/ledger_event.dart';
import '../../../domain/models/record_certificate.dart';
import '../../../domain/models/family.dart';
import '../../../domain/services/ledger_fold.dart';
import '../../expenses/data/ledger_repository.dart';
import '../data/certificate_repository.dart';
import '../data/receipt_store.dart';
import 'export_data.dart';
import 'pdf_export_builder.dart';

/// Gathers a family's ledger and receipts and builds the export PDF.
class ExportService {
  ExportService({
    required this.ledger,
    required this.receipts,
    required this.certificates,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final LedgerRepository ledger;
  final ReceiptStore receipts;
  final CertificateRepository certificates;
  final DateTime Function() _now;

  /// Reads the ledger, has Fairtrail sign its current head, then builds the
  /// PDF. If events arrive between reading and signing, reads again once so the
  /// certificate always covers exactly the events listed.
  Future<Uint8List> build(Family family) async {
    for (var attempt = 0; ; attempt++) {
      // Oldest first, whatever order the repository returned: the head is the
      // highest sequence number, and the appendix must list entries 1..n.
      final events = (await ledger.fetchEvents(family.id)).toList()
        ..sort((a, b) => a.seq.compareTo(b.seq));
      if (events.isEmpty) throw StateError('nothing to export');
      final verification = verifyChain(events);
      if (!verification.isValid) throw StateError('ledger chain is broken');
      try {
        final certificate = await certificates.issue(
          familyId: family.id,
          headSeq: events.last.seq,
        );
        if (certificate.headHash != events.last.hash) {
          throw StateError('certificate does not match the ledger');
        }
        return await _build(family, events, verification, certificate);
      } on StaleHeadException {
        if (attempt >= 1) rethrow;
      }
    }
  }

  Future<Uint8List> _build(
    Family family,
    List<LedgerEvent> events,
    ChainVerification verification,
    RecordCertificate certificate,
  ) async {
    final state = foldLedger(events);

    final paths = <String>{
      for (final e in state.expenses)
        for (final v in e.versions)
          if (v.receiptPath != null) v.receiptPath!,
    };
    final fetched = <String, Uint8List>{};
    for (final p in paths) {
      final bytes = await receipts.download(p);
      if (bytes != null) fetched[p] = bytes;
    }

    return buildExportPdf(
      ExportData(
        family: family,
        events: events,
        state: state,
        verification: verification,
        certificate: certificate,
        exportedAt: _now().toUtc(),
        receipts: fetched,
      ),
    );
  }
}
