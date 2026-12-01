import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import 'kit_option.dart';

/// Pick one item from a long list (country, language) with a search box, in a
/// modal bottom sheet. Returns the picked value, or null when dismissed.
/// Matches [KitOption.label] and [KitOption.hint] (native script).
Future<T?> showSearchPicker<T>(
  BuildContext context, {
  required String title,
  required List<KitOption<T>> options,
  T? value,
  String searchLabel = 'Search',
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.dialog))),
    builder: (_) => _SearchPickerSheet<T>(title: title, options: options, value: value, searchLabel: searchLabel),
  );
}

class _SearchPickerSheet<T> extends StatefulWidget {
  const _SearchPickerSheet({required this.title, required this.options, required this.value, required this.searchLabel});
  final String title;
  final List<KitOption<T>> options;
  final T? value;
  final String searchLabel;

  @override
  State<_SearchPickerSheet<T>> createState() => _SearchPickerSheetState<T>();
}

class _SearchPickerSheetState<T> extends State<_SearchPickerSheet<T>> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final term = _q.trim().toLowerCase();
    final shown = term.isEmpty
        ? widget.options
        : widget.options.where((o) => o.label.toLowerCase().contains(term) || (o.hint ?? '').toLowerCase().contains(term)).toList();
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.screenMargin, AppSpacing.md, AppSpacing.sm, AppSpacing.sm),
            child: Row(children: [
              Expanded(child: Semantics(header: true, child: Text(widget.title, style: const TextStyle(fontSize: AppFont.section, fontWeight: FontWeight.w800, color: AppColors.ink)))),
              IconButton(
                tooltip: 'Close',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, size: 22, color: AppColors.muted),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenMargin),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _q = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: widget.searchLabel,
                prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.outline),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: shown.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Align(alignment: Alignment.topCenter, child: Text('No match for "$_q"', style: const TextStyle(color: AppColors.muted))),
                  )
                : ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (context, i) {
                      final o = shown[i];
                      final on = o.value == widget.value;
                      return Semantics(
                        selected: on,
                        button: true,
                        label: o.hint == null ? o.label : '${o.label}, ${o.hint}',
                        excludeSemantics: true,
                        onTap: () => Navigator.of(context).pop(o.value),
                        child: InkWell(
                          onTap: () => Navigator.of(context).pop(o.value),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            color: on ? AppColors.violet50 : null,
                            padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenMargin),
                            child: Row(children: [
                              if (o.icon != null) ...[Icon(o.icon, size: 20, color: AppColors.muted), const SizedBox(width: AppSpacing.gutter)],
                              Expanded(child: Text(o.label, style: TextStyle(fontSize: AppFont.cardTitle, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: AppColors.ink))),
                              if (o.hint != null) Padding(padding: const EdgeInsets.only(left: 8), child: Text(o.hint!, style: const TextStyle(fontSize: AppFont.chip, color: AppColors.muted))),
                              if (on) Padding(padding: const EdgeInsets.only(left: 8), child: Icon(Icons.check, size: 20, color: AppColors.primary)),
                            ]),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}
