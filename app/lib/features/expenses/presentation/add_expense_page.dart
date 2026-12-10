import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/app_button.dart';
import '../../../core/design_system/atoms/app_text_field.dart';
import '../../../core/design_system/organisms/split_picker.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../domain/events/expense_payload.dart';
import '../../../domain/models/expense_category.dart';
import '../../../domain/events/event_type.dart';
import '../../../domain/models/expense.dart';
import '../../../domain/models/family.dart';
import '../../../domain/services/money.dart';
import '../../../domain/models/recurring_template.dart';
import '../../../domain/services/recurring_schedule.dart';
import '../../auth/application/auth_providers.dart';
import '../../family/application/family_providers.dart';
import '../application/expense_providers.dart';
import '../data/receipt_image.dart';

/// Log a new expense with an optional receipt photo, or, when [correcting] is
/// given, add a correction to that expense (the original is never edited; a
/// new `expense_corrected` event is appended). On success the ledger is
/// refreshed and the page closes.
class AddExpensePage extends ConsumerStatefulWidget {
  const AddExpensePage({super.key, this.correcting, this.fromTemplate});

  final Expense? correcting;

  /// When set, the form is pre-filled from this recurring occurrence and the
  /// saved expense is tagged with the template and due date. Nothing is saved
  /// until the user confirms.
  final DueItem? fromTemplate;

  @override
  ConsumerState<AddExpensePage> createState() => _AddExpensePageState();
}

class _AddExpensePageState extends ConsumerState<AddExpensePage> {
  final _form = GlobalKey<FormState>();
  RecurringTemplate? get _tpl => widget.fromTemplate?.template;

  late final _amount = TextEditingController(
    text: _start != null
        ? _plainAmount(_start!.amountMinor)
        : _tpl == null
        ? null
        : _plainAmount(_tpl!.amountMinor),
  );
  late final _note = TextEditingController(
    text: _start != null ? _start!.description : _tpl?.description,
  );

  /// The version being corrected, used to prefill the form.
  ExpenseVersion? get _start => widget.correcting?.current;

  late String _currency =
      _start?.currency ?? _tpl?.currency ?? supportedCurrencies.first;
  late String? _childId = _start?.childId ?? _tpl?.childId;
  late CategoryRef _category = _start != null
      ? CategoryRef.resolve(_start!.category, label: _start!.categoryLabel)
      : _tpl != null
      ? CategoryRef.resolve(_tpl!.category)
      : CategoryRef.fixed(ExpenseCategory.school);

  /// Categories created in this form, not yet used by any saved expense.
  final _newCategories = <CategoryRef>[];
  // A recurring occurrence is dated on its due day, but never in the future.
  late DateTime _date =
      _start?.date ??
      (widget.fromTemplate == null
          ? _today()
          : _earlier(_localDate(widget.fromTemplate!.dueDate), _today()));
  late int? _share = _start?.payerSharePercent; // else see _defaultShare
  ReceiptImage? _receipt;
  bool _busy = false;
  String? _error;

