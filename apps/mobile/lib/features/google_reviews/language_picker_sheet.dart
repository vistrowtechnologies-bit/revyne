import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import 'reply_settings.dart';
import 'tr_scope.dart';

/// Opens the searchable list of every reply language the backend supports
/// (the values of [ReplyLanguage]). Returns the tapped language, or null.
Future<ReplyLanguage?> showLanguagePicker(
  BuildContext context, {
  required ReplyLanguage selected,
}) {
  return showModalBottomSheet<ReplyLanguage>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.dialog)),
    ),
    builder: (_) => LanguagePickerSheet(selected: selected),
  );
}

class LanguagePickerSheet extends StatefulWidget {
  const LanguagePickerSheet({
    super.key,
    required this.selected,
    this.languages = ReplyLanguage.values,
  });

  final ReplyLanguage selected;
  final List<ReplyLanguage> languages;

  @override
  State<LanguagePickerSheet> createState() => _LanguagePickerSheetState();
}

class _LanguagePickerSheetState extends State<LanguagePickerSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) => TrBuilder(builder: _sheet);

  Widget _sheet(BuildContext context, Tr t) {
    final q = _q.trim().toLowerCase();
    final shown = [
      for (final l in widget.languages)
        if (q.isEmpty || l.label.toLowerCase().contains(q) || replyLanguageLabel(l, t).toLowerCase().contains(q)) l,
    ];
    final height = MediaQuery.sizeOf(context).height * 0.7;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
              child: Semantics(
                header: true,
                child: Text(
                  t('replyset.language'),
                  style: const TextStyle(
                    fontSize: AppFont.page,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: TextField(
                autofocus: false,
                onChanged: (v) => setState(() => _q = v),
                decoration: InputDecoration(
                  hintText: t('replyset.searchLanguages'),
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Expanded(
              child: shown.isEmpty
                  ? const Center(
                      child: Text(
                        'No language found',
                        style: TextStyle(fontSize: AppFont.body, color: AppColors.muted),
                      ),
                    )
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (_, i) {
                        final l = shown[i];
                        final sel = l == widget.selected;
                        return ListTile(
                          minTileHeight: 48,
                          title: Text(
                            replyLanguageLabel(l, t),
                            style: const TextStyle(fontSize: AppFont.body, color: AppColors.ink),
                          ),
                          trailing: sel
                              ? Icon(Icons.check_rounded, color: AppColors.primary)
                              : null,
                          selected: sel,
                          onTap: () => Navigator.of(context).pop(l),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
