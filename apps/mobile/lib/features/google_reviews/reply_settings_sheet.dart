import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/kit.dart';
import '../../core/widgets/ui.dart';
import '../business/business_repository.dart';
import 'language_picker_sheet.dart';
import 'reply_samples.dart';
import 'reply_settings.dart';
import 'tr_scope.dart';

const replySettingsSaveError =
    'Could not save. Check your connection and try again.';

/// Per-rating AI reply settings. Changes only how AI drafts are written; the
/// owner still edits and confirms every reply before it is posted.
class ReplySettingsSheet extends StatefulWidget {
  const ReplySettingsSheet({
    super.key,
    required this.initial,
    required this.businessName,
    required this.onSave,
    this.category,
  });

  final ReplySettings initial;
  final String businessName;

  /// Business.category, used only to pick the sample reply text.
  final String? category;

  /// Saves the settings; throw to report failure (the sheet stays open).
  final Future<void> Function(ReplySettings settings) onSave;

  /// Opens the sheet from the loaded business. If the business cannot be loaded
  /// the sheet still opens with defaults and Save reports a failure.
  static Future<bool?> show(BuildContext context, WidgetRef ref) async {
    var business = ref.read(myBusinessProvider).asData?.value;
    if (business == null) {
      try {
        business = await ref.read(myBusinessProvider.future);
      } catch (_) {
        business = null;
      }
    }
    if (!context.mounted) return null;
    final b = business;
    return showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.dialog),
        ),
      ),
      builder: (_) => ReplySettingsSheet(
        initial: b?.replySettings ?? ReplySettings.none,
        businessName: b?.name ?? 'our business',
        category: b?.category,
        onSave: (s) async {
          if (b == null) throw StateError('No business loaded');
          await ref
              .read(businessRepositoryProvider)
              .updateReplySettings(b.id, s);
          ref.invalidate(myBusinessProvider);
        },
      ),
    );
  }

  @override
  State<ReplySettingsSheet> createState() => _ReplySettingsSheetState();
}

class _ReplySettingsSheetState extends State<ReplySettingsSheet> {
  late ReplySettings _s = widget.initial;
  ReplyGroup _group = ReplyGroup.high;
  bool _busy = false;
  String? _error;
  Tr _t = (key, {args = const {}}) => translate(AppLanguage.en, key, args: args);

  GroupSettings get _cur => _s.of(_group);

