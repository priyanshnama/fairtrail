import 'dart:typed_data';

import '../../../domain/events/hash_chain.dart';
import '../../../domain/models/family.dart';
import '../../../domain/services/ledger_fold.dart';
import '../../expenses/data/ledger_repository.dart';
import '../data/receipt_store.dart';
import 'export_data.dart';
import 'pdf_export_builder.dart';

/// Gathers a family's ledger and receipts and builds the export PDF.
class ExportService {
  ExportService({
    required this.ledger,
    required this.receipts,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final LedgerRepository ledger;
  final ReceiptStore receipts;
  final DateTime Function() _now;

  Future<Uint8List> build(Family family) async {
    final events = await ledger.fetchEvents(family.id);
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
        verification: verifyChain(events),
        exportedAt: _now().toUtc(),
        receipts: fetched,
      ),
    );
  }
}
