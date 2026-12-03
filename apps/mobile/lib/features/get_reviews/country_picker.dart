import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import 'phone.dart';

/// Country code picker: a "Popular" group (India, United States, United Kingdom,
/// United Arab Emirates, Australia), then everyone else A to Z. Search matches
/// the name or the dial code across both groups. Returns the country code.
Future<String?> showCountryPicker(BuildContext context, {required String value}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.dialog))),
    builder: (_) => _CountrySheet(value: value),
  );
}

/// Countries matching [query] by name or dial code, in picker order.
List<Country> filterCountries(String query) {
  final term = query.trim().toLowerCase().replaceFirst(RegExp(r'^\+'), '');
  final all = pickerCountries;
  if (term.isEmpty) return all;
  return all.where((c) => c.name.toLowerCase().contains(term) || c.dial.contains(term)).toList();
}

class _CountrySheet extends ConsumerStatefulWidget {
  const _CountrySheet({required this.value});
  final String value;

  @override
  ConsumerState<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends ConsumerState<_CountrySheet> {
  String _q = '';

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSizes.screenMargin, AppSpacing.sm, AppSizes.screenMargin, 4),
        child: Semantics(
          header: true,
          child: Text(text.toUpperCase(), style: const TextStyle(fontSize: AppFont.caption, fontWeight: FontWeight.w800, color: AppColors.muted, letterSpacing: 0.8)),
        ),
      );

  Widget _row(Country c) {
    final on = c.code == widget.value;
    return Semantics(
      selected: on,
      button: true,
      label: '${c.name}, +${c.dial}',
      excludeSemantics: true,
      onTap: () => Navigator.of(context).pop(c.code),
      child: InkWell(
        onTap: () => Navigator.of(context).pop(c.code),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          color: on ? AppColors.violet50 : null,
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenMargin),
          child: Row(children: [
            Expanded(child: Text(c.name, style: TextStyle(fontSize: AppFont.cardTitle, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: AppColors.ink))),
            Padding(padding: const EdgeInsets.only(left: 8), child: Text('+${c.dial}', style: const TextStyle(fontSize: AppFont.chip, color: AppColors.muted))),
            if (on) Padding(padding: const EdgeInsets.only(left: 8), child: Icon(Icons.check, size: 20, color: AppColors.primary)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final searching = _q.trim().isNotEmpty;
    final shown = filterCountries(_q);
    final items = <Widget>[];
    if (searching) {
      items.addAll(shown.map(_row));
    } else {
      items.add(_header('Popular'));
      items.addAll(popularCountries.map(_row));
      items.add(_header('All countries'));
      items.addAll(otherCountries.map(_row));
    }
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.screenMargin, AppSpacing.md, AppSpacing.sm, AppSpacing.sm),
            child: Row(children: [
              Expanded(child: Semantics(header: true, child: Text(trWatch(ref, 'getReviews.countryCode'), style: const TextStyle(fontSize: AppFont.section, fontWeight: FontWeight.w800, color: AppColors.ink)))),
              IconButton(
                tooltip: trWatch(ref, 'common.close'),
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
              decoration: InputDecoration(hintText: trWatch(ref, 'getReviews.searchCountries'), prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.outline)),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: shown.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Align(alignment: Alignment.topCenter, child: Text(trWatch(ref, 'kit.noMatch', args: {'q': _q}), style: const TextStyle(color: AppColors.muted))),
                  )
                : ListView(children: items),
          ),
        ]),
      ),
    );
  }
}
