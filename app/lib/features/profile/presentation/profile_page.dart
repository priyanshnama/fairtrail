import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/molecules/section_header.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../core/routing/app_router.dart';
import '../../auth/application/auth_providers.dart';
import '../../family/application/family_providers.dart';
import '../../legal/application/legal_links.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../notifications/presentation/notifications_prompt.dart';

/// Profile: who the family is, the settings, and Sign out as the last row.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final family = ref.watch(familyProvider).value;
    final names = family?.children.map((c) => c.name).join(' & ') ?? '';
    final push = ref.watch(notificationsControllerProvider);

    return Scaffold(
      backgroundColor: p.ground,
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: [
          _Card(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: p.brandSoft,
                  child: Icon(Icons.person, color: p.onBrandSoft, size: 28),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your profile',
                        style: AppText.title.copyWith(color: p.ink),
                      ),
                      if (names.isNotEmpty)
                        Text(
                          "$names's family",
                          style: AppText.label.copyWith(color: p.muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(title: 'Settings'),
          const SizedBox(height: AppSpacing.sm),
          _Card(
            child: Column(
              children: [
                _Row(
                  icon: Icons.notifications_outlined,
                  title: 'Notifications',
                  trailing: switch (push) {
                    NotificationsStatus.on => 'On',
                    NotificationsStatus.denied => 'Blocked in system settings',
                    NotificationsStatus.off => 'Turn on',
                    _ => null,
                  },
                  onTap: push == NotificationsStatus.off
                      ? () async {
                          final notifications = ref.read(
                            notificationsControllerProvider.notifier,
                          );
                          if (await confirmTurnOnNotifications(context)) {
                            await notifications.enable();
                          }
                        }
                      : null,
                ),
                Divider(height: 1, color: p.hairlineSoft),
                _Row(
                  icon: Icons.help_outline,
                  title: 'How Fairtrail works',
                  onTap: () => context.push(AppRoutes.guide),
                ),
                Divider(height: 1, color: p.hairlineSoft),
                _Row(
                  icon: Icons.event_repeat,
                  title: 'Recurring expenses',
                  onTap: () => context.push(AppRoutes.recurring),
                ),
                Divider(height: 1, color: p.hairlineSoft),
                _Row(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Privacy and terms',
                  onTap: () => _showLegal(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _Card(
            child: _Row(
              icon: Icons.logout,
              title: 'Sign out',
              color: p.danger,
              onTap: () async {
                await ref
                    .read(notificationsControllerProvider.notifier)
                    .unregisterThisDevice();
                await ref.read(authRepositoryProvider).signOut();
              },
            ),
          ),
        ],
      ),
    );
  }
}

void _showLegal(BuildContext context, WidgetRef ref) {
  final open = ref.read(urlOpenerProvider);
  showModalBottomSheet<void>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: const Text('Privacy policy'),
            onTap: () {
              Navigator.of(sheet).pop();
              open(LegalLinks.privacy);
            },
          ),
          ListTile(
            title: const Text('Terms of use'),
            onTap: () {
              Navigator.of(sheet).pop();
              open(LegalLinks.terms);
            },
          ),
        ],
      ),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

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
      child: child,
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.trailing,
    this.color,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? trailing;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = color ?? p.ink;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          children: [
            Icon(icon, color: c),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(title, style: AppText.label.copyWith(color: c)),
            ),
            if (trailing != null)
              Text(trailing!, style: AppText.caption.copyWith(color: p.muted)),
            if (onTap != null && color == null) ...[
              const SizedBox(width: AppSpacing.xs),
              Icon(Icons.chevron_right, color: p.muted),
            ],
          ],
        ),
      ),
    );
  }
}
