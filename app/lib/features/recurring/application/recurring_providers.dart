import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../domain/models/expense_category.dart';
import '../../../domain/models/family.dart';
import '../../../domain/models/recurring_template.dart';
import '../../../domain/services/money.dart';
import '../../../domain/services/recurrence.dart';
import '../../../domain/services/recurring_fold.dart';
import '../../../domain/services/recurring_schedule.dart';
import '../../auth/application/auth_providers.dart';
import '../../expenses/application/expense_providers.dart';
import '../../family/application/family_providers.dart';
import '../data/recurring_repository.dart';
import '../data/reminder_scheduler.dart';

final recurringRepositoryProvider = Provider<RecurringRepository>(
  (ref) => SupabaseRecurringRepository(ref.watch(supabaseClientProvider)),
);

/// Defaults to a no-op; `main.dart` installs the real one.
final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => NoopReminderScheduler(),
);

/// Today's calendar date on this device. Overridable in tests.
final todayProvider = Provider<DateTime>((ref) => calendarDate(DateTime.now()));

/// The family's templates in their current state (including ended ones).
/// Invalidate after appending an entry.
final recurringTemplatesProvider = FutureProvider<List<RecurringTemplate>>((
  ref,
) async {
  final family = ref.watch(familyProvider).value;
  if (family == null) return const [];
  final entries = await ref
      .watch(recurringRepositoryProvider)
      .fetchEntries(family.id);
  return foldTemplates(entries);
}, retry: (retryCount, error) => null);

/// Occurrences already logged, from every version of every expense, so a
/// later correction cannot make an occurrence look unlogged.
final loggedOccurrencesProvider = Provider<Set<String>>((ref) {
  final state = ref.watch(ledgerStateProvider).value;
  if (state == null) return const {};
  return {
    for (final e in state.expenses)
      for (final v in e.versions)
        if (v.recurringTemplateId != null && v.recurringDueDate != null)
          loggedKey(v.recurringTemplateId!, v.recurringDueDate!),
  };
});

/// What the signed-in parent should act on now: overdue, due today, upcoming.
final recurringDueProvider = Provider<List<DueItem>>((ref) {
  final templates = ref.watch(recurringTemplatesProvider).value;
  final userId = ref.watch(authUserIdProvider).value;
  if (templates == null || userId == null) return const [];
  return dueItems(
    templates: templates,
    logged: ref.watch(loggedOccurrencesProvider),
    today: ref.watch(todayProvider),
    payerId: userId,
  );
});

/// Keeps the on-device reminders in step with the templates and the ledger.
/// Watch it from home. Does nothing until both have loaded.
final reminderSyncProvider = FutureProvider<void>((ref) async {
  final templates = ref.watch(recurringTemplatesProvider).value;
  final userId = ref.watch(authUserIdProvider).value;
  final family = ref.watch(familyProvider).value;
  final ledger = ref.watch(ledgerStateProvider);
  if (templates == null ||
      userId == null ||
      family == null ||
      !ledger.hasValue) {
    return;
  }
  final scheduler = ref.watch(reminderSchedulerProvider);
  final items = reminderOccurrences(
    templates: templates,
    logged: ref.watch(loggedOccurrencesProvider),
    today: ref.watch(todayProvider),
    payerId: userId,
  );
  await scheduler.replaceAll([
    for (final i in items)
      Reminder(
        templateId: i.template.templateId,
        date: i.dueDate,
        title: 'Expense due: ${templateTitle(i.template)}',
        body: '${childName(family, i.template.childId)}. Tap to log it now.',
      ),
  ]);
});

String templateTitle(RecurringTemplate t) =>
    t.description ?? ExpenseCategory.fromWire(t.category).label;

String childName(Family family, String id) {
  for (final c in family.children) {
    if (c.id == id) return c.name;
  }
  return 'Unknown child';
}

String describeSchedule(RecurringTemplate t) {
  const days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  return t.cadence == Cadence.weekly
      ? 'Every ${days[t.day - 1]}'
      : 'Monthly on day ${t.day}${t.day > 28 ? ' (last day in short months)' : ''}';
}

String templateAmount(RecurringTemplate t) =>
    formatMinor(t.amountMinor, t.currency);

/// Payloads of tapped reminders (see [encodeReminderPayload]).
final reminderTapsProvider = StreamProvider<String>(
  (ref) => ref.watch(reminderSchedulerProvider).taps(),
);
