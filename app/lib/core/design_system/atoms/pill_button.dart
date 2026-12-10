import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

enum PillButtonVariant {
  /// Solid brand teal.
  primary,

  /// Outlined, for the second action next to a primary one.
  secondary,

  /// Solid amber: paywall CTA, add actions.
  amber,
}

/// Fully rounded button. Shows a spinner and ignores taps while [busy].
/// Full width by default; set [expand] false for a compact inline pill.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = PillButtonVariant.primary,
    this.icon,
    this.busy = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final PillButtonVariant variant;
  final IconData? icon;
  final bool busy;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg, border) = switch (variant) {
      PillButtonVariant.primary => (p.brand, p.onBrand, null),
      PillButtonVariant.secondary => (p.card, p.onBrandSoft, p.onBrandSoft),
      PillButtonVariant.amber => (p.accent, p.onAccent, null),
    };
    final enabled = onPressed != null && !busy;
    final child = busy
        ? SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          );
    final button = Material(
      color: enabled ? bg : p.neutralChip,
      shape: StadiumBorder(
        side: border == null
            ? BorderSide.none
            : BorderSide(color: enabled ? border : p.hairline, width: 1.5),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: enabled ? onPressed : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: 14,
            ),
            child: DefaultTextStyle(
              style: AppText.button.copyWith(color: enabled ? fg : p.muted),
              child: IconTheme(
                data: IconThemeData(color: enabled ? fg : p.muted),
                child: Center(widthFactor: 1, child: child),
              ),
            ),
          ),
        ),
      ),
    );
    return expand
        ? SizedBox(width: double.infinity, child: button)
        : IntrinsicWidth(child: button);
  }
}