  static DateTime _localDate(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime _earlier(DateTime a, DateTime b) => a.isBefore(b) ? a : b;

  /// The share the logging parent bears when they have not changed it.
  int _defaultShare(Family family, String userId) {
    final t = _tpl;
    if (t == null) return family.shareFor(userId);
    return t.payerId == userId
        ? t.payerSharePercent
        : 100 - t.payerSharePercent;
  }

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt(ReceiptSource source) async {
    try {
      final image = await ref.read(receiptPickerProvider).pick(source);
      if (image != null && mounted) setState(() => _receipt = image);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not open the photo. Check permissions.');
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: _today(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  /// Fixed list, then the family's custom categories already in use, then any
  /// created in this form.
  List<CategoryRef> _categoryChoices() {
    final used = ref.watch(ledgerStateProvider).value?.expenses ?? const [];
    final custom = customCategoriesOf([
      for (final e in used)
        for (final v in e.versions)
          (category: v.category, label: v.categoryLabel),
      for (final c in _newCategories) (category: c.wire, label: c.label),
      (category: _category.wire, label: _category.label),
    ]);
    return [
      for (final c in ExpenseCategory.values) CategoryRef.fixed(c),
      ...custom,
    ];
  }

  Future<void> _addCategory() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NewCategoryDialog(),
    );
    final c = name == null ? null : CategoryRef.custom(name);
    if (c == null) return;
    // Same slug as a fixed or existing category: just select it.
    setState(() {
      _newCategories.add(c);
      _category = c;
    });
  }

  Future<void> _submit(Family family, String userId) async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final receipt = _receipt;
      final payload = buildExpensePayload(
        amountMinor: parseAmountMinor(_amount.text)!,
        currency: _currency,
        date: _date,
        childId: _childId ?? family.children.first.id,
        category: _category.wire,
        categoryLabel: _category.isCustom ? _category.label : null,
        payerSharePercent: _share ?? _defaultShare(family, userId),
        description: _note.text,
        receiptHash: receipt == null ? null : receiptSha256(receipt.bytes),
        recurringTemplateId:
            _tpl?.templateId ?? widget.correcting?.current.recurringTemplateId,
        recurringDueDate:
            widget.fromTemplate?.dueDate ??
            widget.correcting?.current.recurringDueDate,
      );
      final repo = ref.read(ledgerRepositoryProvider);
      final correcting = widget.correcting;
      if (correcting == null) {
        await repo.addExpense(
          familyId: family.id,
          actorId: userId,
          payload: payload,
          receipt: receipt,
        );
      } else {
        await repo.appendEvent(
          familyId: family.id,
          actorId: userId,
          type: EventType.expenseCorrected,
          refEventId: correcting.id,
          payload: payload,
          receipt: receipt,
        );
      }
      ref.invalidate(ledgerStateProvider);
      if (mounted) context.pop();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not save the expense. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _validAmount(String? v) {
    if (v == null || v.trim().isEmpty) return 'Required';
    return parseAmountMinor(v) == null ? 'Enter an amount like 25.50' : null;
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyProvider).value;
    final userId = ref.watch(authUserIdProvider).value;
    final theme = Theme.of(context);
    if (family == null || userId == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final childId = _childId ?? family.children.first.id;
    final share = _share ?? _defaultShare(family, userId);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.correcting != null
              ? 'Correct expense'
              : widget.fromTemplate != null
              ? 'Log recurring expense'
              : 'Add expense',
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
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
                      validator: _validAmount,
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
                  initialValue: childId,
                  decoration: const InputDecoration(labelText: 'Child'),
                  items: [
                    for (final c in family.children)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (v) => setState(() => _childId = v),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              Text('Category', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final c in _categoryChoices())
                    ChoiceChip(
                      key: Key('category-${c.wire}'),
                      label: Text(c.label),
                      selected: _category.wire == c.wire,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                  ActionChip(
                    key: const Key('add-category'),
                    avatar: const Icon(Icons.add, size: 18),
                    label: const Text('New category'),
                    onPressed: _addCategory,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: const Text('Date'),
                subtitle: Text(_formatDate(_date)),
                onTap: _pickDate,
              ),
              AppTextField(controller: _note, label: 'Note (optional)'),
              const SizedBox(height: AppSpacing.lg),
              Text('Receipt', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              if (widget.correcting?.current.receiptPath != null &&
                  _receipt == null)
                const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    'The current receipt is kept unless you add a new one.',
                  ),
                ),
              _ReceiptField(
                image: _receipt,
                onPick: _pickReceipt,
                onRemove: () => setState(() => _receipt = null),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Split', style: theme.textTheme.titleSmall),
              SplitPicker(
                yourShare: share,
                onChanged: (v) => setState(() => _share = v),
              ),
              Text(
                'You paid, so you cover $share% and the other parent owes '
                '${100 - share}%.',
                style: theme.textTheme.bodyMedium,
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  _error!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: widget.correcting == null
                    ? 'Save expense'
                    : 'Save correction',
                busy: _busy,
                onPressed: () => _submit(family, userId),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _plainAmount(int minor) =>
    '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';

String _formatDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

class _ReceiptField extends StatelessWidget {
  const _ReceiptField({
    required this.image,
    required this.onPick,
    required this.onRemove,
  });

  final ReceiptImage? image;
  final ValueChanged<ReceiptSource> onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final img = image;
    if (img != null) {
      return Stack(
        alignment: Alignment.topRight,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.field),
            child: Image.memory(
              img.bytes,
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox(
                height: 200,
                child: Center(child: Icon(Icons.receipt_long, size: 48)),
              ),
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Remove receipt',
            onPressed: onRemove,
            icon: const Icon(Icons.close),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onPick(ReceiptSource.camera),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Take photo'),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onPick(ReceiptSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Choose'),
          ),
        ),
      ],
    );
  }
}

class _NewCategoryDialog extends StatefulWidget {
  const _NewCategoryDialog();

  @override
  State<_NewCategoryDialog> createState() => _NewCategoryDialogState();
}

class _NewCategoryDialogState extends State<_NewCategoryDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('New category'),
    content: TextField(
      key: const Key('new-category-name'),
      controller: _name,
      autofocus: true,
      maxLength: CategoryRef.maxLabelLength,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(labelText: 'Name'),
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _name.text),
        child: const Text('Add'),
      ),
    ],
  );
}
