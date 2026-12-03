import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/kit.dart';
import '../../core/widgets/ui.dart';
import '../business/business.dart';
import '../business/business_repository.dart';
import '../google_profile/profile_repository.dart';
import '../google_reviews/reply_settings_sheet.dart';
import '../onboarding/options.dart';
import '../shell/app_header.dart' show MenuAction;
import 'account_logic.dart';
import 'account_sections.dart' show FillRows, trOr;
import 'festival_religions.dart';
import 'posting_time.dart';

/// How many preference fields are filled, as (done, total). Counted from real
/// data only: the three review-page fields, the five Google basics (only when
/// the business is verified and its profile [google] has loaded) and the
/// posting time.
(int, int) preferencesProgress({required Business? business, GbpProfile? google, PostingSlot? slot}) {
  if (business == null) return (0, 0);
  final review = _reviewItems(business);
  var done = filledCount(review);
  var total = review.length;
  if (business.isVerified && google != null) {
    final g = _googleItems(google);
    done += filledCount(g);
    total += g.length;
  }
  total += 1;
  if (slot != null) done += 1;
  return (done, total);
}

String _toneLabel(String v) => [for (final (id, label, _) in replyToneOptions) if (id == v) label].firstOrNull ?? v;
String _langLabel(String c) => [for (final (id, label) in reviewLanguageOptions) if (id == c) label].firstOrNull ?? c;

List<FillItem> _reviewItems(Business b) => reviewPageItems(
      products: b.products,
      reviewLanguages: b.reviewLanguages,
      replyTone: b.replyTone,
      toneLabel: _toneLabel,
      langLabel: _langLabel,
    );

List<FillItem> _googleItems(GbpProfile p) => googleItems(
      description: p.description,
      phone: p.phone,
      website: p.website,
      hoursCount: p.hours.length,
      primaryCategory: p.primaryCategory,
    );

/// Parses the comma-separated products text. Throws an [Exception] with a
/// message the owner can read when it breaks the same rules the old settings
/// sheet applied (60 characters each, [maxProducts] in all, no duplicates).
List<String> parseProducts(String text) {
  final out = <String>[];
  for (final raw in text.split(',')) {
    final v = raw.trim();
    if (v.isEmpty) continue;
    if (v.length > 60) throw Exception('Each product can be up to 60 characters.');
    if (out.any((p) => p.toLowerCase() == v.toLowerCase())) continue;
    out.add(v);
  }
  if (out.length > maxProducts) throw Exception('You can add up to $maxProducts products.');
  return out;
}

/// The Preferences page: products, tone and languages for the review page,
/// Google basics, and posting time, in accordion groups with fill counters.
class PreferencesScreen extends ConsumerWidget {
  const PreferencesScreen({super.key});

