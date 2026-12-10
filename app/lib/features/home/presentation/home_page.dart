import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/category_tile.dart';
import '../../../core/design_system/atoms/status_pill.dart';
import '../../../core/design_system/molecules/expense_card.dart';
import '../../../core/design_system/molecules/quick_action.dart';
import '../../../core/design_system/molecules/section_header.dart';
import '../../../core/design_system/organisms/app_bottom_bar.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../core/routing/app_router.dart';
import '../../../domain/models/expense.dart';
import '../../../domain/models/family.dart';
import '../../../domain/services/money.dart';
import '../../auth/application/auth_providers.dart';
import '../../balance/presentation/balance_section.dart';
import '../../expenses/application/expense_providers.dart';
import '../../export/presentation/export_pdf_action.dart';
import '../../family/application/family_providers.dart';
import '../../invite/presentation/invite_section.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../notifications/presentation/notifications_banner.dart';
import '../../recurring/presentation/recurring_section.dart';

/// How many expenses the "Recent" list shows; "See all" opens search.
const _recentCount = 5;

/// Home: balance hero, invite prompt, quick actions and the latest expenses,
/// with the raised add button in the bottom bar.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyProvider).value;
    final ledger = ref.watch(ledgerStateProvider);
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.ground,
      bottomNavigationBar: family == null
          ? null
          : AppBottomBar(
              items: const [
                BottomBarItem(icon: Icons.home_rounded, label: 'Home'),
                BottomBarItem(icon: Icons.event_repeat, label: 'Recurring'),
                BottomBarItem(icon: Icons.search, label: 'Search'),
                BottomBarItem(icon: Icons.settings_outlined, label: 'Settings'),
              ],
              currentIndex: 0,
              onSelected: (i) {
                switch (i) {
                  case 1:
                    context.push(AppRoutes.recurring);
                  case 2:
                    context.push(AppRoutes.search);
                  case 3:
                    context.push(AppRoutes.settings);
                }
              },
              onAdd: () => context.push(AppRoutes.addExpense),
            ),
      body: SafeArea(
        bottom: false,
        child: family == null
            ? const SizedBox.shrink()
            : RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(familyProvider);
                  ref.invalidate(ledgerStateProvider);
                  await ref.read(ledgerStateProvider.future);
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    AppSpacing.md,
                    AppSpacing.gutter,
                    AppSpacing.xl,
                  ),
                  children: [
                    _Header(family: family),
                    const SizedBox(height: AppSpacing.md),
                    const NotificationsBanner(),
                    BalanceSection(
                      chips: [
                        if (ledger.value case final s?)
                          '${s.expenses.length} '
                              '${s.expenses.length == 1 ? 'expense' : 'expenses'}',
                        'Split ${family.defaultSplitA}/'
                            '${100 - family.defaultSplitA}',
                      ],
                    ),
                    const InviteSection(),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Tooltip(
                            message: 'Search history',
                            child: QuickAction(
                              icon: Icons.search,
                              label: 'Search',
                              onTap: () => context.push(AppRoutes.search),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: ExportPdfAction(asQuickAction: true),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: QuickAction(
                            icon: Icons.event_repeat,
                            label: 'Recurring',
                            onTap: () => context.push(AppRoutes.recurring),
                          ),
                        ),
                      ],
                    ),
                    const RecurringSection(),
                    const SizedBox(height: AppSpacing.lg),
                    SectionHeader(
                      title: 'Recent',
                      actionLabel: 'See all',
                      onAction: () => context.push(AppRoutes.search),
                    ),
                    const SizedBox(height: 10),
                    ...ledger.when(
                      data: (state) =>
                          _expenses(context, family, state.expenses),
                      loading: () => const [
                        Padding(
                          padding: EdgeInsets.all(AppSpacing.xl),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      ],
                      error: (_, _) => [
                        _Message(
                          text: 'Could not load expenses.',
                          actionLabel: 'Try again',
                          onAction: () => ref.invalidate(ledgerStateProvider),
                        ),
                      ],
                    ),
                  ],
                ),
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
      return const [_Message(text: 'No expenses yet. Tap + to log the first.')];
    }
    return [
      for (final e in expenses.reversed.take(_recentCount))
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ExpenseCard(
            title: e.current.description ?? e.current.categoryName,
            subtitle:
                '${e.current.categoryName} · '
                '${_childName(family, e.current.childId)} · '
                '${_formatDate(e.current.date)}',
            amount: formatMinor(e.current.amountMinor, e.current.currency),
            status: _statusKind(e.status),
            hasReceipt: e.current.receiptPath != null,
            categoryIcon: CategoryStyle.forWire(e.current.category).icon,
            categoryTone: CategoryStyle.forWire(e.current.category).tone,
            onTap: () => context.push(AppRoutes.expenseDetail(e.id)),
          ),
        ),
    ];
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.family});

  final Family family;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final names = family.children.map((c) => c.name).join(' & ');
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting(DateTime.now().hour),
                style: AppText.label.copyWith(color: p.muted),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                names.isEmpty ? 'Your expenses' : "$names's expenses",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.title.copyWith(color: p.ink),
              ),
            ],
          ),
        ),
        _RoundIconButton(
          tooltip: 'Settings',
          icon: Icons.settings_outlined,
          onTap: () => context.push(AppRoutes.settings),
        ),
        const SizedBox(width: AppSpacing.sm),
        _RoundIconButton(
          tooltip: 'Sign out',
          icon: Icons.logout,
          onTap: () async {
            await ref
                .read(notificationsControllerProvider.notifier)
                .unregisterThisDevice();
            await ref.read(authRepositoryProvider).signOut();
          },
        ),
      ],
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: p.card,
        shape: CircleBorder(side: BorderSide(color: p.hairline)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 20, color: p.ink),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.actionLabel, this.onAction});

  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: p.muted),
          ),
          if (actionLabel != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

String _greeting(int hour) => hour < 12
    ? 'Good morning'
    : hour < 18
    ? 'Good afternoon'
    : 'Good evening';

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

StatusKind _statusKind(ExpenseStatus s) => switch (s) {
  ExpenseStatus.pending => StatusKind.pending,
  ExpenseStatus.approved => StatusKind.approved,
  ExpenseStatus.disputed => StatusKind.disputed,
  ExpenseStatus.paid => StatusKind.paid,
};
