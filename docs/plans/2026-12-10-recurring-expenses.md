# Recurring expenses and reminders: plan

Goal: a recurring template (what, amount, child, category, payer, split, weekly/monthly + day). On the due date the payer gets an on-device reminder and a one-tap "Log this now" that opens the add-expense form pre-filled. The user confirms and attaches a receipt. The saved expense is an ordinary `expense_created` event carrying `recurring_template_id` and `recurring_due_date` in its payload.

## Hard-rule constraints
- **Nothing is auto-logged.** No timer, cron or Edge Function writes events. The only way a recurring expense enters the ledger is a person pressing Save in the add-expense form (server stamps the event time as always).
- **Templates are append-only config**, not ledger events, in a new table `recurring_templates` (migration `20261210000006_recurring_templates.sql`): INSERT + SELECT only, `before update or delete` trigger refuses all changes (same pattern as `events`), table privileges revoke UPDATE/DELETE. Replacing or ending a template = a new row with the same `template_id`. The latest row (by server-assigned `seq`) wins; `ended = true` ends it.
- Why not an event type: `events.type` has a CHECK list and the fold/hash/PDF code treats every event as an expense action. Templates are not money facts, so they stay out of the hashed chain and the PDF. Cost: they are not hash-chained. Acceptable because a template alone never changes a balance.
- `seq`, `created_at` are set by a BEFORE INSERT trigger (server time), `created_by = auth.uid()` enforced in RLS.
- Works solo; logging stays free; no offline sync (templates fetched online, reminders scheduled from the last fetch).

## Due-date rules (pure Dart, `domain/services/recurrence.dart`)
- Dates are calendar dates (`DateTime.utc(y, m, d)`), no time of day, **no timezones in the maths**. "Today" is supplied by the caller from the device's local date. Reminders fire at 09:00 device-local time.
- Weekly: `day` = ISO weekday 1 (Mon) to 7 (Sun). Monthly: `day` 1 to 31, **clamped to the month's last day** (31 in April = 30; 29/30/31 in February = 28 or 29 in leap years). The nominal day does not drift (a Jan 31 template gives Feb 28, then Mar 31).
- Occurrences start at the first match on or after `start_date` (the day the template was created, chosen by the creating device; it is configuration, not an event timestamp).
- Status (`recurring_schedule.dart`): `overdue` = occurrences before today with no logged expense for (template, due date), looking back at most 60 days; `dueToday`; `upcoming` = next occurrence within 14 days. Logged = any version of any expense whose payload has the template id and due date (so a later correction cannot un-log it).

## App design
- `domain/models/recurring_template.dart`, `domain/services/recurrence.dart`, `recurring_schedule.dart`, `recurring_fold.dart` (entries -> current templates). Pure Dart, unit-tested.
- `expense_payload.dart`: optional `recurringTemplateId` + `recurringDueDate` (omitted when null; existing vectors unchanged). `ExpenseVersion` gets two nullable fields, `ledger_fold` parses them.
- `features/recurring/data`: `RecurringRepository` (fetch entries, append entry; no update/delete) + Supabase impl; `ReminderScheduler` interface + `LocalNotificationsReminderScheduler` (flutter_local_notifications).
- `application`: providers; `reminderSyncProvider` reschedules reminders whenever templates/ledger change.
- `presentation`: `RecurringSection` (home), `RecurringListPage` (view + end, `/recurring`), `NewRecurringPage` (`/recurring/new`). `AddExpensePage` gets an optional `fromTemplate` param that pre-fills and tags the payload.
- Additive edits to shared files: one line in `home_page.dart`, routes in `app_router.dart`, deps in `pubspec.yaml`, manifest entries, `main.dart` override. Tests use their own `test/support/fake_recurring.dart` (no edit to `fakes.dart`).

## Reminders: Android decisions
- `flutter_local_notifications` + `timezone` + `flutter_timezone` (zonedSchedule needs the device zone).
- **Inexact scheduling (`AndroidScheduleMode.inexactAllowWhileIdle`), no exact-alarm permission.** A bill reminder does not need minute precision. `SCHEDULE_EXACT_ALARM`/`USE_EXACT_ALARM` need a Play justification (alarm/calendar apps only) and can be revoked by the user; inexact needs nothing. Reminder may arrive minutes late under Doze.
- `POST_NOTIFICATIONS` runtime permission (Android 13+) requested when the user creates their first template, not at launch. If denied, the list page says reminders are off; the home section still shows due items.
- `RECEIVE_BOOT_COMPLETED` + the plugin's boot receiver so scheduled alarms survive reboot. Core library desugaring in gradle (plugin requirement).
- Schedule the next 8 occurrences per active template for the payer; everything is cancelled and rescheduled on each sync. Limitation: reminders stop after ~8 occurrences if the app is never opened. Tapping a reminder opens add-expense pre-filled (cold start included).
- Notification text is neutral ("Expense due: School fees, Ava"), no amount on the lock screen.

## Owner actions
Apply `supabase/migrations/20261210000006_recurring_templates.sql` to the live project by hand. Nothing else (no secrets, no Play Console change).

## Tests
SQL (`supabase/tests/30_recurring.sql`): insert ok, family isolation, outsider blocked, spoofed `created_by` blocked, update/delete blocked (also as owner), server `seq`/`created_at`, replace + end rows, replacing someone else's/foreign-family template id blocked.
Dart: recurrence (month ends, leap years, weekly across month/year, clamp no drift, range edges), schedule status, fold (replace, end, order), payload vectors, fold parsing of the new fields, repository-fake flows, widget tests (create template, end template, home section shows overdue/upcoming, Log this now pre-fills and saved payload carries template id, solo parent, reminder sync calls scheduler, tap payload routes).

## Not verified here
Real notification delivery, boot persistence, Doze behaviour, and a release build need a device; the Android build and permission prompt are checked only as far as `flutter build apk --debug` allows.
