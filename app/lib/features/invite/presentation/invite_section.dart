import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/molecules/accent_info_card.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../domain/services/invite_link.dart';
import '../../family/application/family_providers.dart';
import '../application/invite_providers.dart';

/// Shown on home while the other parent has not joined: creates (or reuses)
/// an invite link and opens the share sheet. The app works fine without them.
class InviteSection extends ConsumerStatefulWidget {
  const InviteSection({super.key});

  @override
  ConsumerState<InviteSection> createState() => _InviteSectionState();
}

class _InviteSectionState extends ConsumerState<InviteSection> {
  bool _busy = false;
  bool _shared = false;
  String? _error;

  Future<void> _invite() async {
    final family = ref.read(familyProvider).value;
    if (family == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(inviteRepositoryProvider);
      final invite =
          await repo.fetchOpenInvite(family.id) ??
          await repo.createInvite(family.id);
      ref.invalidate(openInviteProvider);
      await ref.read(shareServiceProvider).shareText(_message(invite.token));
      if (mounted) setState(() => _shared = true);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not create the invite. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(String token) =>
      'I use Fairtrail to keep a shared record of our child expenses. '
      'Join me here: ${inviteLink(token)}\n\n'
      'If the link does not open the app, install Fairtrail, sign in, and '
      'paste this code when asked: $token';

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyProvider).value;
    if (family == null || !family.isSolo) return const SizedBox.shrink();
    final open = ref.watch(openInviteProvider).value;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AccentInfoCard(
        title: 'Invite the other parent',
        body: _shared
            ? 'What happens next: they open the link or paste the code, sign '
                  'in with Google, and you will both see the same list.'
            : open == null
            ? 'You can log expenses on your own. Invite them so they can '
                  'approve, dispute or mark expenses as paid. It is free for '
                  'them.'
            : 'An invite is waiting. Send it again, or share it with someone '
                  'else.',
        actionLabel: open == null ? 'Create invite link' : 'Share invite again',
        busy: _busy,
        error: _error,
        onAction: _invite,
      ),
    );
  }
}
