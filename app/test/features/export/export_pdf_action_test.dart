import 'package:fairtrail/features/billing/application/plan_providers.dart';

import 'dart:typed_data';

import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/export/application/export_access.dart';
import 'package:fairtrail/features/export/application/export_providers.dart';
import 'package:fairtrail/features/export/data/pdf_sharer.dart';
import 'package:fairtrail/features/export/data/receipt_store.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/billing/application/billing_controller.dart';
import 'package:fairtrail/features/billing/presentation/paywall_page.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_billing_store.dart';
import '../../support/fakes.dart';

class _FakeAccess implements ExportAccess {
  _FakeAccess(this.allowed);
  final bool allowed;

  @override
  Future<bool> canExport() async => allowed;
}

late FakeCertificateRepository certs;

class _FakeSharer implements PdfSharer {
  final shared = <({Uint8List bytes, String name})>[];
  bool fail = false;

  @override
  Future<void> share(Uint8List bytes, String fileName) async {
    if (fail) throw Exception('share failed');
    shared.add((bytes: bytes, name: fileName));
  }
}

class _NoReceipts implements ReceiptStore {
  @override
  Future<Uint8List?> download(String path) async => null;
}

Future<void> _pump(
  WidgetTester tester,
  _FakeAccess access,
  _FakeSharer sharer,
) async {
  final fam = FakeFamilyRepository();
  await fam.createFamily(splitA: 50, childNames: ['Ava']);
  final ledger = FakeLedgerRepository()..events.addAll(chainedEvents('fam-1'));
  certs = FakeCertificateRepository(ledger);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        certificateRepositoryProvider.overrideWithValue(certs),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(userId: 'user-1'),
        ),
        familyRepositoryProvider.overrideWithValue(fam),
        ledgerRepositoryProvider.overrideWithValue(ledger),
        receiptStoreProvider.overrideWithValue(_NoReceipts()),
        billingStoreProvider.overrideWithValue(FakeBillingStore()),
        familyPlanRepositoryProvider.overrideWithValue(
          FakeFamilyPlanRepository(),
        ),
        exportAccessProvider.overrideWithValue(access),
        pdfSharerProvider.overrideWithValue(sharer),
      ],
      child: const FairtrailApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('exports and shares when allowed', (tester) async {
    final access = _FakeAccess(true);
    final sharer = _FakeSharer();
    await _pump(tester, access, sharer);

    await tester.tap(find.byTooltip('Export PDF'));
    await tester.pumpAndSettle();

    expect(sharer.shared, hasLength(1));
    expect(sharer.shared.single.name, endsWith('.pdf'));
    expect(String.fromCharCodes(sharer.shared.single.bytes.take(5)), '%PDF-');
    // A certificate was requested for the ledger's current head.
    expect(certs.requested, [2]);
  });

  testWidgets('opens the paywall and does not export when not allowed', (
    tester,
  ) async {
    final access = _FakeAccess(false);
    final sharer = _FakeSharer();
    await _pump(tester, access, sharer);

    await tester.tap(find.byTooltip('Export PDF'));
    await tester.pumpAndSettle();

    expect(find.byType(PaywallPage), findsOneWidget);
    expect(sharer.shared, isEmpty);
    expect(certs.requested, isEmpty); // no signature for a free family
  });

  testWidgets('a certificate failure shows an error and shares nothing', (
    tester,
  ) async {
    final sharer = _FakeSharer();
    await _pump(tester, _FakeAccess(true), sharer);
    certs.failAlways = Exception('server');

    await tester.tap(find.byTooltip('Export PDF'));
    await tester.pumpAndSettle();

    expect(find.text('Could not export the PDF.'), findsOneWidget);
    expect(sharer.shared, isEmpty);
  });

  testWidgets('shows an error when sharing fails', (tester) async {
    final access = _FakeAccess(true);
    final sharer = _FakeSharer()..fail = true;
    await _pump(tester, access, sharer);

    await tester.tap(find.byTooltip('Export PDF'));
    await tester.pumpAndSettle();

    expect(find.text('Could not export the PDF.'), findsOneWidget);
  });
}