  void _set(GroupSettings g) => setState(() => _s = _s.withGroup(_group, g));

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(_s);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _t('replyset.saveFailed');
        });
      }
    }
  }

  static const _stops = [
    ReplyLength.ultraShort,
    ReplyLength.short,
    ReplyLength.medium,
    ReplyLength.long,
  ];
  static const _stopKeys = ['replyset.stop.ultra_short', 'replyset.stop.short', 'replyset.stop.medium', 'replyset.stop.long'];
  List<String> get _stopNames => [for (final k in _stopKeys) _t(k)];

  static const _quickLanguages = [
    ReplyLanguage.same,
    ReplyLanguage.en,
    ReplyLanguage.hi,
  ];

  String _sample() {
    final lang = _cur.language;
    if (lang == ReplyLanguage.hi || lang == ReplyLanguage.hinglish) {
      return sampleReply(_group, _cur, widget.businessName);
    }
    return categorySampleReply(
      category: widget.category,
      group: _group,
      businessName: widget.businessName,
      length: _cur.length,
    );
  }

  Widget _lengthControl() {
    final auto = _cur.length == ReplyLength.auto;
    final idx = auto ? 2 : _stops.indexOf(_cur.length);
    final names = _stopNames;
    final name = auto ? 'AI chooses the length' : names[idx];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  fontSize: AppFont.cardTitle,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
            FilterChips<bool>(
              label: 'Automatic length',
              value: auto,
              onChanged: (_) => _set(
                _cur.copyWith(
                  length: auto ? ReplyLength.medium : ReplyLength.auto,
                ),
              ),
              options: [KitOption(true, _t('replyset.auto'))],
            ),
          ],
        ),
        Semantics(
          label: _t('replyset.length'),
          value: auto ? _t('replyset.auto') : names[idx],
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 6,
              activeTrackColor: AppColors.primary,
              inactiveTrackColor: AppColors.line,
              thumbColor: AppColors.primary,
              disabledActiveTrackColor: AppColors.line,
              disabledThumbColor: AppColors.muted,
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 24),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12),
              tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 3),
              activeTickMarkColor: Colors.white,
              inactiveTickMarkColor: AppColors.muted,
            ),
            child: SizedBox(
              height: 48,
              child: Slider(
                value: idx.toDouble(),
                min: 0,
                max: 3,
                divisions: 3,
                label: names[idx],
                semanticFormatterCallback: (v) => names[v.round()],
                onChanged: auto
                    ? null
                    : (v) => _set(_cur.copyWith(length: _stops[v.round()])),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Align(
                    alignment: i == 0
                        ? Alignment.centerLeft
                        : i == 3
                        ? Alignment.centerRight
                        : Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        names[i],
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: AppFont.chip,
                          fontWeight: !auto && i == idx
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: !auto && i == idx
                              ? AppColors.ink
                              : AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
    child: Text(
      t,
      style: TextStyle(
        fontSize: AppFont.chip,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
        color: AppColors.muted,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => TrBuilder(
    builder: (context, t) {
      _t = t;
      return _sheet(context);
    },
  );

  Widget _sheet(BuildContext context) {
    final muted = TextStyle(fontSize: AppFont.chip, color: AppColors.muted);
    return PopScope(
      canPop: !_busy,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        _t('replyset.title'),
                        style: const TextStyle(
                          fontSize: AppFont.page,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _t('replyset.intro'),
                      style: muted,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FilterChips<ReplyGroup>(
                      label: _t('replyset.group'),
                      value: _group,
                      onChanged: (g) => setState(() => _group = g),
                      options: [
                        for (final g in ReplyGroup.values)
                          KitOption(g, _t('replyset.group.${g.wire}')),
                      ],
                    ),
                    Text(_t('replyset.note.${_group.wire}'), style: muted),
                    const SizedBox(height: AppSpacing.md),
                    _label('SAMPLE REPLY'),
                    Semantics(
                      liveRegion: true,
                      label: 'Sample reply',
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.gutter),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(AppRadius.input),
                        ),
                        child: Text(
                          _sample(),
                          style: const TextStyle(
                            fontSize: AppFont.cardTitle,
                            height: 1.4,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                    if (!const [
                      ReplyLanguage.same,
                      ReplyLanguage.en,
                      ReplyLanguage.hi,
                      ReplyLanguage.hinglish,
                    ].contains(_cur.language)) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Sample shown in English. Real replies are written in ${_cur.language.englishName}.',
                        key: const Key('sample-english-note'),
                        style: const TextStyle(
                          fontSize: AppFont.chip,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Illustrative text only, never sent. Real drafts answer what each review says${_cur.language == ReplyLanguage.same ? ', in the language of the review' : ''}.',
                      style: const TextStyle(
                        fontSize: AppFont.chip,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _label(_t('replyset.length').toUpperCase()),
                    _lengthControl(),
                    const SizedBox(height: AppSpacing.sm),
                    _label(_t('replyset.language').toUpperCase()),
                    FilterChips<ReplyLanguage?>(
                      wrap: true,
                      label: _t('replyset.language'),
                      value: _cur.language,
                      onChanged: (v) async {
                        if (v != null) {
                          _set(_cur.copyWith(language: v));
                          return;
                        }
                        final picked = await showLanguagePicker(
                          context,
                          selected: _cur.language,
                        );
                        if (picked != null && mounted) {
                          _set(_cur.copyWith(language: picked));
                        }
                      },
                      options: [
                        for (final o in [
                          ..._quickLanguages,
                          if (!_quickLanguages.contains(_cur.language))
                            _cur.language,
                        ])
                          KitOption<ReplyLanguage?>(o, replyLanguageLabel(o, _t)),
                        KitOption<ReplyLanguage?>(null, _t('replyset.more')),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Center(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(96, 48),
                        ),
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).pop(false),
                        child: Text(_t('common.cancel')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.line)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            fontSize: AppFont.body,
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                    ),
                  Semantics(
                    button: true,
                    label: 'Save reply settings',
                    excludeSemantics: true,
                    onTap: _busy ? null : _save,
                    child: GradientButton(
                      label: _t('replyset.save'),
                      icon: Icons.check_rounded,
                      busy: _busy,
                      onPressed: _busy ? null : _save,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
