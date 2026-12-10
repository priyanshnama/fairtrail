import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/app_button.dart';
import '../../../core/design_system/organisms/children_editor.dart';
import '../../../core/design_system/organisms/split_picker.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/routing/app_router.dart';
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
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Set up your family')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Children', style: theme.textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.sm),
                    ChildrenEditor(
                      controllers: _children,
                      onAdd: () => setState(
                        () => _children.add(TextEditingController()),
                      ),
                      onRemove: (i) => setState(() {
                        _children.removeAt(i).dispose();
                      }),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text('Agreed split', style: theme.textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Use the split from your agreement or court order. '
                      'You can use a different split on a single expense.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SplitPicker(
                      yourShare: _yourShare,
                      onChanged: (v) => setState(() => _yourShare = v),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        _error!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      label: 'Continue',
                      busy: _busy,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => context.go(AppRoutes.join),
                      child: const Text('The other parent invited me'),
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
