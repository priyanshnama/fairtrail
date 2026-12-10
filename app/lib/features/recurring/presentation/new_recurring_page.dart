import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/design_system/atoms/app_text_field.dart';
import '../../../core/design_system/atoms/pill_button.dart';
import '../../../core/design_system/molecules/form_field_card.dart';
import '../../../core/design_system/organisms/split_picker.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../domain/models/expense_category.dart';
import '../../../domain/models/recurring_template.dart';
import '../../../domain/services/money.dart';
import '../../auth/application/auth_providers.dart';
import '../../family/application/family_providers.dart';
import '../application/recurring_providers.dart';

/// Creates a recurring template. Saving appends one entry; it does not log an
/// expense. The first reminder asks for the notification permission.
class NewRecurringPage extends ConsumerStatefulWidget {
  const NewRecurringPage({super.key});

  @override
  ConsumerState<NewRecurringPage> createState() => _NewRecurringPageState();
}

class _NewRecurringPageState extends ConsumerState<NewRecurringPage> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _currency = supportedCurrencies.first;
  String? _childId;
  String? _payerId;
  ExpenseCategory _category = ExpenseCategory.school;
  Cadence _cadence = Cadence.monthly;
  int _day = 1;
  int? _share;
  bool _busy = false;
  String? _error;

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final family = ref.read(familyProvider).value;
    final userId = ref.read(authUserIdProvider).value;
    if (family == null || userId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final payer = _payerId ?? userId;
      // The share is the payer's. The picker shows the creator's own share.
      final mine = _share ?? family.shareFor(userId);
      final payerShare = payer == userId ? mine : 100 - mine;
      final id = const Uuid().v4();
      final note = _note.text.trim();
      await ref
          .read(recurringRepositoryProvider)
          .append(
            id: id,
            templateId: id,
            familyId: family.id,
            createdBy: userId,
            ended: false,
            payerId: payer,
            amountMinor: parseAmountMinor(_amount.text)!,
            currency: _currency,
            childId: _childId ?? family.children.first.id,
            category: _category.wire,
            description: note.isEmpty ? null : note,
            payerSharePercent: payerShare,
            cadence: _cadence,
            day: _day,
            startDate: ref.read(todayProvider),
          );
      // Reminders need the notification permission; ask now, once.
      await ref.read(reminderSchedulerProvider).requestPermission();
      ref.invalidate(recurringTemplatesProvider);
      if (mounted) context.pop();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyProvider).value;
    final userId = ref.watch(authUserIdProvider).value;
    final theme = Theme.of(context);
    final p = context.palette;
    if (family == null || userId == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final payer = _payerId ?? userId;
    final mine = _share ?? family.shareFor(userId);

    return Scaffold(
      appBar: AppBar(title: const Text('New recurring expense')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: _amount,
                      label: 'Amount',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        return parseAmountMinor(v) == null
                            ? 'Enter an amount like 25.50'
                            : null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  SizedBox(
                    width: 110,
                    child: DropdownButtonFormField<String>(
                      key: const Key('currency'),
                      initialValue: _currency,
                      decoration: const InputDecoration(labelText: 'Currency'),
                      items: [
                        for (final c in supportedCurrencies)
                          DropdownMenuItem(value: c, child: Text(c)),
                      ],
                      onChanged: (v) => setState(() => _currency = v!),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (family.children.length > 1) ...[
                DropdownButtonFormField<String>(
                  key: const Key('child'),
                  initialValue: _childId ?? family.children.first.id,
                  decoration: const InputDecoration(labelText: 'Child'),
                  items: [
                    for (final c in family.children)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (v) => setState(() => _childId = v),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              FormFieldCard(
                label: 'Category',
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final c in ExpenseCategory.values)
                        ChoiceChip(
                          label: Text(c.label),
                          selected: _category == c,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(controller: _note, label: 'Note (optional)'),
              const SizedBox(height: AppSpacing.lg),
              FormFieldCard(
                label: 'Repeats',
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: SegmentedButton<Cadence>(
                    segments: const [
                      ButtonSegment(
                        value: Cadence.weekly,
                        label: Text('Weekly'),
                      ),
                      ButtonSegment(
                        value: Cadence.monthly,
                        label: Text('Monthly'),
                      ),
                    ],
                    selected: {_cadence},
                    onSelectionChanged: (s) => setState(() {
                      _cadence = s.first;
                      _day = 1;
                    }),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<int>(
                key: ValueKey('day-${_cadence.wire}'),
                initialValue: _day,
                decoration: InputDecoration(
                  labelText: _cadence == Cadence.weekly
                      ? 'Weekday'
                      : 'Day of month',
                  helperText: _cadence == Cadence.monthly
                      ? 'Days past the end of a short month use its last day.'
                      : null,
                ),
                items: _cadence == Cadence.weekly
                    ? [
                        for (var d = 1; d <= 7; d++)
                          DropdownMenuItem(
                            value: d,
                            child: Text(_weekdays[d - 1]),
                          ),
                      ]
                    : [
                        for (var d = 1; d <= 31; d++)
                          DropdownMenuItem(value: d, child: Text('$d')),
                      ],
                onChanged: (v) => setState(() => _day = v!),
              ),
              if (family.members.length > 1) ...[
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  key: const Key('payer'),
                  initialValue: payer,
                  decoration: const InputDecoration(labelText: 'Who pays'),
                  items: [
                    for (final m in family.members)
                      DropdownMenuItem(
                        value: m.userId,
                        child: Text(m.userId == userId ? 'Me' : 'Other parent'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _payerId = v),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              FormFieldCard(
                label: 'Split',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SplitPicker(
                      yourShare: mine,
                      onChanged: (v) => setState(() => _share = v),
                    ),
                    Text(
                      'You cover $mine% and the other parent covers '
                      '${100 - mine}%.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Nothing is logged automatically. The person who pays gets a '
                'reminder and confirms each expense, with its receipt.',
                style: theme.textTheme.bodySmall,
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  _error!,
                  style: theme.textTheme.bodyMedium?.copyWith(color: p.danger),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              PillButton(
                label: 'Save',
                busy: _busy,
                variant: PillButtonVariant.amber,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
