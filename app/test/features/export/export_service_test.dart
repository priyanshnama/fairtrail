import 'dart:typed_data';

import 'package:fairtrail/domain/models/family.dart';
import 'package:fairtrail/features/export/application/export_service.dart';
import 'package:fairtrail/features/export/data/certificate_repository.dart';
import 'package:fairtrail/features/export/data/receipt_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';

const _family = Family(
  id: 'fam-1',
  defaultSplitA: 50,
  children: [Child(id: 'c0', name: 'Ava')],
  members: [FamilyMember(userId: 'user-1', role: ParentRole.parentA)],
);

class _NoReceipts implements ReceiptStore {
  @override
  Future<Uint8List?> download(String path) async => null;
}

void main() {
  late FakeLedgerRepository ledger;
  late FakeCertificateRepository certs;
  late ExportService service;

  setUp(() {
    ledger = FakeLedgerRepository()..events.addAll(chainedEvents('fam-1'));
    certs = FakeCertificateRepository(ledger);
    service = ExportService(
      ledger: ledger,
      receipts: _NoReceipts(),
      certificates: certs,
    );
  });

  test(
    'asks for a certificate for the head it just read, then builds',
    () async {
      final bytes = await service.build(_family);
      expect(certs.requested, [2]);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    },
  );

  test(
    'the head is the newest entry even when rows arrive newest-first',
    () async {
      // The Supabase client returns rows newest-first unless told otherwise.
      // Found on a real phone: the app asked to certify entry 1 of 3.
      final newestFirst = chainedEvents('fam-1', count: 3).reversed.toList();
      ledger.events
        ..clear()
        ..addAll(newestFirst);
      final bytes = await service.build(_family);
      expect(certs.requested, [3]);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    },
  );

  test(
    'if the ledger moved on, reads again once and certifies the new head',
    () async {
      certs.failOnce = const StaleHeadException(3);
      ledger.events
        ..clear()
        ..addAll(chainedEvents('fam-1', count: 3));
      await service.build(_family);
      expect(certs.requested, [3, 3]);
    },
  );

  test('a ledger that keeps moving gives up instead of looping', () async {
    certs.failAlways = const StaleHeadException(9);
    await expectLater(
      service.build(_family),
      throwsA(isA<StaleHeadException>()),
    );
    expect(certs.requested, hasLength(2));
  });

  test('a free family is refused and no PDF is produced', () async {
    certs.failAlways = const PlanRequiredException();
    await expectLater(
      service.build(_family),
      throwsA(isA<PlanRequiredException>()),
    );
  });

  test('a certificate for a different fingerprint is refused', () async {
    final other = FakeLedgerRepository()
      ..events.addAll(chainedEvents('fam-1', count: 2));
    other.events[1] = chainedEvents('fam-9', count: 2)[1]; // different hash
    final bad = ExportService(
      ledger: ledger,
      receipts: _NoReceipts(),
      certificates: FakeCertificateRepository(other),
    );
    await expectLater(bad.build(_family), throwsStateError);
  });

  test('an empty ledger has nothing to export', () async {
    ledger.events.clear();
    await expectLater(service.build(_family), throwsStateError);
  });
}
