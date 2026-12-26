import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/google_sign_in_button.dart';
import '../../../core/design_system/molecules/inline_error.dart';
import '../../../core/design_system/molecules/onboarding_hero.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../legal/application/legal_links.dart';
import '../application/auth_providers.dart';
import '../data/auth_repository.dart';

class _LegalLink extends ConsumerWidget {
  const _LegalLink({required this.label, required this.url});

  final String label;
  final Uri url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      ),
      onPressed: () => ref.read(urlOpenerProvider)(url),
      child: Text(
        label,
        style: AppText.caption.copyWith(
          color: p.brandSecondary,
          decoration: TextDecoration.underline,
        ),
      ),
    );
  }
}

/// Sign in with Google. A successful sign-in changes the auth state and the
/// router moves the user on, so this page never navigates itself.
class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  bool _busy = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const OnboardingHero(
              large: true,
              title: 'Keep a fair, shared record of child expenses.',
              subtitle:
                  'Log costs, attach receipts and split them the way you '
                  'agreed. Nothing gets quietly changed.',
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.gutter),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.md),
                      if (_error != null) ...[
                        InlineError(_error!),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      GoogleSignInButton(busy: _busy, onPressed: _signIn),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Free to start. We only use your Google account to sign '
                        'you in, and we never post anything.',
                        textAlign: TextAlign.center,
                        style: AppText.caption.copyWith(color: p.muted),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _LegalLink(label: 'Privacy', url: LegalLinks.privacy),
                          Text(
                            ' · ',
                            style: AppText.caption.copyWith(color: p.muted),
                          ),
                          _LegalLink(label: 'Terms', url: LegalLinks.terms),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
