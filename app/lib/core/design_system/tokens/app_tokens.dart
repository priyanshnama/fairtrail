import 'package:material_ui/material_ui.dart';

/// Colours. Same palette as the landing page.
class AppColors {
  const AppColors._();

  static const teal = Color(0xFF0F4C4A);
  static const amber = Color(0xFFF2B84B);
  static const surface = Color(0xFFFAF8F4);
  static const danger = Color(0xFFB3261E);

  /// Page background in dark mode (a warm near-black, not pure black).
  static const surfaceDark = Color(0xFF121413);
}

/// Spacing scale (logical pixels).
class AppSpacing {
  const AppSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

class AppRadii {
  const AppRadii._();

  static const field = 12.0;
  static const button = 12.0;
}
