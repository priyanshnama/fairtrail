import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/pill_button.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../application/guide_providers.dart';
import '../data/seen_flags_store.dart';

class _Section {
  const _Section(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;
}

const guideSections = [
  _Section(
    Icons.add_circle_outline,
    'Log an expense',
    'Tap the + button, enter the amount, pick the child and category, and '
        'save. It shows up in the shared list straight away.',
  ),
  _Section(
    Icons.receipt_long_outlined,
    'Receipts',
    'Attach a photo of the receipt when you log an expense. Both parents can '
        'open it from the expense.',
  ),
  _Section(
    Icons.percent,
    'Split percentages',
    'Each expense has a split: the share the person who paid covers and the '
        'share the other parent covers. You set a default when you create '
        'the family and can change it per expense.',
  ),
  _Section(
    Icons.fact_check_outlined,
    'Approve and dispute',
    'The other parent can approve an expense, dispute it with a reason, or '
        'mark it as paid once settled.',
  ),
  _Section(
    Icons.history,
    'Corrections never overwrite anything',
    'If something is wrong, the person who paid adds a correction. The '
        'original stays in the history, so every change is visible.',
  ),
  _Section(
    Icons.person_add_alt_1_outlined,
    'Invite the other parent',
    'Share an invite link from Home. Joining is free, and you can use '
        'Fairtrail on your own until they join.',
  ),
  _Section(
    Icons.picture_as_pdf_outlined,
    'Export a signed record',
    'Fairtrail Pro adds a signed PDF of your record that anyone can check '
        'for tampering. Your history and balance stay free, and Pro covers '
        'both parents.',
  ),
  _Section(
    Icons.shield_outlined,
    'What the record is, and is not',
    'Fairtrail keeps a shared record that is tamper-evident: entries can '
        'only be added, never quietly changed. It is a record, not legal '
        'advice.',
  ),
];

/// "How Fairtrail works": short sections plus buttons to replay the welcome
/// tour and the tips. Opening it dismisses the Home banner.
class GuidePage extends ConsumerStatefulWidget {
  const GuidePage({super.key});

  @override
  ConsumerState<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends ConsumerState<GuidePage> {
  @override
  void initState() {
    super.initState();
    Future(
      () => ref
          .read(seenFlagsProvider.notifier)
          .markSeen(SeenKeys.guideDismissedBanner),
    );
  }

  Future<void> _reset(Set<String> keys, String message) async {
    await ref.read(seenFlagsProvider.notifier).reset(keys);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.ground,
      appBar: AppBar(title: const Text('How Fairtrail works')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: [
          for (final s in guideSections)
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: p.hairlineSoft),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: p.brandSoft,
                    child: Icon(s.icon, color: p.onBrandSoft, size: 20),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.title,
                          style: AppText.cardTitle.copyWith(color: p.ink),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          s.body,
                          style: AppText.body.copyWith(color: p.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          PillButton(
            label: 'Show the welcome tour again',
            variant: PillButtonVariant.secondary,
            onPressed: () => _reset({
              SeenKeys.intro,
            }, 'You will see the welcome tour next time you sign in.'),
          ),
          const SizedBox(height: AppSpacing.sm),
          PillButton(
            label: 'Show tips again',
            variant: PillButtonVariant.secondary,
            onPressed: () =>
                _reset(SeenKeys.tips, 'Tips will show again as you go.'),
          ),
        ],
      ),
    );
  }
}
