import 'package:fairtrail/domain/services/ledger_fold.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/balance/application/balance_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ProviderContainer container(String? userId) {
    final c = ProviderContainer(
      overrides: [
        authUserIdProvider.overrideWith((ref) => Stream.value(userId)),
        ledgerStateProvider.overrideWith(
          (ref) async => const LedgerState(expenses: [], ignored: []),
        ),
      ],
    );
    addTearDown(c.dispose);
    c.listen(balanceSummaryProvider, (_, _) {});
    return c;
  }

  test(
    'stays loading while the viewer id is unknown, never "you owe"',
    () async {
      final c = container(null);
      await c.read(ledgerStateProvider.future);
      await c.read(authUserIdProvider.future);
      expect(c.read(balanceSummaryProvider).isLoading, isTrue);
      expect(c.read(balanceSummaryProvider).hasValue, isFalse);
    },
  );

  test('resolves once the viewer id is known', () async {
    final c = container('user-1');
    await c.read(ledgerStateProvider.future);
    await c.read(authUserIdProvider.future);
    expect(c.read(balanceSummaryProvider).value?.isEmpty, isTrue);
  });
}
