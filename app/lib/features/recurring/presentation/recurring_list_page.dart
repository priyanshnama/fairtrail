import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/routing/app_router.dart';
import '../../../domain/models/recurring_template.dart';
import '../../../domain/services/recurrence.dart';
import '../../../domain/services/recurring_schedule.dart';
import '../../auth/application/auth_providers.dart';
import '../../family/application/family_providers.dart';
import '../application/recurring_providers.dart';

/// Lists the family's recurring templates and lets either parent end one.
/// Ending appends a new entry; nothing is changed or deleted.
class RecurringListPage extends ConsumerWidget {
  const RecurringListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyProvider).value;
    final templates = ref.watch(recurringTemplatesProvider);
    final userId = ref.watch(authUserIdProvider).value;
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Recurring expenses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.newRecurring),
        icon: const Icon(Icons.add),
        label: const Text('New recurring'),
      ),
      body: SafeArea(
        child: templates.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(recurringTemplatesProvider),
              child: const Text('Could not load. Try again'),
            ),
          ),
          data: (all) {
            final active = all.where((t) => !t.ended).toList();
            final ended = all.where((t) => t.ended).toList();
            return ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    'These never log anything by themselves. When one is due '
                    'you get a reminder on this phone and confirm the expense '
                    'yourself.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                FutureBuilder<bool>(
                  future: ref.read(reminderSchedulerProvider).enabled,
                  builder: (context, snap) =>
                      snap.data == false && active.isNotEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.sm,
                          ),
                          child: Text(
                            'Notifications are off for Fairtrail, so you will '
                            'not get reminders. Due items still show on the '
                            'home screen.',
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                if (active.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Text('No recurring expenses yet.'),
                  ),
                for (final t in active)
                  ListTile(
                    key: ValueKey('tpl-${t.templateId}'),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    leading: const Icon(Icons.event_repeat),
                    title: Text('${templateTitle(t)} · ${templateAmount(t)}'),
                    subtitle: Text(
                      '${childName(family!, t.childId)} · ${describeSchedule(t)}\n'
                      'Next: ${dateKey(RecurrenceRule(cadence: t.cadence, day: t.day, startDate: t.startDate).nextOnOrAfter(today))}'
                      '${t.payerId == userId ? '' : ' · other parent pays'}',
                    ),
                    isThreeLine: true,
                    trailing: TextButton(
                      onPressed: () => _confirmEnd(context, ref, t),
                      child: const Text('End'),
                    ),
                  ),
                if (ended.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.lg,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: Text('Ended', style: theme.textTheme.titleSmall),
                  ),
                  for (final t in ended)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      title: Text('${templateTitle(t)} · ${templateAmount(t)}'),
                      subtitle: Text(describeSchedule(t)),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmEnd(
    BuildContext context,
    WidgetRef ref,
    RecurringTemplate t,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End this recurring expense?'),
        content: Text(
          '${templateTitle(t)} will stop appearing and reminders stop. '
          'Expenses you already logged stay in the record.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('End it'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final family = ref.read(familyProvider).value;
    final userId = ref.read(authUserIdProvider).value;
    if (family == null || userId == null) return;
    try {
      await ref
          .read(recurringRepositoryProvider)
          .append(
            id: const Uuid().v4(),
            templateId: t.templateId,
            familyId: family.id,
            createdBy: userId,
            ended: true,
            payerId: t.payerId,
            amountMinor: t.amountMinor,
            currency: t.currency,
            childId: t.childId,
            category: t.category,
            description: t.description,
            payerSharePercent: t.payerSharePercent,
            cadence: t.cadence,
            day: t.day,
            startDate: t.startDate,
          );
      ref.invalidate(recurringTemplatesProvider);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not end it. Please try again.')),
        );
      }
    }
  }
}
