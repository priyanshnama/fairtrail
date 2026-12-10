import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/organisms/event_trail.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/routing/app_router.dart';
import '../../../domain/events/event_type.dart';
import '../../../domain/models/expense.dart';
import '../../../domain/models/expense_category.dart';
import '../../../domain/models/family.dart';
import '../../../domain/services/money.dart';
import '../../../domain/services/version_diff.dart';
import '../../auth/application/auth_providers.dart';
import '../../family/application/family_providers.dart';
import '../application/expense_providers.dart';

/// One expense: current values, receipt, and its full event trail. Corrections
/// add new versions; the original stays listed and nothing is ever edited.
class ExpenseDetailPage extends ConsumerWidget {
  const ExpenseDetailPage({super.key, required this.expenseId});

  final String expenseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyProvider).value;
    final userId = ref.watch(authUserIdProvider).value;
    final ledger = ref.watch(ledgerStateProvider);
    final theme = Theme.of(context);

    Widget body;
    Expense? expense;
    if (family == null || userId == null) {
      body = const SizedBox.shrink();
    } else {
      body = ledger.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Could not load this expense.'),
              TextButton(
                onPressed: () => ref.invalidate(ledgerStateProvider),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
        data: (state) {
          for (final e in state.expenses) {
            if (e.id == expenseId) expense = e;
          }
          final e = expense;
          if (e == null) return const Center(child: Text('Expense not found.'));
          return _Body(expense: e, family: family, userId: userId);
        },
      );
    }

    final canCorrect =
        expense != null &&
        expense!.payerId == userId &&
        expense!.status != ExpenseStatus.paid;

    return Scaffold(
      appBar: AppBar(title: const Text('Expense')),
      floatingActionButton: canCorrect
          ? FloatingActionButton.extended(
              onPressed: () =>
                  context.push(AppRoutes.correctExpense(expenseId)),
              icon: const Icon(Icons.edit_note),
              label: const Text('Correct'),
            )
          : null,
      body: SafeArea(
        child: DefaultTextStyle.merge(
          style: theme.textTheme.bodyMedium,
          child: body,
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.expense,
    required this.family,
    required this.userId,
  });

  final Expense expense;
  final Family family;
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final v = expense.current;
    final receipt = v.receiptPath;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(
          formatMinor(v.amountMinor, v.currency),
          style: theme.textTheme.headlineMedium,
        ),
        Text(_statusLabel(expense.status), style: theme.textTheme.titleSmall),
        if (expense.disputeReason != null)
          Text('Reason: ${expense.disputeReason}'),
        const SizedBox(height: AppSpacing.md),
        ..._valueLines(family, v, expense.payerId == userId),
        if (expense.wasCorrected) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Corrected ${expense.versions.length - 1} time(s). The original is '
            'kept below.',
            style: theme.textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('Receipt', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (receipt == null)
          const Text('No receipt attached.')
        else
          OutlinedButton.icon(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => ReceiptDialog(path: receipt),
            ),
            icon: const Icon(Icons.receipt_long),
            label: const Text('View receipt'),
          ),
        const SizedBox(height: AppSpacing.lg),
        Text('History', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        EventTrail(items: _trailItems(expense, family, userId)),
        const SizedBox(height: 96),
      ],
    );
  }
}

List<Widget> _valueLines(Family family, ExpenseVersion v, bool youPaid) => [
  Text(v.description ?? ExpenseCategory.fromWire(v.category).label),
  Text('Child: ${_childName(family, v.childId)}'),
  Text('Date: ${_formatDate(v.date)}'),
  Text('Category: ${ExpenseCategory.fromWire(v.category).label}'),
  Text(
    '${youPaid ? 'Payer' : 'Other parent (payer)'} covers '
    '${v.payerSharePercent}%',
  ),
];

/// Builds the trail from the expense's accepted events, oldest first.
List<EventTrailItem> _trailItems(Expense e, Family family, String userId) {
  final items = <EventTrailItem>[];
  var versionIndex = 0;
  for (final ev in e.events) {
    final details = <String>[];
    var title = _eventTitle(ev.type);
    if (ev.type == EventType.expenseCreated ||
        ev.type == EventType.expenseCorrected) {
      final v = e.versions[versionIndex];
      if (ev.type == EventType.expenseCreated) {
        details.add(
          '${formatMinor(v.amountMinor, v.currency)} · '
          '${ExpenseCategory.fromWire(v.category).label}',
        );
        if (e.wasCorrected) title = 'Created (original)';
      } else {
        final prev = e.versions[versionIndex - 1];
        final changed = changedFields(prev, v).map(_fieldLabel).join(', ');
        details.add(
          'Now ${formatMinor(v.amountMinor, v.currency)} '
          '(was ${formatMinor(prev.amountMinor, prev.currency)}). '
          'Changed: ${changed.isEmpty ? 'nothing' : changed}. '
          'The earlier version stays on record.',
        );
      }
      versionIndex++;
    } else if (ev.type == EventType.disputed) {
      final reason = ev.payloadMap['reason'];
      if (reason is String) details.add('Reason: $reason');
    }
    items.add(
      EventTrailItem(
        title: title,
        actor: ev.actorId == userId ? 'You' : 'Other parent',
        timestamp: _formatTimestamp(ev.createdAt),
        details: details,
      ),
    );
  }
  return items;
}

String _eventTitle(EventType t) => switch (t) {
  EventType.expenseCreated => 'Created',
  EventType.expenseCorrected => 'Corrected',
  EventType.approved => 'Approved',
  EventType.disputed => 'Disputed',
  EventType.markedPaid => 'Marked paid',
};

String _fieldLabel(ExpenseField f) => switch (f) {
  ExpenseField.amount => 'amount',
  ExpenseField.currency => 'currency',
  ExpenseField.date => 'date',
  ExpenseField.child => 'child',
  ExpenseField.category => 'category',
  ExpenseField.description => 'note',
  ExpenseField.split => 'split',
  ExpenseField.receipt => 'receipt',
};

String _statusLabel(ExpenseStatus s) => switch (s) {
  ExpenseStatus.pending => 'Pending',
  ExpenseStatus.approved => 'Approved',
  ExpenseStatus.disputed => 'Disputed',
  ExpenseStatus.paid => 'Paid',
};

String _childName(Family family, String id) {
  for (final c in family.children) {
    if (c.id == id) return c.name;
  }
  return 'Unknown child';
}

String _two(int n) => n.toString().padLeft(2, '0');

String _formatDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// Server time, shown in UTC so it reads the same for both parents.
String _formatTimestamp(DateTime t) {
  final u = t.toUtc();
  return '${_formatDate(u)} ${_two(u.hour)}:${_two(u.minute)} UTC';
}

class ReceiptDialog extends ConsumerWidget {
  const ReceiptDialog({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(receiptUrlProvider(path));
    return Dialog(
      child: SizedBox(
        height: 420,
        child: url.when(
          data: (u) => InteractiveViewer(child: Image.network(u)),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => const Center(child: Text('Could not load receipt.')),
        ),
      ),
    );
  }
}
