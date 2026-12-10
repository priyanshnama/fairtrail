import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

class BottomBarItem {
  const BottomBarItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// Bottom bar with a raised amber add button in the centre. [items] are split
/// evenly either side of it (2 + 2 in the mock). Pure UI.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    required this.onAdd,
    this.addLabel = 'Add expense',
  });

  final List<BottomBarItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;

  /// Accessibility label for the add button.
  final String addLabel;

  Widget _item(BuildContext context, int i) {
    final p = context.palette;
    final selected = i == currentIndex;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => onSelected(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 52,
              height: 30,
              decoration: BoxDecoration(
                color: selected ? p.brandSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                items[i].icon,
                size: 22,
                color: selected ? p.onBrandSoft : p.muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              items[i].label,
              maxLines: 1,
              style: AppText.pill.copyWith(
                color: selected ? p.onBrandSoft : p.muted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final half = items.length ~/ 2;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          height: 72,
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: p.hairlineSoft),
            boxShadow: [
              BoxShadow(
                color: p.ink.withValues(alpha: 0.10),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              const SizedBox(width: 6),
              for (var i = 0; i < half; i++) _item(context, i),
              Semantics(
                button: true,
                label: addLabel,
                child: GestureDetector(
                  onTap: onAdd,
                  child: Container(
                    width: 56,
                    height: 56,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: p.accent,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: p.accent.withValues(alpha: 0.45),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Icon(Icons.add, color: p.onAccent, size: 28),
                  ),
                ),
              ),
              for (var i = half; i < items.length; i++) _item(context, i),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}
