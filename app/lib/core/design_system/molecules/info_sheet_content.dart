import 'package:material_ui/material_ui.dart';

import '../atoms/pill_button.dart';
import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// The inside of a short bottom sheet: round icon, title, a few plain lines,
/// a primary pill and an optional quiet second action. Pure UI; the caller
/// decides what each button does.
class InfoSheetContent extends StatelessWidget {
  const InfoSheetContent({
    super.key,
    required this.icon,
    required this.title,
    required this.lines,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final List<String> lines;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.lg,
            AppSpacing.gutter,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: p.brandSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: p.onBrandSoft, size: 24),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(title, style: AppText.title.copyWith(color: p.ink)),
              const SizedBox(height: AppSpacing.sm),
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(
                    line,
                    style: AppText.body.copyWith(color: p.muted),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              PillButton(label: primaryLabel, onPressed: onPrimary),
              if (secondaryLabel != null)
                Center(
                  child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: p.brand),
                    onPressed: onSecondary,
                    child: Text(secondaryLabel!),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
