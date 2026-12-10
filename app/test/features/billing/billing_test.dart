import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:fairtrail/features/billing/application/billing_controller.dart';
import 'package:fairtrail/features/billing/application/play_billing_export_access.dart';
import 'package:fairtrail/features/billing/data/billing_store.dart';
import 'package:fairtrail/features/billing/presentation/paywall_page.dart';
import 'package:fairtrail/features/export/application/export_access.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_billing_store.dart';

void main() {
  ProviderContainer make(FakeBillingStore store) {
    final c = ProviderContainer(
      overrides: [
        billingStoreProvider.overrideWithValue(store),
        exportAccessProvider.overrideWith(playBillingExportAccessFactory),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('export access', () {
    test('blocked with nothing owned', () async {
      final c = make(FakeBillingStore());
      expect(await c.read(exportAccessProvider).canExport(), isFalse);
    });

    test('single export: allowed once, then credit is consumed', () async {
      final store = FakeBillingStore();
      final c = make(store);
      final access = c.read(exportAccessProvider);
      final ctrl = c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.buy(BillingIds.exportSingle);
      await settle();
      expect(await access.canExport(), isTrue);
      await access.recordExport();
      expect(store.consumed, hasLength(1));
      expect(await access.canExport(), isFalse);
    });

    test('Pro is unlimited and never consumes', () async {
      final store = FakeBillingStore()
        ..owned.add(
          const StorePurchase(id: 's1', productId: BillingIds.proYearly),
        );
      final c = make(store);
      final access = c.read(exportAccessProvider);
      expect(await access.canExport(), isTrue);
      await access.recordExport();
      await access.recordExport();
      expect(store.consumed, isEmpty);
      expect(await access.canExport(), isTrue);
    });

    test(
      'unused credit and Pro come back after a reinstall (restore)',
      () async {
        final store = FakeBillingStore()
          ..owned.add(
            const StorePurchase(id: 'c1', productId: BillingIds.exportSingle),
          );
        final c = make(store); // fresh app, same store
        expect(await c.read(exportAccessProvider).canExport(), isTrue);
      },
    );

    test('store unavailable means no export, with a message', () async {
      final c = make(FakeBillingStore()..available = false);
      expect(await c.read(exportAccessProvider).canExport(), isFalse);
      final s = c.read(billingControllerProvider);
      expect(s.available, isFalse);
      expect(s.message, isNotNull);
    });

    test('load failure is handled, not thrown', () async {
      final c = make(FakeBillingStore()..failLoad = true);
      expect(await c.read(exportAccessProvider).canExport(), isFalse);
      expect(c.read(billingControllerProvider).available, isFalse);
    });
  });

  group('purchase states', () {
    test('pending then completed', () async {
      final store = FakeBillingStore()
        ..nextBuy = (_) => const StorePending(BillingIds.exportSingle);
      final c = make(store);
      final ctrl = c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.buy(BillingIds.exportSingle);
      await settle();
      expect(c.read(billingControllerProvider).status, BillingStatus.pending);
      expect(c.read(billingControllerProvider).entitlement.canExport, isFalse);

      store.owned.add(
        const StorePurchase(id: 'x', productId: BillingIds.exportSingle),
      );
      store.nextBuy = null;
      // Play delivers the finished purchase later on the same stream.
      await ctrl.restore();
      expect(c.read(billingControllerProvider).entitlement.canExport, isTrue);
    });

    test('cancel is silent', () async {
      final store = FakeBillingStore()..nextBuy = (_) => const StoreCancelled();
      final c = make(store);
      final ctrl = c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.buy(BillingIds.proMonthly);
      await settle();
      final s = c.read(billingControllerProvider);
      expect(s.status, BillingStatus.ready);
      expect(s.message, isNull);
      expect(s.entitlement.canExport, isFalse);
    });

    test('store error shows a message', () async {
      final store = FakeBillingStore()
        ..nextBuy = (_) => const StoreFailed('Payment declined.');
      final c = make(store);
      final ctrl = c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.buy(BillingIds.proMonthly);
      await settle();
      expect(c.read(billingControllerProvider).message, 'Payment declined.');
    });

    test('buy that throws returns to ready with a message', () async {
      final c = make(FakeBillingStore()..failBuy = true);
      final ctrl = c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.buy(BillingIds.proMonthly);
      final s = c.read(billingControllerProvider);
      expect(s.status, BillingStatus.ready);
      expect(s.message, isNotNull);
    });

    test('restore with nothing owned says so', () async {
      final c = make(FakeBillingStore());
      final ctrl = c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.restore();
      expect(c.read(billingControllerProvider).message, contains('No earlier'));
    });
  });

  group('PaywallPage', () {
    Future<void> pump(
      WidgetTester t,
      FakeBillingStore store, {
      bool dark = false,
    }) async {
      t.view.physicalSize = const Size(800, 2000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        ProviderScope(
          overrides: [billingStoreProvider.overrideWithValue(store)],
          child: MaterialApp(
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: const PaywallPage(),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('shows the three options with store prices', (t) async {
      await pump(t, FakeBillingStore());
      expect(find.text(r'$4.99'), findsOneWidget);
      expect(find.text(r'$3.99 / month'), findsOneWidget);
      expect(find.text(r'$29.99 / year'), findsOneWidget);
      expect(find.textContaining('free'), findsWidgets);
      expect(find.textContaining('court'), findsNothing);
      expect(find.textContaining('admissible'), findsNothing);
    });

    testWidgets('buying one export shows the credit note', (t) async {
      final store = FakeBillingStore();
      await pump(t, store);
      await t.tap(find.text('One export'));
      await t.pumpAndSettle();
      await t.tap(find.text('Buy one export'));
      await t.pumpAndSettle();
      expect(store.bought, [BillingIds.exportSingle]);
      expect(find.textContaining('1 export credit'), findsOneWidget);
      expect(find.text('One export'), findsNothing);
    });

    testWidgets('Pro hides purchase options', (t) async {
      final store = FakeBillingStore()
        ..owned.add(
          const StorePurchase(id: 's', productId: BillingIds.proMonthly),
        );
      await pump(t, store);
      expect(find.textContaining('Pro is active'), findsOneWidget);
      expect(find.textContaining('Continue with'), findsNothing);
    });

    testWidgets('unavailable store disables buying and explains', (t) async {
      await pump(t, FakeBillingStore()..available = false);
      expect(find.byKey(const Key('billing-message')), findsOneWidget);
      final btn = t.widget<PillButton>(
        find.widgetWithText(PillButton, 'Continue with Pro, yearly'),
      );
      expect(btn.onPressed, isNull);
    });

    testWidgets('yearly is preselected; choosing monthly buys monthly', (
      t,
    ) async {
      final store = FakeBillingStore();
      await pump(t, store);
      expect(find.text('Best value'), findsOneWidget);
      expect(find.text('Continue with Pro, yearly'), findsOneWidget);
      await t.tap(find.text('Pro, monthly'));
      await t.pumpAndSettle();
      await t.tap(find.text('Continue with Pro, monthly'));
      await t.pumpAndSettle();
      expect(store.bought, [BillingIds.proMonthly]);
    });

    testWidgets('renders in dark mode without overflow', (t) async {
      await pump(t, FakeBillingStore(), dark: true);
      expect(find.text('Restore purchases'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
