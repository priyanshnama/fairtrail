import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/molecules/info_sheet_content.dart';
import '../../../domain/models/family.dart';
import '../../family/application/family_providers.dart';
import '../../guide/application/guide_providers.dart';
import '../../guide/data/seen_flags_store.dart';
import '../application/invite_providers.dart';

/// Sits on Home. Right after this user joins the other parent's family it
/// shows a one-time welcome sheet, then never again on this phone.
class JoinedWelcomeHost extends ConsumerStatefulWidget {
  const JoinedWelcomeHost({super.key});

  @override
  ConsumerState<JoinedWelcomeHost> createState() => _JoinedWelcomeHostState();
}

class _JoinedWelcomeHostState extends ConsumerState<JoinedWelcomeHost> {
  bool _showing = false;

  Future<void> _show(Family family) async {
    ref.read(justJoinedProvider.notifier).set(false);
    if (ref.read(seenFlagsProvider).contains(SeenKeys.joinedWelcome)) {
      _showing = false;
      return;
    }
    await ref.read(seenFlagsProvider.notifier).markSeen(SeenKeys.joinedWelcome);
    if (!mounted) return;
    final names = family.children.map((c) => c.name).join(' & ');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => InfoSheetContent(
        icon: Icons.family_restroom_outlined,
        title: names.isEmpty
            ? "You've joined the family"
            : "You've joined $names's family",
        lines: const [
          'You can approve, dispute or mark expenses as paid.',
          'You never have to pay. Your family shares one plan.',
          'Nothing is ever edited silently. Every change stays in the '
              'history.',
        ],
        primaryLabel: 'Got it',
        onPrimary: () => Navigator.of(sheet).pop(),
      ),
    );
    _showing = false;
  }

  @override
  Widget build(BuildContext context) {
    final justJoined = ref.watch(justJoinedProvider);
    final family = ref.watch(familyProvider).value;
    if (justJoined && family != null && !_showing) {
      _showing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _show(family);
      });
    }
    return const SizedBox.shrink();
  }
}
