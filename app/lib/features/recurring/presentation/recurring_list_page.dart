import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/design_system/atoms/category_tile.dart';
import '../../../core/design_system/molecules/section_header.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../core/routing/app_router.dart';
import '../../../domain/models/recurring_template.dart';
import '../../../domain/services/recurrence.dart';
import '../../../domain/services/recurring_schedule.dart';
import '../../auth/application/auth_providers.dart';
import '../../billing/application/plan_providers.dart';
import '../../billing/presentation/plan_check.dart';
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
    final p = context.palette;
    // Read ahead of the tap on "New recurring", which needs the answer.
    ref.watch(familyPlanProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Recurring expenses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => withKnownPlan(
          context,
          ref,
          (plan) => context.push(
            plan.isPaid ? AppRoutes.newRecurring : AppRoutes.paywall,
          ),
        ),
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
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.sm,
                AppSpacing.gutter,
                96,
              ),
              children: [
                Text(
                  'These never log anything by themselves. When one is due '
                  'you get a reminder on this phone and confirm the expense '
                  'yourself.',
                  style: AppText.body.copyWith(color: p.muted),
                ),
                const SizedBox(height: AppSpacing.md),
                FutureBuilder<bool>(
                  future: ref.read(reminderSchedulerProvider).enabled,
                  builder: (context, snap) =>
                      snap.data == false && active.isNotEmpty
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: p.accentSoft,
                              borderRadius: BorderRadius.circular(
                                AppRadii.card,
                              ),
                            ),
                            child: Text(
                              'Notifications are off for Fairtrail, so you '
                              'will not get reminders. Due items still show '
                              'on the home screen.',
                              style: AppText.label.copyWith(
                                color: p.onAccentSoft,
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                if (active.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      'No recurring expenses yet.',
                      style: AppText.body.copyWith(color: p.muted),
                    ),
                  ),
                for (final t in active)
                  _TemplateCard(
                    key: ValueKey('tpl-${t.templateId}'),
                    category: t.category,
                    title: '${templateTitle(t)} · ${templateAmount(t)}',
                    subtitle:
                        '${childName(family!, t.childId)} · ${describeSchedule(t)}\n'
                        'Next: ${dateKey(RecurrenceRule(cadence: t.cadence, day: t.day, startDate: t.startDate).nextOnOrAfter(today))}'
                        '${t.payerId == userId ? '' : ' · other parent pays'}',
                    trailing: TextButton(
                      onPressed: () => _confirmEnd(context, ref, t),
                      child: const Text('End'),
                    ),
                  ),
                if (ended.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  const SectionHeader(title: 'Ended'),
                  const SizedBox(height: AppSpacing.sm),
                  for (final t in ended)
                    _TemplateCard(
                      category: t.category,
                      title: '${templateTitle(t)} · ${templateAmount(t)}',
                      subtitle: describeSchedule(t),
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

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    super.key,
    required this.category,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String category;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: p.hairlineSoft),
        ),
        child: Row(
          children: [
            CategoryTile.wire(category),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.cardTitle.copyWith(color: p.ink)),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle,
                    style: AppText.caption.copyWith(color: p.muted),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
