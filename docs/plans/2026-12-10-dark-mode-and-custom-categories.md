# Dark mode + custom categories: plan

Two separate commits. Both are "Later" items in `docs/FEATURES.md`.

## A. Dark mode

**Theme.** `AppTheme.dark()` mirrors `light()`: `ColorScheme.fromSeed(seedColor: teal, brightness: dark)`. Brand seed stays `#0F4C4A`. New dark tokens in `AppColors` (`surfaceDark`, plus `dangerOnDark`, `tealOnDark` for text/icons that must stay readable on dark surfaces). Widgets that used `AppColors.teal`/`danger` directly now read from `Theme.of(context).colorScheme` (primary / error), so they adapt per brightness.

**Setting.** `ThemeMode` (system / light / dark), default system. Persisted with `shared_preferences`: the smallest standard key-value store for one non-sensitive per-device preference; no need for a Supabase column (the preference is per device, must work before sign-in, and V1 keeps profile tables out of scope). `ThemeModeStore` interface in `features/settings/data`; `ThemeModeController` (Notifier) in `application`. The store is read in `main()` before `runApp` and injected via provider override so the first frame has no flash. Tests use an in-memory fake.

**UI.** `features/settings/presentation/settings_page.dart` with a `SegmentedButton<ThemeMode>`; route `/settings`; an icon button in the home app bar (one additive line in `home_page.dart`, one route in `app_router.dart`).

**Audit.** Hard-coded colours found: `AppColors.teal/danger` used in `info_banner`, `event_trail_tile`, `expense_row`, `balance_card`, `auth_page`, `add_expense_page`, `expense_detail_page`, `family_setup_page`, `join_page`, `paywall_page` (all go through scheme now); `google_sign_in_button` keeps Google's fixed colours (intentional). The PDF is paper output, out of scope. Landing page out of scope.

**Guard test.** `test/core/no_raw_colors_test.dart` scans `lib/` for `Color(0x` outside `lib/core/design_system/tokens/` and the Google button file (allow-listed by path) and fails with the offending file:line.

**Tests.** Settings page toggle changes the persisted mode and `MaterialApp.themeMode`; stored mode is loaded at startup; dark theme brightness; guard test.

## B. Custom categories

**Constraint found.** `events.type` has a CHECK of five types and `ref_required` forces every non-`expense_created` event to carry a `ref_event_id`. A standalone "category added" config event would need a migration (new type + relaxed constraint) applied by hand to the live project, and older clients' `EventType.fromWire` throws on unknown types, which would break the fold for old clients.

**Decision: no migration, no new event type.** A custom category lives inside the existing append-only `expense_created` / `expense_corrected` payloads:
- `category`: `custom:<slug>` (namespaced; slug = lowercase ascii letters/digits/hyphen derived from the name, max 40).
- `category_label`: the display name the user typed (trimmed, max 40 chars), an optional extra payload field.
- The family's custom category list is derived by folding expense versions (distinct `custom:` wires, latest label wins), never stored. This keeps "state is derived by folding events".
- Cost: a category exists only once an expense uses it; no rename/retire. Acceptable for V1-later; revisit with a real config event if users want to pre-define or rename.

**Compatibility.** Fixed wires are untouched forever. Old clients map unknown wire values to "Other" (existing `fromWire` behaviour), so they stay readable. New code: pure-Dart `ExpenseCategoryRef` (`wire`, `label`, `isCustom`) in `domain/models`, `resolve(wire, {label})`: fixed enum -> enum label; `custom:` -> label, else a de-slugged slug; anything else -> Other. `ExpenseVersion` gains nullable `categoryLabel`; fold reads `category_label` (ignored unless string). `buildExpensePayload` gains optional `categoryLabel` (left out for fixed categories, so existing hashed payloads and test vectors are unchanged).

**UI.** Add/correct form: chips for fixed list + the family's existing custom categories + an "Add category" chip opening a dialog. Home row, detail page, trail diff and PDF use the resolver (`categoryLabelFor(version)`).

**SQL.** None. Nothing for the owner to apply.

**Tests.** Domain: slug/resolve, unknown wire, payload with/without label, fold reads label, version diff. Widget: add custom category and submit payload; correcting preselects a custom category; PDF builder prints the custom label.
