import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:fairtrail/features/billing/application/billing_controller.dart';
import 'package:fairtrail/features/billing/presentation/paywall_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_billing_store.dart';

Future<void> _pump(WidgetTester t, {required bool debugTools}) async {
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        billingStoreProvider.overrideWithValue(FakeBillingStore()),
        debugToolsEnabledProvider.overrideWithValue(debugTools),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const PaywallPage()),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('no test unlock button when debug tools are off', (t) async {
    await _pump(t, debugTools: false);
    expect(find.byKey(const Key('test-unlock-export')), findsNothing);
    expect(find.textContaining('Test: export'), findsNothing);
    expect(find.textContaining('Debug builds only'), findsNothing);
  });

  testWidgets('test unlock button appears only when debug tools are on', (
    t,
  ) async {
    await _pump(t, debugTools: true);
    expect(find.byKey(const Key('test-unlock-export')), findsOneWidget);
  });

  test('debug tools default to kDebugMode', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(debugToolsEnabledProvider), kDebugMode);
  });
}
