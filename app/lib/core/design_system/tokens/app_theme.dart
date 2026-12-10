import 'package:material_ui/material_ui.dart';

import 'app_tokens.dart';
import 'app_typography.dart';

class AppTheme {
  const AppTheme._();

  static ThemeData light() => _build(AppPalette.light, Brightness.light);

  static ThemeData dark() => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette p, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.brand,
      onPrimary: p.onBrand,
      primaryContainer: p.brandSoft,
      onPrimaryContainer: p.onBrandSoft,
      secondary: p.accent,
      onSecondary: p.onAccent,
      secondaryContainer: p.accentSoft,
      onSecondaryContainer: p.onAccentSoft,
      tertiary: p.brandSecondary,
      onTertiary: p.onBrand,
      error: p.danger,
      onError: brightness == Brightness.dark
          ? const Color(0xFF3B0A06)
          : p.onBrand,
      errorContainer: p.disputedBg,
      onErrorContainer: p.disputedFg,
      surface: p.ground,
      onSurface: p.ink,
      onSurfaceVariant: p.muted,
      surfaceContainerLowest: p.card,
      surfaceContainerLow: p.card,
      surfaceContainer: p.card,
      surfaceContainerHigh: p.card,
      surfaceContainerHighest: p.neutralChip,
      outline: p.hairline,
      outlineVariant: p.hairlineSoft,
    );

    final text = AppText.textTheme().apply(
      bodyColor: p.ink,
      displayColor: p.ink,
    );
    const pill = StadiumBorder();
    RoundedRectangleBorder rounded(double r, {BorderSide? side}) =>
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(r),
          side: side ?? BorderSide.none,
        );

    OutlineInputBorder fieldBorder(Color c, {double w = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.field),
          borderSide: BorderSide(color: c, width: w),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppFonts.family,
      colorScheme: scheme,
      extensions: [p],
      textTheme: text,
      scaffoldBackgroundColor: p.ground,
      canvasColor: p.ground,
      dividerColor: p.hairline,
      dividerTheme: DividerThemeData(color: p.hairlineSoft, space: 1),
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: p.ground,
        foregroundColor: p.ink,
        surfaceTintColor: p.ground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.title.copyWith(color: p.ink),
      ),
      cardTheme: CardThemeData(
        color: p.card,
        surfaceTintColor: p.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: rounded(AppRadii.card, side: BorderSide(color: p.hairlineSoft)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.muted,
        textColor: p.ink,
        titleTextStyle: AppText.cardTitle.copyWith(color: p.ink),
        subtitleTextStyle: AppText.caption.copyWith(color: p.muted),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        labelStyle: AppText.label.copyWith(color: p.muted),
        floatingLabelStyle: AppText.label.copyWith(color: p.brandSecondary),
        hintStyle: AppText.body.copyWith(color: p.muted),
        border: fieldBorder(p.hairlineSoft),
        enabledBorder: fieldBorder(p.hairlineSoft),
        focusedBorder: fieldBorder(p.brandSecondary, w: 1.5),
        errorBorder: fieldBorder(p.danger),
        focusedErrorBorder: fieldBorder(p.danger, w: 1.5),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.brand,
          foregroundColor: p.onBrand,
          minimumSize: const Size.fromHeight(52),
          shape: pill,
          textStyle: AppText.button,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.brand,
          foregroundColor: p.onBrand,
          elevation: 0,
          minimumSize: const Size(0, 52),
          shape: pill,
          textStyle: AppText.button,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.onBrandSoft,
          minimumSize: const Size(0, 52),
          shape: pill,
          side: BorderSide(color: p.onBrandSoft, width: 1.5),
          textStyle: AppText.button,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.brandSecondary,
          shape: pill,
          textStyle: AppText.bodyStrong,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        elevation: 4,
        shape: const StadiumBorder(),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.card,
        selectedColor: p.brand,
        disabledColor: p.neutralChip,
        side: BorderSide(color: p.hairline),
        shape: pill,
        labelStyle: AppText.bodyStrong.copyWith(color: p.ink),
        secondaryLabelStyle: AppText.bodyStrong.copyWith(color: p.onBrand),
        checkmarkColor: p.onBrand,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateProperty.all(pill),
          side: WidgetStateProperty.all(BorderSide(color: p.hairline)),
          textStyle: WidgetStateProperty.all(AppText.bodyStrong),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.brand : p.card,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.onBrand : p.ink,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.card,
        surfaceTintColor: p.card,
        indicatorColor: p.brandSoft,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => AppText.pill.copyWith(
            color: s.contains(WidgetState.selected) ? p.onBrandSoft : p.muted,
          ),
        ),
      ),
      bottomAppBarTheme: BottomAppBarThemeData(
        color: p.card,
        surfaceTintColor: p.card,
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        surfaceTintColor: p.card,
        shape: rounded(AppRadii.sheet),
        titleTextStyle: AppText.title.copyWith(color: p.ink),
        contentTextStyle: AppText.body.copyWith(color: p.muted),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.card,
        surfaceTintColor: p.card,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.ink,
        contentTextStyle: AppText.bodyStrong.copyWith(color: p.ground),
        actionTextColor: p.accent,
        shape: rounded(AppRadii.chip),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.brandSecondary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(p.onBrand),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.brand : p.hairline,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );
  }
}
