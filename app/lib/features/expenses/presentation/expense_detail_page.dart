import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/status_pill.dart';
import '../../../core/design_system/molecules/receipt_tile.dart';
import '../../../core/design_system/organisms/event_trail.dart';
import '../../../core/design_system/organisms/expense_summary_card.dart';
import '../../../core/design_system/organisms/expense_actions.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../core/routing/app_router.dart';
import '../../../domain/events/event_type.dart';
import '../../../domain/events/expense_payload.dart';
import '../../../domain/models/expense.dart';
import '../../../domain/models/family.dart';
import '../../../domain/services/money.dart';
import '../../../domain/services/version_diff.dart';
import '../../auth/application/auth_providers.dart';
import '../../family/application/family_providers.dart';
import '../../guide/presentation/tip_slots.dart';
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
          Expense? e;
          for (final x in state.expenses) {
            if (x.id == expenseId) e = x;
          }
          if (e == null) return const Center(child: Text('Expense not found.'));
          return _Body(expense: e, family: family, userId: userId);
        },
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Expense')),
      body: SafeArea(
        child: DefaultTextStyle.merge(
          style: theme.textTheme.bodyMedium,
          child: body,
        ),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({
    required this.expense,
    required this.family,
    required this.userId,
  });

  final Expense expense;
  final Family family;
  final String userId;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  bool _busy = false;
  String? _error;
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(_Body oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new entry lands at the bottom of the history, which the buttons (and
    // the first-time tip) can push below the fold. Bring it into view so the
    // person sees what they just did.
    if (widget.expense.events.length > oldWidget.expense.events.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Expense get expense => widget.expense;
  Family get family => widget.family;
  String get userId => widget.userId;

  /// Appends a response event. The ledger is only ever added to.
  Future<void> _respond(EventType type, String payload) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(ledgerRepositoryProvider)
          .appendEvent(
            familyId: family.id,
            actorId: userId,
            type: type,
            refEventId: expense.id,
            payload: payload,
          );
      ref.invalidate(ledgerStateProvider);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _dispute() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _DisputeDialog(),
    );
    if (reason != null) {
      await _respond(EventType.disputed, buildDisputePayload(reason));
    }
  }

  Future<void> _markPaid() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark as paid?'),
        content: const Text(
          'This is recorded permanently and the expense can no longer be '
          'changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Mark paid'),
          ),
        ],
      ),
    );
    if (ok == true) await _respond(EventType.markedPaid, buildEmptyPayload());
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Only the other parent responds, and nothing changes once paid.
    final canRespond =
        expense.payerId != userId && expense.status != ExpenseStatus.paid;
    final canCorrect =
        expense.payerId == userId && expense.status != ExpenseStatus.paid;
    final v = expense.current;
    final receipt = v.receiptPath;
    final youPaid = expense.payerId == userId;
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.sm,
              AppSpacing.gutter,
              AppSpacing.lg,
            ),
            children: [
              ExpenseSummaryCard(
                overline:
                    '${v.categoryName} · ${_childName(family, v.childId)}',
                status: _statusKind(expense.status),
                amount: formatMinor(v.amountMinor, v.currency),
                title: v.description ?? v.categoryName,
                facts: [
                  _formatDate(v.date),
                  '${youPaid ? 'You cover' : 'Payer covers'} '
                      '${v.payerSharePercent}%',
                ],
              ),
              if (expense.wasCorrected)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    'Corrected ${expense.versions.length - 1} time(s). The '
                    'original is kept below.',
                    style: AppText.caption.copyWith(color: p.muted),
                  ),
                ),
              const SizedBox(height: 14),
              ReceiptTile(
                attached: receipt != null,
                onView: receipt == null
                    ? null
                    : () => showDialog<void>(
                        context: context,
                        builder: (_) => ReceiptDialog(path: receipt),
                      ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('History', style: AppText.section.copyWith(color: p.ink)),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Nothing here can be edited or deleted',
                style: AppText.caption.copyWith(color: p.muted),
              ),
              const SizedBox(height: 14),
              EventTrail(items: _trailItems(expense, family, userId)),
            ],
          ),
        ),
        if (canRespond || canCorrect || _error != null)
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.sm,
              AppSpacing.gutter,
              AppSpacing.md,
            ),
            color: p.ground,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      _error!,
                      style: AppText.body.copyWith(color: p.danger),
                    ),
                  ),
                if (canRespond) const ExpenseActionsTipSlot(),
                if (canRespond || canCorrect)
                  ExpenseActions(
                    busy: _busy,
                    onCorrect: canCorrect
                        ? () =>
                              context.push(AppRoutes.correctExpense(expense.id))
                        : null,
                    onApprove:
                        canRespond && expense.status != ExpenseStatus.approved
                        ? () =>
                              _respond(EventType.approved, buildEmptyPayload())
                        : null,
                    onDispute:
                        canRespond && expense.status != ExpenseStatus.disputed
                        ? _dispute
                        : null,
                    onMarkPaid: canRespond ? _markPaid : null,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

StatusKind _statusKind(ExpenseStatus s) => switch (s) {
  ExpenseStatus.pending => StatusKind.pending,
  ExpenseStatus.approved => StatusKind.approved,
  ExpenseStatus.disputed => StatusKind.disputed,
  ExpenseStatus.paid => StatusKind.paid,
};

/// Builds the trail from the expense's accepted events, oldest first.
List<EventTrailItem> _trailItems(Expense e, Family family, String userId) {
  final items = <EventTrailItem>[];
  var versionIndex = 0;
  for (final ev in e.events) {
    final details = <String>[];
    String? note;
    var title = _eventTitle(ev.type);
    if (ev.type == EventType.expenseCreated ||
        ev.type == EventType.expenseCorrected) {
      final v = e.versions[versionIndex];
      if (ev.type == EventType.expenseCreated) {
        details.add(
          '${formatMinor(v.amountMinor, v.currency)} · '
          '${v.categoryName}',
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
      if (reason is String) note = reason;
    }
    items.add(
      EventTrailItem(
        title: title,
        actor: ev.actorId == userId ? 'You' : 'Other parent',
        timestamp: _formatTimestamp(ev.createdAt),
        details: details,
        note: note,
        alert: ev.type == EventType.disputed,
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

class _DisputeDialog extends StatefulWidget {
  const _DisputeDialog();

  @override
  State<_DisputeDialog> createState() => _DisputeDialogState();
}

class _DisputeDialogState extends State<_DisputeDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Dispute this expense'),
    content: TextField(
      controller: _reason,
      autofocus: true,
      maxLines: 3,
      onChanged: (_) => setState(() {}),
      decoration: const InputDecoration(labelText: 'Reason (required)'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _reason.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _reason.text),
        child: const Text('Send dispute'),
      ),
    ],
  );
}