  Future<void> _save(WidgetRef ref, Business b, {List<String>? products, List<String>? languages, String? tone}) async {
    // updatePreferences writes all three columns, so the untouched ones must come from the LATEST
    // saved row, not from the (possibly stale) one this field was built with: otherwise saving Tone
    // right after Products would write the old products back. Awaiting the provider also waits for
    // an in-flight refetch after the previous save.
    Business base = b;
    try {
      base = await ref.read(myBusinessProvider.future) ?? b;
    } catch (_) {
      // keep b: the save below still works with what this card was built with
    }
    await ref.read(businessRepositoryProvider).updatePreferences(
          base.id,
          products: products ?? base.products,
          reviewLanguages: languages ?? base.reviewLanguages,
          replyTone: tone ?? base.replyTone,
        );
    ref.invalidate(myBusinessProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(myBusinessProvider).value;
    final slot = ref.watch(postingTimeSlotProvider);
    final religions = ref.watch(festivalReligionsProvider);
    const gap = SizedBox(height: AppSpacing.md);

    Widget review(Business b) {
      final items = _reviewItems(b);
      return FillSection(
        icon: Icons.qr_code_2_rounded,
        title: trWatch(ref, 'account.pref.review.title'),
        description: 'Products, languages and reply tone',
        done: filledCount(items),
        total: items.length,
        defaultOpen: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FieldCard(
            icon: Icons.inventory_2_outlined,
            label: trWatch(ref, 'account.fill.products'),
            placeholder: trWatch(ref, 'google.notSet'),
            value: b.products.join(', '),
            maxLength: 1200,
            onSave: (v) => _save(ref, b, products: parseProducts(v)),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 4),
            child: Text('Separate products with commas.', style: TextStyle(fontSize: AppFont.caption, color: AppColors.muted)),
          ),
          FieldCard(
            icon: Icons.record_voice_over_outlined,
            label: trWatch(ref, 'account.replyTone'),
            placeholder: trWatch(ref, 'google.notSet'),
            value: b.replyTone,
            options: [for (final (value, label, _) in replyToneOptions) KitOption(value, trOr(ref, 'account.tone.$value', label))],
            onSave: (v) => _save(ref, b, tone: v),
          ),
          const SizedBox(height: AppSpacing.sm),
          _LanguagesCard(
            languages: b.reviewLanguages,
            onSave: (codes) => _save(ref, b, languages: codes),
          ),
        ]),
      );
    }

    Widget google(Business b) {
      final profile = ref.watch(gbpProfileProvider);
      if (profile.hasValue) {
        final items = _googleItems(profile.requireValue.profile);
        return FillSection(
          icon: Icons.storefront_outlined,
          title: trWatch(ref, 'account.pref.googleBasics.title'),
          description: trWatch(ref, 'account.pref.googleBasics.desc'),
          done: filledCount(items),
          total: items.length,
          child: Column(children: [
            FillRows(items: items),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.go(Routes.google),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(trWatch(ref, 'account.pref.editOnGoogle')),
              ),
            ),
          ]),
        );
      }
      return AppCard(
        child: Text(
          trWatch(ref, profile.hasError ? 'account.pref.googleLoadError' : 'account.pref.googleLoading'),
          style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body),
        ),
      );
    }

    Widget posting() => FillSection(
          icon: Icons.schedule_rounded,
          title: trWatch(ref, 'account.pref.posting.title'),
          description: 'When to post, and how AI replies read',
          done: slot == null ? 0 : 1,
          total: 1,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FieldCard(
              icon: Icons.schedule_rounded,
              label: trWatch(ref, 'account.pref.postingTime'),
              placeholder: trWatch(ref, 'google.notSet'),
              value: slot?.id ?? '',
              options: [for (final s in PostingSlot.values) KitOption(s.id, s.display)],
              onSave: (v) => ref.read(postingTimeSlotProvider.notifier).set(PostingSlot.fromId(v)),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
              child: Text('Used as the suggested time when you schedule a post.', style: TextStyle(fontSize: AppFont.caption, color: AppColors.muted)),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                onTap: () => ReplySettingsSheet.show(context, ref),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppSizes.rowHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter, vertical: 12),
                    child: Row(children: [
                      const IconTile(Icons.auto_awesome_rounded),
                      const SizedBox(width: AppSpacing.gutter),
                      Expanded(
                        child: Text(trWatch(ref, 'account.pref.aiReply'), style: const TextStyle(fontSize: AppFont.cardTitle, fontWeight: FontWeight.w700, color: AppColors.ink)),
                      ),
                      Text(trWatch(ref, 'account.pref.byRating'), style: const TextStyle(fontSize: AppFont.body, color: AppColors.muted)),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.outline),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        );

    Widget festivals() => FillSection(
          icon: Icons.celebration_outlined,
          title: trWatch(ref, 'account.pref.festival.title'),
          description: 'Which festivals your weekly greeting covers',
          done: religions.length,
          total: FestivalReligion.values.length,
          unit: FillUnit.on,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                'Pick the festivals you celebrate. Your weekly post idea then includes a short greeting for them. All are off until you choose. You edit and confirm every post.',
                style: TextStyle(fontSize: AppFont.caption, color: AppColors.muted),
              ),
            ),
            for (final r in FestivalReligion.values)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(trWatch(ref, 'fest.${r.id}'), style: const TextStyle(fontSize: AppFont.cardTitle, fontWeight: FontWeight.w600, color: AppColors.ink)),
                  value: religions.contains(r),
                  onChanged: (_) => ref.read(festivalReligionsProvider.notifier).toggle(r),
                ),
              ),
          ]),
        );

    return Scaffold(
      appBar: AppBar(title: Text(trWatch(ref, 'nav.preferences')), actions: const [MenuAction()]),
      body: SafeArea(
        bottom: false,
        child: ListView(
          // Three groups only: build them all so an open group or a field being
          // edited keeps its state when it scrolls out of view.
          scrollCacheExtent: const ScrollCacheExtent.viewport(8),
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 120),
          children: [
            if (business != null) ...[
              review(business),
              if (business.isVerified) ...[gap, google(business)],
              gap,
            ] else ...[
              const AppCard(child: Text('Loading your business…', style: TextStyle(color: AppColors.muted, fontSize: AppFont.body))),
              gap,
            ],
            posting(),
            gap,
            festivals(),
          ],
        ),
      ),
    );
  }
}

