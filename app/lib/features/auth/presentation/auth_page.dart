import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/app_button.dart';
import '../../../core/design_system/atoms/app_text_field.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../application/auth_providers.dart';
import '../data/auth_repository.dart';

/// Sign in and sign up on one screen. Signing in or up changes the auth state;
/// the router then moves the user on, so this page never navigates itself.
class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _signUp = false;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    final repo = ref.read(authRepositoryProvider);
    try {
      if (_signUp) {
        final result = await repo.signUp(
          email: _email.text.trim(),
          password: _password.text,
          displayName: _name.text.trim(),
        );
        if (result == SignUpResult.needsEmailConfirmation && mounted) {
          setState(() {
            _signUp = false;
            _notice = 'Check your email to confirm your account, then sign in.';
          });
        }
      } else {
        await repo.signIn(email: _email.text.trim(), password: _password.text);
      }
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  String? _validEmail(String? v) {
    if (_required(v) != null) return 'Required';
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v!.trim())
        ? null
        : 'Enter a valid email';
  }

  String? _validPassword(String? v) {
    if (v == null || v.isEmpty) return 'Required';
    if (_signUp && v.length < 8) return 'Use at least 8 characters';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Fairtrail', style: theme.textTheme.headlineLarge),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _signUp ? 'Create your account' : 'Sign in',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (_signUp) ...[
                      AppTextField(
                        controller: _name,
                        label: 'Your name',
                        autofillHints: const [AutofillHints.name],
                        validator: _required,
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    AppTextField(
                      controller: _email,
                      label: 'Email',
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      validator: _validEmail,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      controller: _password,
                      label: 'Password',
                      obscure: true,
                      autofillHints: [
                        _signUp
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      validator: _validPassword,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                    ),
                    if (_notice != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(_notice!, style: theme.textTheme.bodyMedium),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        _error!,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: AppColors.danger),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      label: _signUp ? 'Create account' : 'Sign in',
                      busy: _busy,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _signUp = !_signUp;
                                _error = null;
                                _notice = null;
                              }),
                      child: Text(_signUp
                          ? 'I already have an account'
                          : 'Create an account'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
