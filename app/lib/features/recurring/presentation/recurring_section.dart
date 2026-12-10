import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/molecules/due_item_tile.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/routing/app_router.dart';
import '../../../domain/services/recurring_schedule.dart';
import '../../family/application/family_providers.dart';
import '../application/recurring_providers.dart';
import '../data/reminder_scheduler.dart';

/// Home section: recurring expenses that are overdue, due today or coming up
/// for the signed-in parent, each with a one-tap "Log this now". It also keeps
/// the on-device reminders in sync and opens the form from a tapped reminder.
/// Shows nothing when there are no templates or they cannot be loaded.
class RecurringSection extends ConsumerWidget {
  const RecurringSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(reminderSyncProvider); // schedule reminders; errors are ignored
    ref.listen(reminderTapsProvider, (_, next) {
      final tap = decodeReminderPayload(next.value);
      if (tap == null) return;
      final due = ref
          .read(recurringDueProvider)
          .where(
            (i) =>
                i.template.templateId == tap.templateId &&
                i.dueDate == tap.date,
          );
      // Already logged (or ended) means nothing to do.
      if (due.isNotEmpty) context.push(AppRoutes.addExpense, extra: due.first);
    });

    final family = ref.watch(familyProvider).value;
    final templates = ref.watch(recurringTemplatesProvider);
    if (family == null || !templates.hasValue) return const SizedBox.shrink();
    final items = ref.watch(recurringDueProvider);
    final hasAny = templates.value!.any((t) => !t.ended);
    if (!hasAny) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.push(AppRoutes.recurring),
            icon: const Icon(Icons.event_repeat),
            label: const Text('Set up a recurring expense'),
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.sm,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text('Recurring', style: theme.textTheme.titleMedium),
              ),
              TextButton(
                onPressed: () => context.push(AppRoutes.recurring),
                child: const Text('Manage'),
              ),
            ],
          ),
        ),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text('Nothing due in the next two weeks.'),
          ),
        for (final i in items)
          DueItemTile(
            key: ValueKey('due-${i.template.templateId}-${dateKey(i.dueDate)}'),
            title: templateTitle(i.template),
            subtitle: childName(family, i.template.childId),
            amount: templateAmount(i.template),
            dueLabel: switch (i.kind) {
              DueKind.overdue => 'Overdue since ${dateKey(i.dueDate)}',
              DueKind.dueToday => 'Due today',
              DueKind.upcoming => 'Due ${dateKey(i.dueDate)}',
            },
            overdue: i.kind == DueKind.overdue,
            actionLabel: 'Log this now',
            onAction: () => context.push(AppRoutes.addExpense, extra: i),
          ),
      ],
    );
  }
}
