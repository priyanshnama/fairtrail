import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/app_text_field.dart';
import '../../../core/design_system/atoms/pill_button.dart';
import '../../../core/design_system/molecules/inline_error.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../auth/application/auth_providers.dart';
import '../../family/application/family_providers.dart';
import '../application/account_providers.dart';

/// The word the user must type before the button turns on.
const _confirmWord = 'DELETE';

/// Says plainly what deleting the account erases and what stays, then deletes
/// it once the user types DELETE. The server does the deleting; afterwards the
/// app signs out and the router returns to the sign-in screen.
class DeleteAccountPage extends ConsumerStatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  ConsumerState<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends ConsumerState<DeleteAccountPage> {
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _deleted = false;
  String? _error;

  // Keyboards often add a space after a suggested word, so that is ignored.
  bool get _confirmed => _confirm.text.trim() == _confirmWord;

  @override
  void initState() {
    super.initState();
    _confirm.addListener(_onTyped);
  }

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  void _onTyped() => setState(() {});

  Future<void> _delete() async {
    if (_busy || _deleted || !_confirmed) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(accountRepositoryProvider).deleteAccount();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error =
              'Could not delete your account. Check your connection and '
              'try again.';
        });
      }
      return;
    }
    // The account is gone: never offer the form again, whatever happens next.
    if (mounted) {
      setState(() {
        _busy = false;
        _deleted = true;
      });
    }
    try {
      await ref.read(authRepositoryProvider).signOut();
    } catch (_) {
      // The server session went with the account, so signing out can fail.
      // The page already shows that the account is deleted.
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final familyState = ref.watch(familyProvider);
    final family = familyState.value;

    final Widget body;
    if (_deleted) {
      body = const _Deleted();
    } else if (familyState.isLoading && !familyState.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      // No family at all (signed in, never set one up or joined) is a valid
      // state: there is just less to erase.
      final none = family == null;
      final solo = family?.isSolo ?? false;
      body = ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: [
          Text(
            none
                ? 'Deleting your account erases your sign-in and profile. '
                      'You have not set up or joined a family, so there is '
                      'nothing else to erase. This cannot be undone.'
                : solo
                ? 'You are the only parent in this family, so deleting your '
                      'account erases the whole family for good. This cannot '
                      'be undone.'
                : 'Deleting your account removes you from this family. This '
                      'cannot be undone.',
            style: AppText.bodyStrong.copyWith(color: p.ink, height: 1.4),
          ),
          const SizedBox(height: AppSpacing.md),
          _Section(
            title: 'What is erased',
            titleColor: p.danger,
            lines: none
                ? const ['Your sign-in and profile.']
                : solo
                ? const [
                    'Your sign-in and profile.',
                    'Every expense entry.',
                    'Every receipt photo.',
                    'Every child in the family.',
                  ]
                : const [
                    'Your sign-in, profile and membership of this family.',
                  ],
          ),
          const SizedBox(height: AppSpacing.md),
          _Section(
            title: 'What is kept',
            lines: [
              if (!none && !solo) ...const [
                'The shared expense record stays for the other parent.',
                'Your entries remain in it, without your name or account.',
              ],
              'Signed records already exported can still be checked. '
                  'Fairtrail keeps only a fingerprint of each one, with no '
                  'names or amounts.',
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const _Section(
            title: 'Google Play subscription',
            lines: [
              'Deleting your account does not cancel a Google Play '
                  'subscription. If you subscribed to Fairtrail Pro, cancel '
                  'it in Google Play.',
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            key: const Key('delete-confirm'),
            controller: _confirm,
            label: 'Type $_confirmWord to confirm',
            textInputAction: TextInputAction.done,
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            InlineError(_error!),
          ],
          const SizedBox(height: AppSpacing.lg),
          PillButton(
            label: 'Delete my account',
            icon: Icons.delete_outline,
            busy: _busy,
            onPressed: _confirmed ? _delete : null,
          ),
        ],
      );
    }

    return PopScope(
      // No way back while the deletion runs or once it is done.
      canPop: !_busy && !_deleted,
      child: Scaffold(
        backgroundColor: p.ground,
        appBar: AppBar(
          title: const Text('Delete account'),
          automaticallyImplyLeading: !_busy && !_deleted,
        ),
        body: SafeArea(child: body),
      ),
    );
  }
}

/// Shown once the account is gone, until the router leaves for sign-in.
class _Deleted extends StatelessWidget {
  const _Deleted();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Your account has been deleted',
              textAlign: TextAlign.center,
              style: AppText.title.copyWith(color: p.ink),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'You can close Fairtrail now.',
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: p.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// A card with a title and a few plain lines.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.lines, this.titleColor});

  final String title;
  final List<String> lines;
  final Color? titleColor;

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
          Text(
            title,
            style: AppText.cardTitle.copyWith(color: titleColor ?? p.ink),
          ),
          for (final line in lines) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(line, style: AppText.body.copyWith(color: p.ink)),
          ],
        ],
      ),
    );
  }
}
