import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/molecules/expense_row.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/routing/app_router.dart';
import '../../../domain/models/expense.dart';
import '../../../domain/models/family.dart';
import '../../../domain/services/money.dart';
import '../../auth/application/auth_providers.dart';
import '../../expenses/application/expense_providers.dart';
import '../../balance/presentation/balance_section.dart';
import '../../export/presentation/export_pdf_action.dart';
import '../../family/application/family_providers.dart';
import '../../invite/presentation/invite_section.dart';
import '../../recurring/presentation/recurring_section.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../notifications/presentation/notifications_banner.dart';

/// Home: the family's expenses, newest first, with a button to log another.
/// Balance, approvals and invites land here next.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyProvider).value;
    final ledger = ref.watch(ledgerStateProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fairtrail'),
        actions: [
          if (family != null)
            IconButton(
              tooltip: 'Search history',
              onPressed: () => context.push(AppRoutes.search),
              icon: const Icon(Icons.search),
            ),
          if (family != null) const ExportPdfAction(),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              await ref
                  .read(notificationsControllerProvider.notifier)
                  .unregisterThisDevice();
              await ref.read(authRepositoryProvider).signOut();
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: family == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push(AppRoutes.addExpense),
              icon: const Icon(Icons.add),
              label: const Text('Add expense'),
            ),
      body: family == null
          ? const SizedBox.shrink()
          : RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(familyProvider);
                ref.invalidate(ledgerStateProvider);
                await ref.read(ledgerStateProvider.future);
              },
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your family', style: theme.textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Children: '
                          '${family.children.map((c) => c.name).join(', ')}',
                        ),
                        Text(
                          'Split: ${family.defaultSplitA}/'
                          '${100 - family.defaultSplitA}',
                        ),
                      ],
                    ),
                  ),
                  const NotificationsBanner(),
                  const InviteSection(),
                  const BalanceSection(),
                  const RecurringSection(),
                  ...ledger.when(
                    data: (state) => _expenses(context, family, state.expenses),
                    loading: () => const [
                      Padding(
                        padding: EdgeInsets.all(AppSpacing.xl),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ],
                    error: (_, _) => [
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          children: [
                            const Text('Could not load expenses.'),
                            TextButton(
                              onPressed: () =>
                                  ref.invalidate(ledgerStateProvider),
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  List<Widget> _expenses(
    BuildContext context,
    Family family,
    List<Expense> expenses,
  ) {
    if (expenses.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: Text('No expenses yet. Tap "Add expense" to log the first.'),
        ),
      ];
    }
    return [
      for (final e in expenses.reversed)
        ExpenseRow(
          title: e.current.description ?? e.current.categoryName,
          subtitle:
              '${_childName(family, e.current.childId)} · '
              '${_formatDate(e.current.date)}',
          amount: formatMinor(e.current.amountMinor, e.current.currency),
          status: _statusLabel(e.status),
          hasReceipt: e.current.receiptPath != null,
          onTap: () => context.push(AppRoutes.expenseDetail(e.id)),
        ),
    ];
  }
}

String _childName(Family family, String id) {
  for (final c in family.children) {
    if (c.id == id) return c.name;
  }
  return 'Unknown child';
}

String _formatDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

String _statusLabel(ExpenseStatus s) => switch (s) {
  ExpenseStatus.pending => 'Pending',
  ExpenseStatus.approved => 'Approved',
  ExpenseStatus.disputed => 'Disputed',
  ExpenseStatus.paid => 'Paid',
};
