import 'package:material_ui/material_ui.dart';

import '../atoms/app_text_field.dart';
import '../tokens/app_tokens.dart';

/// A list of child-name fields with add and remove. The parent owns the
/// controllers (so it can read them on submit); this widget only lays them out.
class ChildrenEditor extends StatelessWidget {
  const ChildrenEditor({
    super.key,
    required this.controllers,
    this.onAdd,
    required this.onRemove,
  });

  final List<TextEditingController> controllers;

  /// Null hides the "Add another child" button.
  final VoidCallback? onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < controllers.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: controllers[i],
                    label: controllers.length == 1
                        ? "Child's name"
                        : "Child ${i + 1}'s name",
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                ),
                if (controllers.length > 1)
                  IconButton(
                    tooltip: 'Remove',
                    onPressed: () => onRemove(i),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
        if (onAdd != null)
          TextButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Add another child'),
          ),
      ],
    );
  }
}
