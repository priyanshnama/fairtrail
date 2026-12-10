import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';

class FilterChipOption {
  const FilterChipOption({required this.label, required this.selected});
  final String label;
  final bool selected;
}

/// A labelled, horizontally scrolling row of filter chips. Pure UI: tapping
/// chip `i` calls [onTap] with `i`.
class FilterChipRow extends StatelessWidget {
  const FilterChipRow({
    super.key,
    required this.label,
    required this.options,
    required this.onTap,
  });

  final String label;
  final List<FilterChipOption> options;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.lg),
            child: Text(label, style: Theme.of(context).textTheme.labelMedium),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: AppSpacing.lg),
              child: Row(
                children: [
                  for (var i = 0; i < options.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: FilterChip(
                        label: Text(options[i].label),
                        selected: options[i].selected,
                        onSelected: (_) => onTap(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
