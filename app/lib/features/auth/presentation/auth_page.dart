import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/google_sign_in_button.dart';
import '../../../core/design_system/molecules/inline_error.dart';
import '../../../core/design_system/molecules/onboarding_hero.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../application/auth_providers.dart';
import '../data/auth_repository.dart';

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
                        'Free to use. We only use your Google account to sign '
                        'you in, and we never post anything.',
                        textAlign: TextAlign.center,
                        style: AppText.caption.copyWith(color: p.muted),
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
