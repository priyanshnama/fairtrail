import 'package:material_ui/material_ui.dart';

import 'app_tokens.dart';

/// Type scale from the mock-ups, weights 400–800. Colours are applied by
/// ThemeData, so these styles carry none.
class AppText {
  const AppText._();

  static TextStyle _s(double size, FontWeight w, {double? ls, double? h}) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: size,
        fontWeight: w,
        letterSpacing: ls,
        height: h,
      );

  /// Hero amount, 46px.
  static final display = _s(46, FontWeight.w800, ls: -1.4, h: 1.05);

  /// Big typed amount on Add expense, 56px.
  static final amountInput = _s(56, FontWeight.w800, ls: -1.7, h: 1);
  static final headline = _s(26, FontWeight.w800, ls: -0.5);
  static final title = _s(22, FontWeight.w800, ls: -0.4);
  static final section = _s(17, FontWeight.w800, ls: -0.2);
  static final cardTitle = _s(15, FontWeight.w700);
  static final amount = _s(15, FontWeight.w800);
  static final body = _s(14, FontWeight.w500, h: 1.4);
  static final bodyStrong = _s(14, FontWeight.w700);
  static final label = _s(13, FontWeight.w600);
  static final caption = _s(12, FontWeight.w500);
  static final chip = _s(12, FontWeight.w600);
  static final pill = _s(11, FontWeight.w700);
  static final button = _s(15, FontWeight.w800);

  static TextTheme textTheme() => TextTheme(
    displayLarge: display,
    displayMedium: amountInput,
    headlineMedium: headline,
    headlineSmall: title,
    titleLarge: title,
    titleMedium: section,
    titleSmall: cardTitle,
    bodyLarge: _s(15, FontWeight.w500, h: 1.4),
    bodyMedium: body,
    bodySmall: caption,
    labelLarge: bodyStrong,
    labelMedium: label,
    labelSmall: pill,
  );
}
