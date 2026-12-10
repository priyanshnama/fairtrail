import 'package:material_ui/material_ui.dart';

import '../atoms/brand_mark.dart';
import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// Teal header panel for onboarding screens: brand mark, a warm headline and
/// a line of supporting text. Rounded at the bottom like the home hero.
class OnboardingHero extends StatelessWidget {
  const OnboardingHero({
    super.key,
    required this.title,
    required this.subtitle,
    this.large = false,
    this.leading,
  });

  final String title;
  final String subtitle;

  /// Taller variant with the wordmark, for the sign-in screen.
  final bool large;

  /// Optional widget above the mark (e.g. a back button).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.brand,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppRadii.sheet),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.md,
            AppSpacing.gutter,
            large ? AppSpacing.xl : AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ?leading,
              if (large) ...[
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    const BrandMark(),
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      'Fairtrail',
                      style: AppText.title.copyWith(color: p.onBrand),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: (large ? AppText.display : AppText.headline).copyWith(
                    color: p.onBrand,
                    fontSize: large ? 34 : null,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                subtitle,
                style: AppText.body.copyWith(color: p.onBrandMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