/// Review languages as a Dhanda-style field card: pencil to edit, then chips
/// with a cancel X and a save check. Keeps the old rules: at least one
/// language, at most [maxReviewLanguages].
class _LanguagesCard extends ConsumerStatefulWidget {
  const _LanguagesCard({required this.languages, required this.onSave});

  final List<String> languages;
  final Future<void> Function(List<String> codes) onSave;

  @override
  ConsumerState<_LanguagesCard> createState() => _LanguagesCardState();
}

class _LanguagesCardState extends ConsumerState<_LanguagesCard> {
  bool _editing = false;
  bool _busy = false;
  String? _error;
  late List<String> _draft = [...widget.languages];

  void _toggle(String code) {
    setState(() {
      if (_draft.contains(code)) {
        if (_draft.length > 1) _draft = _draft.where((c) => c != code).toList();
      } else if (_draft.length < maxReviewLanguages) {
        _draft = [..._draft, code];
      }
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    final unchanged = _draft.length == widget.languages.length && _draft.every(widget.languages.contains);
    if (unchanged) {
      setState(() => _editing = false);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(_draft);
      if (!mounted) return;
      setState(() => _editing = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = tr(ref, 'account.settings.saveFailed'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _btn(IconData icon, String label, VoidCallback? onTap, {bool busy = false, Color? color}) => IconButton(
        tooltip: label,
        onPressed: onTap,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(icon, size: 22, color: onTap == null ? AppColors.outline : (color ?? AppColors.muted)),
      );

  @override
  Widget build(BuildContext context) {
    final shown = widget.languages.map(_langLabel).join(', ');
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      borderColor: _editing ? AppColors.primary : null,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const IconTile(Icons.translate_rounded),
        const SizedBox(width: AppSpacing.gutter),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(trWatch(ref, 'account.fill.languages'), style: const TextStyle(fontSize: AppFont.chip, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 0.6)),
            const SizedBox(height: 2),
            if (!_editing)
              shown.isEmpty
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: StatusPill(label: trWatch(ref, 'google.notSet'), background: AppColors.warningSoft, foreground: AppColors.warningText),
                    )
                  : Text(shown, style: const TextStyle(fontSize: AppFont.cardTitle, fontWeight: FontWeight.w600, color: AppColors.ink))
            else
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (code, label) in reviewLanguageOptions)
                    SelectChip(label: label, selected: _draft.contains(code), onTap: _busy ? () {} : () => _toggle(code)),
                ]),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Semantics(liveRegion: true, child: Text(_error!, style: const TextStyle(fontSize: AppFont.chip, color: AppColors.danger))),
              ),
          ]),
        ),
        const SizedBox(width: AppSpacing.sm),
        if (!_editing)
          _btn(Icons.edit_outlined, trWatch(ref, 'kit.editLabel', args: {'label': trWatch(ref, 'account.fill.languages')}), () => setState(() {
                _draft = [...widget.languages];
                _error = null;
                _editing = true;
              }))
        else
          Row(mainAxisSize: MainAxisSize.min, children: [
            _btn(Icons.close, trWatch(ref, 'common.cancel'), _busy ? null : () => setState(() {
                  _editing = false;
                  _error = null;
                })),
            _btn(Icons.check, trWatch(ref, 'common.save'), _busy ? null : _save, busy: _busy, color: AppColors.primary),
          ]),
      ]),
    );
  }
}
