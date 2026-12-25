import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/pill_button.dart';
import '../../../core/design_system/molecules/form_field_card.dart';
import '../../../core/design_system/molecules/split_bar.dart';
import '../../../core/design_system/organisms/split_picker.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../domain/events/expense_payload.dart';
import '../../../domain/models/expense_category.dart';
import '../../../domain/events/event_type.dart';
import '../../../domain/models/expense.dart';
import '../../../domain/models/family.dart';
import '../../../domain/services/money.dart';
import '../../../domain/models/recurring_template.dart';
import '../../../domain/services/recurring_schedule.dart';
import '../../../core/design_system/organisms/plan_limit_panel.dart';
import '../../../core/routing/app_router.dart';
import '../../auth/application/auth_providers.dart';
import '../../billing/application/billing_controller.dart';
import '../../billing/application/plan_providers.dart';
import '../../billing/presentation/plan_check.dart';
import '../../invite/application/invite_providers.dart';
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
  void initState() {
    super.initState();
    // The plan may have changed since it was last read (a receipt saved on
    // the other phone, a purchase, a new month): read it again on opening.
    // Not needed when nothing has read it yet (the first build fetches it),
    // and done after the frame because providers cannot be invalidated while
    // building.
    if (ref.read(familyPlanProvider.exists)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // A lookup already under way is fresh enough.
        if (mounted && !ref.read(familyPlanProvider).isLoading) {
          ref.invalidate(familyPlanProvider);
        }
      });
    }
    _amount.addListener(() {
      if (mounted) setState(() {});
    });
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

  /// Asks the server for the plan right before a new expense is saved. If the
  /// lookup fails the save goes ahead: the database enforces the limit.
  Future<bool> _atReceiptLimitNow() async {
    try {
      return (await ref.refresh(familyPlanProvider.future)).atReceiptLimit;
    } catch (_) {
      return false;
    }
  }

  Future<void> _submit(Family family, String userId) async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(ledgerRepositoryProvider);
      final correcting = widget.correcting;
      if (correcting == null && await _atReceiptLimitNow()) {
        // build() now shows the limit panel in place of the form. Nothing was
        // uploaded: the receipts bucket is insert-only, so a photo sent before
        // the database refuses the expense would stay there for good.
        return;
      }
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
      // A saved receipt changes the count the plan reports.
      ref.invalidate(familyPlanProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        if ('$e'.contains('plan_limit_receipts')) {
          // The server is the authority: refresh the plan so the form is
          // replaced by the limit panel, keeping what was typed in memory.
          ref.invalidate(familyPlanProvider);
          setState(() => _error = null);
        } else {
          setState(
            () => _error = 'Could not save the expense. Please try again.',
          );
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  String _resetDate(DateTime? d) =>
      d == null ? 'next month' : '1 ${_months[d.toUtc().month - 1]}';

  String? _validAmount(String? v) {
    if (v == null || v.trim().isEmpty) return 'Required';
    return parseAmountMinor(v) == null ? 'Enter an amount like 25.50' : null;
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyProvider).value;
    final userId = ref.watch(authUserIdProvider).value;
    if (family == null || userId == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final plan = ref.watch(familyPlanProvider).value;
    if (plan != null && plan.atReceiptLimit && widget.correcting == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Add expense')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: [
              PlanLimitPanel(
                used: plan.receiptsUsed,
                limit: plan.receiptsLimit,
                resetsOn: _resetDate(plan.resetsAt),
                onSeePro: () => context.push(AppRoutes.paywall),
                onStartTrial: plan.canStartTrial
                    ? () async {
                        await ref
                            .read(billingControllerProvider.notifier)
                            .startTrial();
                      }
                    : null,
                onAskOtherParent: family.members.length > 1
                    ? () => ref
                          .read(shareServiceProvider)
                          .shareText(
                            'We have used this month’s free receipts on '
                            'Fairtrail. Could you start the free trial or '
                            'unlock Pro? It covers us both.',
                          )
                    : null,
              ),
            ],
          ),
        ),
      );
    }
    final childId = _childId ?? family.children.first.id;
    final share = _share ?? _defaultShare(family, userId);

    final p = context.palette;
    final amountMinor = parseAmountMinor(_amount.text);
    final caption = amountMinor == null
        ? 'You paid, so the other parent owes the rest.'
        : 'You paid, so they owe you '
              '${formatMinor(amountMinor * (100 - share) ~/ 100, _currency)}.';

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
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    AppSpacing.sm,
                    AppSpacing.gutter,
                    AppSpacing.lg,
                  ),
                  children: [
                    _AmountCard(
                      controller: _amount,
                      validator: _validAmount,
                      currency: _currency,
                      onCurrency: (v) => setState(() => _currency = v),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'What was it for?',
                      style: AppText.bodyStrong.copyWith(color: p.ink),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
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
                          label: const Text('New'),
                          onPressed: () => withKnownPlan(
                            context,
                            ref,
                            (plan) => plan.isPaid
                                ? _addCategory()
                                : context.push(AppRoutes.paywall),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: FormFieldCard(
                            label: 'For',
                            child: family.children.length > 1
                                ? DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      key: const Key('child'),
                                      value: childId,
                                      isDense: true,
                                      isExpanded: true,
                                      items: [
                                        for (final c in family.children)
                                          DropdownMenuItem(
                                            value: c.id,
                                            child: Text(c.name),
                                          ),
                                      ],
                                      onChanged: (v) =>
                                          setState(() => _childId = v),
                                    ),
                                  )
                                : Text(
                                    family.children.first.name,
                                    style: AppText.bodyStrong.copyWith(
                                      color: p.ink,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FormFieldCard(
                            label: 'Date',
                            value: _formatDate(_date),
                            onTap: _pickDate,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FormFieldCard(
                      label: 'Note (optional)',
                      child: TextField(
                        key: const Key('note'),
                        controller: _note,
                        style: AppText.bodyStrong.copyWith(color: p.ink),
                        decoration: const InputDecoration.collapsed(
                          hintText: 'Add a note',
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (widget.correcting?.current.receiptPath != null &&
                        _receipt == null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Text(
                          'The current receipt is kept unless you add a new '
                          'one.',
                          style: AppText.caption.copyWith(color: p.muted),
                        ),
                      ),
                    _ReceiptField(
                      image: _receipt,
                      onPick: _pickReceipt,
                      onRemove: () => setState(() => _receipt = null),
                    ),
                    const SizedBox(height: 18),
                    SplitBar(
                      yourShare: share,
                      caption: caption,
                      child: SplitPicker(
                        yourShare: share,
                        onChanged: (v) => setState(() => _share = v),
                      ),
                    ),
                  ],
                ),
              ),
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
                    PillButton(
                      label: widget.correcting == null
                          ? 'Save expense'
                          : 'Save correction',
                      busy: _busy,
                      onPressed: () => _submit(family, userId),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Large centred amount entry with a currency pill.
class _AmountCard extends StatelessWidget {
  const _AmountCard({
    required this.controller,
    required this.validator,
    required this.currency,
    required this.onCurrency,
  });

  final TextEditingController controller;
  final FormFieldValidator<String> validator;
  final String currency;
  final ValueChanged<String> onCurrency;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(AppRadii.sheet),
        border: Border.all(color: p.hairlineSoft),
      ),
      child: Column(
        children: [
          Text('How much?', style: AppText.label.copyWith(color: p.muted)),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            key: const Key('amount'),
            controller: controller,
            validator: validator,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: AppText.amountInput.copyWith(color: p.ink),
            decoration: InputDecoration(
              hintText: '0.00',
              hintStyle: AppText.amountInput.copyWith(color: p.hairline),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: p.brandSoft,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const Key('currency'),
                value: currency,
                isDense: true,
                style: AppText.chip.copyWith(
                  color: p.onBrandSoft,
                  fontWeight: FontWeight.w700,
                ),
                items: [
                  for (final c in supportedCurrencies)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => onCurrency(v!),
              ),
            ),
          ),
        ],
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
          child: _ReceiptButton(
            icon: Icons.photo_camera_outlined,
            label: 'Take photo',
            onTap: () => onPick(ReceiptSource.camera),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _ReceiptButton(
            icon: Icons.photo_library_outlined,
            label: 'Choose',
            onTap: () => onPick(ReceiptSource.gallery),
          ),
        ),
      ],
    );
  }
}

class _ReceiptButton extends StatelessWidget {
  const _ReceiptButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.field),
      side: BorderSide(color: p.brandSecondary, width: 1.5),
    );
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Ink(
          decoration: ShapeDecoration(shape: shape),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: p.onBrandSoft),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  label,
                  style: AppText.bodyStrong.copyWith(color: p.onBrandSoft),
                ),
              ),
            ],
          ),
        ),
      ),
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
