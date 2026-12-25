import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/pill_button.dart';
import '../../../core/design_system/molecules/expense_row.dart';
import '../../../core/design_system/molecules/filter_chip_row.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../core/routing/app_router.dart';
import '../../../domain/models/expense.dart';
import '../../../domain/models/expense_category.dart';
import '../../../domain/models/family.dart';
import '../../../domain/services/expense_search.dart';
import '../../../domain/services/money.dart';
import '../../auth/application/auth_providers.dart';
import '../../billing/presentation/plan_check.dart';
import '../../expenses/application/expense_providers.dart';
import '../../family/application/family_providers.dart';
import '../application/search_access.dart';

/// Search and filter the whole expense history, including values that
/// corrections replaced.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

enum _Payer { me, other }

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();
  String? _childId;
  String? _category;
  final _statuses = <ExpenseStatus>{};
  DateTimeRange? _range;
  _Payer? _payer;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _hasFilters =>
      _controller.text.trim().isNotEmpty ||
      _childId != null ||
      _category != null ||
      _statuses.isNotEmpty ||
      _range != null ||
      _payer != null;

  void _clear() => setState(() {
    _controller.clear();
    _childId = null;
    _category = null;
    _statuses.clear();
    _range = null;
    _payer = null;
  });

  Future<void> _pickRange() async {
    if (_range != null) {
      setState(() => _range = null);
      return;
    }
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) setState(() => _range = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Expenses')),
      body: switch (ref.watch(searchAccessProvider)) {
        SearchAccess.allowed => _body(context),
        SearchAccess.locked => _locked(context),
        SearchAccess.checking => const Center(
          child: CircularProgressIndicator(),
        ),
        SearchAccess.checkFailed => const Center(child: PlanCheckFailed()),
      },
    );
  }

  Widget _locked(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Searching your full history is part of Pro. Logging, receipts, '
            'balance and approvals stay free.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          PillButton(
            expand: false,
            variant: PillButtonVariant.amber,
            label: 'See Pro',
            onPressed: () => context.push(AppRoutes.paywall),
          ),
        ],
      ),
    ),
  );

  Widget _body(BuildContext context) {
    final family = ref.watch(familyProvider).value;
    final ledger = ref.watch(ledgerStateProvider);
    final me = ref.watch(authUserIdProvider).value;
    if (family == null || !ledger.hasValue) {
      if (ledger.hasError) {
        return const Center(child: Text('Could not load expenses.'));
      }
      return const Center(child: CircularProgressIndicator());
    }
    final expenses = ledger.requireValue.expenses;
    final names = {for (final c in family.children) c.id: c.name};
    final filter = ExpenseFilter(
      query: _controller.text,
      childId: _childId,
      category: _category,
      statuses: _statuses,
      from: _range?.start,
      to: _range?.end,
      payerId: _payer == _Payer.me ? me : null,
      notPayerId: _payer == _Payer.other ? me : null,
    );
    final results = searchExpenses(expenses, filter, childNames: names);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.sm,
            AppSpacing.gutter,
            AppSpacing.sm,
          ),
          child: TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Search note, category, child or amount',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        _chips(family),
        Expanded(
          child: expenses.isEmpty
              ? const _Message('No expenses yet. Nothing to search.')
              : results.isEmpty
              ? _Message(
                  'No expenses match.',
                  action: _hasFilters
                      ? TextButton(
                          onPressed: _clear,
                          child: const Text('Clear filters'),
                        )
                      : null,
                )
              : ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.gutter,
                        AppSpacing.md,
                        AppSpacing.gutter,
                        AppSpacing.sm,
                      ),
                      child: Text(
                        results.length == 1
                            ? '1 expense'
                            : '${results.length} expenses',
                        style: AppText.label.copyWith(
                          color: context.palette.muted,
                        ),
                      ),
                    ),
                    for (final r in results) _row(context, family, r),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _chips(Family family) => Column(
    children: [
      FilterChipRow(
        label: 'Status',
        options: [
          for (final s in ExpenseStatus.values)
            FilterChipOption(
              label: _statusLabel(s),
              selected: _statuses.contains(s),
            ),
        ],
        onTap: (i) => setState(() {
          final s = ExpenseStatus.values[i];
          _statuses.contains(s) ? _statuses.remove(s) : _statuses.add(s);
        }),
      ),
      if (family.children.length > 1)
        FilterChipRow(
          label: 'Child',
          options: [
            for (final c in family.children)
              FilterChipOption(label: c.name, selected: _childId == c.id),
          ],
          onTap: (i) => setState(() {
            final id = family.children[i].id;
            _childId = _childId == id ? null : id;
          }),
        ),
      FilterChipRow(
        label: 'Category',
        options: [
          for (final c in ExpenseCategory.values)
            FilterChipOption(label: c.label, selected: _category == c.wire),
        ],
        onTap: (i) => setState(() {
          final w = ExpenseCategory.values[i].wire;
          _category = _category == w ? null : w;
        }),
      ),
      FilterChipRow(
        label: 'Paid by',
        options: [
          FilterChipOption(label: 'Me', selected: _payer == _Payer.me),
          FilterChipOption(
            label: 'Other parent',
            selected: _payer == _Payer.other,
          ),
        ],
        onTap: (i) => setState(() {
          final p = _Payer.values[i];
          _payer = _payer == p ? null : p;
        }),
      ),
      FilterChipRow(
        label: 'Date',
        options: [
          FilterChipOption(
            label: _range == null
                ? 'Any date'
                : '${_formatDate(_range!.start)} to ${_formatDate(_range!.end)}',
            selected: _range != null,
          ),
        ],
        onTap: (_) => _pickRange(),
      ),
    ],
  );

  Widget _row(BuildContext context, Family family, ExpenseSearchResult r) {
    final e = r.expense;
    final c = e.current;
    final earlier = r.viaEarlierVersion
        ? '\nMatched an earlier value '
              '(${formatMinor(r.matched.amountMinor, r.matched.currency)}); '
              'corrected since'
        : '';
    return ExpenseRow(
      title: c.description ?? ExpenseCategory.fromWire(c.category).label,
      subtitle:
          '${_childName(family, c.childId)} · ${_formatDate(c.date)}$earlier',
      amount: formatMinor(c.amountMinor, c.currency),
      status: _statusLabel(e.status) + (e.wasCorrected ? ' · Corrected' : ''),
      hasReceipt: c.receiptPath != null,
      onTap: () => context.push(AppRoutes.expenseDetail(e.id)),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [Text(text), ?action],
      ),
    ),
  );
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
