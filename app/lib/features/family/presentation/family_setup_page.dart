import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/pill_button.dart';
import '../../../core/design_system/molecules/inline_error.dart';
import '../../../core/design_system/molecules/onboarding_hero.dart';
import '../../../core/design_system/organisms/children_editor.dart';
import '../../../core/design_system/organisms/split_picker.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../core/routing/app_router.dart';
import '../../auth/application/auth_providers.dart';
import '../application/family_providers.dart';

/// First-run screen: name the children and set the agreed split.
/// On success the family provider refreshes and the router moves on.
class FamilySetupPage extends ConsumerStatefulWidget {
  const FamilySetupPage({super.key});

  @override
  ConsumerState<FamilySetupPage> createState() => _FamilySetupPageState();
}

class _FamilySetupPageState extends ConsumerState<FamilySetupPage> {
  final _form = GlobalKey<FormState>();
  final _children = [TextEditingController()];
  int _yourShare = 50;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _children) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(familyRepositoryProvider)
          .createFamily(
            splitA: _yourShare,
            childNames: [for (final c in _children) c.text.trim()],
          );
      ref.invalidate(familyProvider);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not save. Check your connection and try again.',
        );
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
            const OnboardingHero(
              title: "Let's set up your family",
              subtitle:
                  'Add your children and the split you agreed. It takes a '
                  'minute.',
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
                        _Section(
                          title: 'Children',
                          footer:
                              'More children come with Fairtrail Pro. You '
                              'can add them later from your profile.',
                          footerKey: const Key('children-pro-note'),
                          child: ChildrenEditor(
                            controllers: _children,
                            onRemove: (_) {},
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _Section(
                          title: 'Agreed split',
                          hint: 'Use the split from your agreement or court order.',
                          footer:
                              'This is your share of each expense by '
                              'default. You can change it on a single '
                              'expense, and every change stays visible.',
                          child: SplitPicker(
                            yourShare: _yourShare,
                            onChanged: (v) => setState(() => _yourShare = v),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          InlineError(_error!),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        PillButton(
                          label: 'Continue',
                          busy: _busy,
                          onPressed: _submit,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Center(
                          child: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: p.brand,
                            ),
                            onPressed: _busy
                                ? null
                                : () => context.go(AppRoutes.join),
                            child: const Text('The other parent invited me'),
                          ),
                        ),
                        // A way out for someone who signed in and stops here:
                        // without it they could neither leave nor delete
                        // their account from inside the app.
                        Wrap(
                          alignment: WrapAlignment.center,
                          children: [
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: p.muted,
                              ),
                              onPressed: _busy
                                  ? null
                                  : () => ref
                                        .read(authRepositoryProvider)
                                        .signOut(),
                              child: const Text('Sign out'),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: p.muted,
                              ),
                              onPressed: _busy
                                  ? null
                                  : () => context.push(AppRoutes.deleteAccount),
                              child: const Text('Delete account'),
                            ),
                          ],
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

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.hint,
    this.footer,
    this.footerKey = const Key('split-helper'),
  });

  final String title;
  final String? hint;
  final String? footer;
  final Key footerKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: p.hairlineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppText.section.copyWith(color: p.ink)),
          if (hint != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(hint!, style: AppText.caption.copyWith(color: p.muted)),
          ],
          const SizedBox(height: AppSpacing.md),
          child,
          if (footer != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              footer!,
              key: footerKey,
              style: AppText.caption.copyWith(color: p.muted),
            ),
          ],
        ],
      ),
    );
  }
}
