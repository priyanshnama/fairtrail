import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/brand_mark.dart';
import '../../../core/design_system/atoms/pill_button.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';

/// Splash / loading screen. When [failed], shows a friendly retry instead of
/// the spinner. Pure UI: the caller supplies [onRetry].
class SplashView extends StatelessWidget {
  const SplashView({super.key, this.failed = false, this.onRetry});

  final bool failed;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BrandMark(size: failed ? 56 : 72),
                const SizedBox(height: AppSpacing.lg),
                if (failed) ...[
                  Text(
                    'Could not load your family.',
                    textAlign: TextAlign.center,
                    style: AppText.section.copyWith(color: p.ink),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Check your connection and try again.',
                    textAlign: TextAlign.center,
                    style: AppText.body.copyWith(color: p.muted),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PillButton(label: 'Try again', onPressed: onRetry),
                ] else
                  const CircularProgressIndicator(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
