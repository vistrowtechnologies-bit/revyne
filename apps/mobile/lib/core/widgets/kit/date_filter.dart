import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import 'kit_option.dart';

/// [icon] (calendar by default) + current choice + chevron. Opens a menu anchored under it,
/// titled [title], with radio choices. Picking a choice closes it and applies;
/// back or a tap outside closes it without a change.
class DateFilter<T> extends StatelessWidget {
  const DateFilter({super.key, this.title = 'Date filter', this.icon = Icons.calendar_month_outlined, required this.options, required this.value, required this.onChanged});

  final String title;

  /// Leading icon; the calendar by default.
  final IconData icon;
  final List<KitOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  String get _current {
    for (final o in options) {
      if (o.value == value) return o.label;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      tooltip: '',
      offset: const Offset(0, AppSizes.chipHeight + 6),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.input), side: BorderSide(color: AppColors.line)),
      onSelected: onChanged,
      itemBuilder: (context) => [
        PopupMenuItem<T>(
          enabled: false,
          height: AppSizes.menuItemHeight,
          child: Semantics(
            label: title,
            header: true,
            excludeSemantics: true,
            child: Text(title, style: const TextStyle(fontSize: AppFont.chip, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 0.6)),
          ),
        ),
        for (final o in options)
          PopupMenuItem<T>(
            value: o.value,
            height: 48,
            child: Semantics(
              inMutuallyExclusiveGroup: true,
              checked: o.value == value,
              selected: o.value == value,
              child: Row(children: [
                Expanded(child: Text(o.label, style: const TextStyle(fontSize: AppFont.cardTitle, fontWeight: FontWeight.w600, color: AppColors.ink))),
                Icon(o.value == value ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 20, color: o.value == value ? AppColors.primary : AppColors.outline),
              ]),
            ),
          ),
      ],
      child: Semantics(
        button: true,
        label: '$title: $_current',
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            widthFactor: 1,
            child: Container(
              height: AppSizes.chipHeight,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: ShapeDecoration(color: Colors.white, shape: StadiumBorder(side: BorderSide(color: AppColors.line))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 18, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(_current, style: const TextStyle(fontSize: AppFont.body, fontWeight: FontWeight.w700, color: AppColors.ink)),
                const SizedBox(width: 2),
                const Icon(Icons.expand_more, size: 18, color: AppColors.muted),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
