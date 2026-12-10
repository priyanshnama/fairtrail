# Design system

Visual source of truth: the approved mock-ups (home, add expense, expense detail, paywall). Code lives in `app/lib/core/design_system/`; atomic design, dependencies point downward only (organism → molecule → atom → tokens). The design system never imports `features/` or `domain/`; widgets take plain data and callbacks, never providers.

See every widget live: debug builds, route `/dev/design` (`AppRoutes.designGallery`), or `test/core/design_system/design_system_test.dart`.

## Tokens (`tokens/`)

- **Colours.** Never write `Color(0x…)` outside `tokens/` (a test enforces it). Read `context.palette` (`AppPalette`, a `ThemeExtension`) for theme-aware semantic colours: `ground`, `card`, `ink`, `muted`, `hairline`, `brand` (teal), `brandSecondary`, `brandSoft`, `accent` (amber), `accentSoft`, status pairs (`pendingBg/Fg`, `approvedBg/Fg`, `disputedBg/Fg`, `paidBg/Fg`), `danger`. `AppPalette.light` / `.dark` hold the values. Dark = deep teal-black ground, same amber accent, brand teal lifted slightly. `AppColors` keeps the raw light-mode brand constants for older code.
- **Spacing** `AppSpacing`: xxs 2, xs 4, sm 8, md 16, lg 24, xl 32, `gutter` 20 (page side padding in the mocks).
- **Radii** `AppRadii`: `chip` 14, `field` 18, `card` 20, `sheet` 28 (hero cards, dialogs), `pill`/`button` 999.
- **Type** `AppText` (Plus Jakarta Sans 400-800): `display` 46, `amountInput` 56, `headline`, `title` 22, `section` 17, `cardTitle` 15, `amount`, `body` 14, `label` 13, `caption` 12, `chip`, `pill` 11, `button`. Styles carry no colour; apply `p.ink` / `p.muted`. `Theme.of(context).textTheme` is already mapped to these.
- **Font.** Bundled variable font `assets/fonts/PlusJakartaSans.ttf` (SIL OFL, licence beside it), not `google_fonts`: works offline, no runtime fetch to Google (privacy for a legal-adjacent app), no network in tests, no first-frame fallback flash. Family name constant: `AppFonts.family`.
- **Theme.** `AppTheme.light()` / `.dark()` build the `ColorScheme` from the palette and restyle app bar, cards, inputs, filled/elevated/outlined/text buttons (pill, 52px), FAB (amber), chips, segmented buttons, navigation/bottom bars, dialogs, bottom sheets, snackbars, switches, progress. Unstyled screens inherit the look; the theme-mode setting in `features/settings` is untouched.

## Components

Atoms (`atoms/`)
- `PillButton(label, onPressed, {variant: primary|secondary|amber, icon, busy, expand})`
- `StatusPill(kind: StatusKind, {label})`; `StatusKind.fromLabel(text)` maps display text.
- `CategoryTile(icon, {tone, size})`, `CategoryTile.wire('school' | 'custom:slug' | …)`; `CategoryStyle.forWire`.
- `AmountText(text, {size: small|medium|large|display, tone: normal|positive|negative|onBrand})`: pass an already formatted string.
- Existing: `AppButton`, `AppTextField`, `GoogleSignInButton` (unchanged API; now inherit the pill/field theme).

Molecules (`molecules/`)
- `ExpenseCard(title, subtitle, amount, status, {statusLabel, categoryIcon, categoryTone, hasReceipt, onTap})`
- `SectionHeader(title, {actionLabel, onAction})`
- `QuickAction(icon, label, onTap)`
- `FormFieldCard(label, {value | child, onTap, trailing})`
- `AccentInfoCard(title, body, actionLabel, onAction, {icon, busy, error})`
- `TimelineTile(title, meta, {details, note, alert, isLast})`
- `SplitBar(yourShare, caption, {child})`: tinted split card with proportional bar.
- `ReceiptTile(attached, {onView})`
- Restyled in place, same constructors: `ExpenseRow` (wraps `ExpenseCard`, maps status text), `InfoBanner` (amber), `EventTrailTile` (wraps `TimelineTile`), `DueItemTile`, `FilterChipRow`.

Organisms (`organisms/`)
- `HeroBalanceCard(title, amount, {chips, footer, onTap})`
- `AppBottomBar(items: List<BottomBarItem(icon,label)>, currentIndex, onSelected, onAdd, {addLabel})`: items split evenly around the raised amber add button.
- `ExpenseSummaryCard(overline, status, amount, title, {facts})`: detail-page hero.
- Restyled in place: `BalanceCard` (teal), `EventTrail`, `SplitPicker`, `ChildrenEditor`, `ExpenseActions`.

## Rules for screens

Compose organisms/molecules; take colours from `context.palette`, text from `AppText`, spacing from `AppSpacing`. Status wording stays factual: never "court-approved" or "admissible". Test every new screen in light and dark.

`ExpenseActions` now takes an optional `onCorrect` and renders pill buttons; `EventTrailItem` takes optional `note`/`alert` (dispute reason box).
