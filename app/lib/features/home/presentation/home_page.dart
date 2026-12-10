import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/tokens/app_tokens.dart';
import '../../auth/application/auth_providers.dart';
import '../../family/application/family_providers.dart';

/// Placeholder home. Expenses, balance and invites land here next.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyProvider).value;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fairtrail'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: family == null
            ? const SizedBox.shrink()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your family', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Children: ${family.children.map((c) => c.name).join(', ')}',
                  ),
                  Text(
                    'Split: ${family.defaultSplitA}/${100 - family.defaultSplitA}',
                  ),
                ],
              ),
      ),
    );
  }
}
