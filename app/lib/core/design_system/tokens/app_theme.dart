import 'package:material_ui/material_ui.dart';

import 'app_tokens.dart';

class AppTheme {
  const AppTheme._();

  static ThemeData light() => _build(
    ColorScheme.fromSeed(
      seedColor: AppColors.teal,
      secondary: AppColors.amber,
      surface: AppColors.surface,
    ).copyWith(primary: AppColors.teal, error: AppColors.danger),
  );

  /// Same brand seed, dark tonal palette. Brand teal is too dark to read on a
  /// dark surface, so primary and error come from the generated dark scheme.
  static ThemeData dark() => _build(
    ColorScheme.fromSeed(
      seedColor: AppColors.teal,
      secondary: AppColors.amber,
      brightness: Brightness.dark,
      surface: AppColors.surfaceDark,
    ),
  );

  static ThemeData _build(ColorScheme scheme) {
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      useMaterial3: true,
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.field),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
        ),
      ),
    );
  }
}
