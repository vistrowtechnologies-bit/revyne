import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import 'kit_option.dart';

/// One row of single-choice chips (filters, tabs inside a page). The selected
/// chip is filled with the primary colour. Scrolls sideways when it overflows.
class FilterChips<T> extends StatelessWidget {
  const FilterChips({super.key, required this.label, required this.options, required this.value, required this.onChanged});

  final String label;
  final List<KitOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: label,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.sm),
              _Chip(option: options[i], selected: options[i].value == value, onTap: () => onChanged(options[i].value)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Chip<T> extends StatelessWidget {
  const _Chip({required this.option, required this.selected, required this.onTap});
  final KitOption<T> option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink;
    final radius = BorderRadius.circular(AppRadius.chip);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      checked: selected,
      button: true,
      label: option.label,
      excludeSemantics: true,
      onTap: onTap,
      child: ConstrainedBox(
        // 48 dp touch target around the 36 dp visual chip.
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          child: AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.fast),
            curve: AppMotion.easing,
            height: AppSizes.chipHeight,
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : Colors.white,
              borderRadius: radius,
              border: Border.all(color: selected ? AppColors.primary : AppColors.line),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (option.icon != null) ...[Icon(option.icon, size: 18, color: fg), const SizedBox(width: 6)],
                    Text(option.label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
