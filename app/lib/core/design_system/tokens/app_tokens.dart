import 'package:material_ui/material_ui.dart';

/// Raw brand colours (light-mode values from the approved mock-ups). Widgets
/// should read the theme-aware [AppPalette] via `context.palette` instead, so
/// dark mode adapts. These constants stay for code that predates the palette.
class AppColors {
  const AppColors._();

  static const teal = Color(0xFF0F4C4A);
  static const tealSecondary = Color(0xFF176B68);
  static const tealSoft = Color(0xFFDCEEEC);
  static const amber = Color(0xFFF2B84B);
  static const amberSoft = Color(0xFFFDF1D6);
  static const surface = Color(0xFFFBF8F3);
  static const danger = Color(0xFFB3261E);

  /// Page background in dark mode (deep teal-black).
  static const surfaceDark = Color(0xFF0C1514);
}

/// Semantic, theme-aware colours. Light and dark values live in [light] and
/// [dark]; read them with `context.palette`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.ground,
    required this.card,
    required this.ink,
    required this.muted,
    required this.hairline,
    required this.hairlineSoft,
    required this.brand,
    required this.onBrand,
    required this.brandSecondary,
    required this.onBrandMuted,
    required this.brandSoft,
    required this.onBrandSoft,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.onAccentSoft,
    required this.pendingBg,
    required this.pendingFg,
    required this.approvedBg,
    required this.approvedFg,
    required this.disputedBg,
    required this.disputedFg,
    required this.paidBg,
    required this.paidFg,
    required this.danger,
    required this.neutralChip,
  });

  /// Page background.
  final Color ground;

  /// Card / field surface sitting on [ground].
  final Color card;

  /// Primary text.
  final Color ink;

  /// Secondary text.
  final Color muted;
  final Color hairline;
  final Color hairlineSoft;

  /// Brand teal: hero cards and primary buttons.
  final Color brand;
  final Color onBrand;
  final Color brandSecondary;

  /// Muted text on a [brand] surface.
  final Color onBrandMuted;

  /// Soft teal tint (tiles, info boxes, selected chips).
  final Color brandSoft;
  final Color onBrandSoft;

  /// Amber accent: add button, invite, best value.
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color onAccentSoft;

  final Color pendingBg;
  final Color pendingFg;
  final Color approvedBg;
  final Color approvedFg;
  final Color disputedBg;
  final Color disputedFg;
  final Color paidBg;
  final Color paidFg;
  final Color danger;
  final Color neutralChip;

  static const light = AppPalette(
    ground: Color(0xFFFBF8F3),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF17262B),
    muted: Color(0xFF5C6E72),
    hairline: Color(0xFFE6E0D4),
    hairlineSoft: Color(0xFFEFE9DD),
    brand: Color(0xFF0F4C4A),
    onBrand: Color(0xFFFFFFFF),
    brandSecondary: Color(0xFF176B68),
    onBrandMuted: Color(0xFFBFE3DF),
    brandSoft: Color(0xFFDCEEEC),
    onBrandSoft: Color(0xFF0F4C4A),
    accent: Color(0xFFF2B84B),
    onAccent: Color(0xFF3A2800),
    accentSoft: Color(0xFFFDF1D6),
    onAccentSoft: Color(0xFF6B5A2E),
    pendingBg: Color(0xFFFDF1D6),
    pendingFg: Color(0xFF7A5200),
    approvedBg: Color(0xFFDDF3E6),
    approvedFg: Color(0xFF14683F),
    disputedBg: Color(0xFFFFE4DC),
    disputedFg: Color(0xFF9A3412),
    paidBg: Color(0xFFDCEEEC),
    paidFg: Color(0xFF0F4C4A),
    danger: Color(0xFFB3261E),
    neutralChip: Color(0xFFF1EFE8),
  );

  /// Deep teal-black ground, same accents. Brand surfaces stay teal (lifted a
  /// little so they separate from the ground); text flips to light.
  static const dark = AppPalette(
    ground: Color(0xFF0C1514),
    card: Color(0xFF142220),
    ink: Color(0xFFEAF1EF),
    muted: Color(0xFF9DB1AE),
    hairline: Color(0xFF263836),
    hairlineSoft: Color(0xFF1E2E2C),
    brand: Color(0xFF14625F),
    onBrand: Color(0xFFFFFFFF),
    brandSecondary: Color(0xFF1C7A76),
    onBrandMuted: Color(0xFFBFE3DF),
    brandSoft: Color(0xFF1B3836),
    onBrandSoft: Color(0xFF8ED6CF),
    accent: Color(0xFFF2B84B),
    onAccent: Color(0xFF3A2800),
    accentSoft: Color(0xFF3A3018),
    onAccentSoft: Color(0xFFE6CF94),
    pendingBg: Color(0xFF3A3018),
    pendingFg: Color(0xFFF2C873),
    approvedBg: Color(0xFF173A28),
    approvedFg: Color(0xFF7BDCA6),
    disputedBg: Color(0xFF45221A),
    disputedFg: Color(0xFFFFA98A),
    paidBg: Color(0xFF1B3836),
    paidFg: Color(0xFF8ED6CF),
    danger: Color(0xFFFF8A80),
    neutralChip: Color(0xFF1E2E2C),
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) =>
      t < 0.5 ? this : (other as AppPalette? ?? this);
}

extension AppPaletteContext on BuildContext {
  /// Theme-aware semantic colours. Falls back to light outside an [AppTheme].
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

/// Spacing scale (logical pixels).
class AppSpacing {
  const AppSpacing._();

  static const xxs = 2.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;

  /// Horizontal page gutter used by the mock-ups.
  static const gutter = 20.0;
}

class AppRadii {
  const AppRadii._();

  static const chip = 14.0;
  static const field = 18.0;
  static const button = 999.0;
  static const card = 20.0;
  static const tile = 14.0;
  static const sheet = 28.0;
  static const pill = 999.0;
}

/// Font family bundled under assets/fonts (see docs/design-system.md).
class AppFonts {
  const AppFonts._();

  static const family = 'PlusJakartaSans';
}
