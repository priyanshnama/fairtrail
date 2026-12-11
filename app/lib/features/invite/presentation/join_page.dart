import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/pill_button.dart';
import '../../../core/design_system/atoms/app_text_field.dart';
import '../../../core/design_system/molecules/inline_error.dart';
import '../../../core/design_system/molecules/onboarding_hero.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/routing/app_router.dart';
import '../../../domain/services/invite_link.dart';
import '../../family/application/family_providers.dart';
import '../application/invite_providers.dart';
import '../data/invite_repository.dart';

/// For the invited parent: paste the invite link (or code) to join the
/// other parent's family. On success the family loads and the router moves on.
class JoinPage extends ConsumerStatefulWidget {
  const JoinPage({super.key, this.initialToken});

  final String? initialToken;

  @override
  ConsumerState<JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends ConsumerState<JoinPage> {
  final _form = GlobalKey<FormState>();
  late final _input = TextEditingController(text: widget.initialToken);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(inviteRepositoryProvider)
          .acceptInvite(parseInviteToken(_input.text)!);
      ref.read(justJoinedProvider.notifier).set(true);
      ref.invalidate(familyProvider);
    } on InviteFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not join. Check your connection.');
      }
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
            OnboardingHero(
              title: 'Join a family',
              subtitle:
                  'Paste the invite link or code the other parent sent you. '
                  'Joining is free.',
              leading: Align(
                alignment: Alignment.centerLeft,
                child: BackButton(
                  color: p.onBrand,
                  onPressed: () => context.go(AppRoutes.familySetup),
                ),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.gutter),
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: AppSpacing.sm),
                        AppTextField(
                          controller: _input,
                          label: 'Invite link or code',
                          validator: (v) => parseInviteToken(v ?? '') == null
                              ? 'That does not look like an invite'
                              : null,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _join(),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          InlineError(_error!),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        PillButton(
                          label: 'Join family',
                          busy: _busy,
                          onPressed: _join,
                        ),
                      ],
                    ),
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
