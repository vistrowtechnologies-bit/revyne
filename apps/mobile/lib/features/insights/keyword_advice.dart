// "Keywords to use": which of the business's real Google search terms are
// missing from its Google description and recent posts. Uses only what Google
// reports; RevYne has no search-volume data. Nothing is posted or sent to Google.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/ui.dart';
import '../business/business_repository.dart';
import '../google_content/content_sections.dart';

/// One search term that is missing from the description and/or recent posts.
class KeywordGap {
  const KeywordGap({
    required this.keyword,
    this.count,
    this.below,
    this.inDescription = false,
    this.inPosts = false,
    this.partialDescription = false,
    this.partialPosts = false,
    this.missing = 'none',
    this.reason = '',
  });

  final String keyword;
  final int? count; // exact count Google reported
  final int? below; // Google hid a small count: "< below"
  final bool inDescription;
  final bool inPosts;
  final bool partialDescription;
  final bool partialPosts;
  final String missing; // 'both' | 'description' | 'posts' | 'none'
  final String reason;

  factory KeywordGap.fromJson(Map<String, dynamic> json) => KeywordGap(
        keyword: json['keyword'] as String? ?? '',
        count: (json['count'] as num?)?.toInt(),
        below: (json['below'] as num?)?.toInt(),
        inDescription: json['inDescription'] == true,
        inPosts: json['inPosts'] == true,
        partialDescription: json['partialDescription'] == true,
        partialPosts: json['partialPosts'] == true,
        missing: json['missing'] as String? ?? 'none',
        reason: json['reason'] as String? ?? '',
      );
}

class KeywordAdvice {
  const KeywordAdvice({
    this.gaps = const [],
    this.covered = const [],
    this.skippedBrand = const [],
    this.descriptionEmpty = false,
    this.postsChecked,
    this.keywordsSeen = 0,
  });

  final List<KeywordGap> gaps;
  final List<KeywordGap> covered; // already in the description and a recent post
  final List<String> skippedBrand;
  final bool descriptionEmpty;
  final int? postsChecked; // null when posts could not be read
  final int keywordsSeen;

  factory KeywordAdvice.fromJson(Map<String, dynamic> json) => KeywordAdvice(
        gaps: [for (final g in (json['gaps'] as List? ?? const [])) if (g is Map) KeywordGap.fromJson(Map<String, dynamic>.from(g))],
        covered: [
          for (final c in (json['covered'] as List? ?? const []))
            if (c is Map)
              KeywordGap.fromJson({'inDescription': true, 'inPosts': true, ...Map<String, dynamic>.from(c)})
            else if (c is String)
              KeywordGap(keyword: c, inDescription: true, inPosts: true),
        ],
        skippedBrand: _strings(json['skippedBrand']),
        descriptionEmpty: json['descriptionEmpty'] == true,
        postsChecked: (json['postsChecked'] as num?)?.toInt(),
        keywordsSeen: (json['keywordsSeen'] as num?)?.toInt() ?? 0,
      );

  static List<String> _strings(Object? v) => [for (final s in (v as List? ?? const [])) if (s is String) s];
}

/// Where the keyword is missing, in words.
String keywordWhere(KeywordGap g) => g.missing == 'both'
    ? 'Not in description or posts'
    : g.missing == 'description'
        ? 'Not in description'
        : 'Not in recent posts';

/// What Google reported for the term: exact count, "< N" for a hidden small count, or nothing.
String keywordSeen(KeywordGap g) => g.count != null
    ? 'Google: ${g.count}'
    : g.below != null
        ? 'Google: < ${g.below}'
        : '';

/// Expected, non-error outcomes the gbp-keywords function reports.
enum KeywordsBlock { notLinked, reconnect, apiNotApproved }

class KeywordAdviceException implements Exception {
  const KeywordAdviceException(this.message, {this.block});
  final String message;
  final KeywordsBlock? block;
  @override
  String toString() => message;
}

class KeywordAdviceRepository {
  KeywordAdviceRepository(this._client);

  final SupabaseClient _client;

  Future<KeywordAdvice> gaps() async {
    Map<String, dynamic> data;
    try {
      final res = await _client.functions.invoke('gbp-keywords', body: {'action': 'gaps'});
      data = Map<String, dynamic>.from(res.data as Map);
    } on FunctionException catch (e) {
      final details = e.details;
      final message = details is Map && details['error'] is String ? details['error'] as String : null;
      throw KeywordAdviceException(message ?? 'Could not reach Google right now. Please try again.');
    }
    switch (data['status']) {
      case 'ok':
        return KeywordAdvice.fromJson(data);
      case 'not_linked':
        throw const KeywordAdviceException('Link your Google Business Profile first.', block: KeywordsBlock.notLinked);
      case 'reconnect':
        throw const KeywordAdviceException('Google access expired. Please connect your Google profile again.', block: KeywordsBlock.reconnect);
      case 'api_not_approved':
        throw const KeywordAdviceException('Google has not switched on this feature for RevYne yet.', block: KeywordsBlock.apiNotApproved);
      default:
        throw KeywordAdviceException(data['message'] as String? ?? 'Something went wrong. Please try again.');
    }
  }
}

final keywordAdviceRepositoryProvider =
    Provider<KeywordAdviceRepository>((ref) => KeywordAdviceRepository(ref.watch(supabaseProvider)));

/// No automatic retry (Riverpod 3 would otherwise retry a failed load forever);
/// the owner sees the reason and taps "Try again".
final keywordAdviceProvider = FutureProvider<KeywordAdvice>(retry: (_, _) => null, (ref) async {
  final business = await ref.watch(myBusinessProvider.future);
  if (business == null || !business.isVerified) {
    throw const KeywordAdviceException('Link your Google Business Profile first.', block: KeywordsBlock.notLinked);
  }
  return ref.watch(keywordAdviceRepositoryProvider).gaps();
});

class KeywordAdviceSection extends ConsumerWidget {
  const KeywordAdviceSection({super.key});

  static const _disclaimer =
      'Google gives keyword hints, not rankings, and RevYne does not know how many people search for a term. Numbers shown are exactly what Google reports for your profile, and '
      '"< N" means Google hides a small count. Missing only means the words are not written in your description or recent posts; adding them does not guarantee a better position. '
      'Write posts in your own words and check them before publishing.';

  static const _noteStyle = TextStyle(color: AppColors.muted, fontSize: AppFont.body);

  Widget _note(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), child: child);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(keywordAdviceProvider);
    final Widget body = async.when(
      loading: () => const SkeletonPulse(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SkLine(0.4, height: 14),
            SizedBox(height: 10),
            SkLine(0.9),
            SizedBox(height: 6),
            SkLine(0.6),
          ]),
        ),
      ),
      error: (e, _) {
        if (e is KeywordAdviceException && e.block == KeywordsBlock.notLinked) {
          return _note(const Text('Link your Google profile to see which of your search terms are missing from your profile.', style: _noteStyle));
        }
        final message = e is KeywordAdviceException ? e.message : 'Something went wrong. Please try again.';
        return _note(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(message, style: _noteStyle),
          TextButton.icon(
            onPressed: () => ref.invalidate(keywordAdviceProvider),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Try again'),
          ),
        ]));
      },
      data: (v) {
        if (v.keywordsSeen == 0) {
          return _note(const Text('Google has not shown search terms for your profile yet, so there is nothing to compare.', style: _noteStyle));
        }
        final rows = [...v.gaps, ...v.covered];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (v.gaps.isEmpty)
            _note(const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Nothing missing.', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
              Text('Every search term Google showed appears in your description and in a recent post.', style: _noteStyle),
            ])),
          for (final (i, g) in rows.indexed) ...[
            if (i > 0 || v.gaps.isEmpty) const Divider(indent: 16, endIndent: 16),
            _KeywordRow(term: g, missing: i < v.gaps.length),
          ],
          if (v.skippedBrand.isNotEmpty)
            _note(Text('Your business name searches are left out: ${v.skippedBrand.join(', ')}', key: const Key('keywords-brand-line'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip))),
          if (v.descriptionEmpty) _note(const Text('Your Google description is empty, so every term counts as missing from it.', style: _noteStyle)),
          if (v.postsChecked == null) _note(const Text('RevYne could not read your recent posts just now, so post checks may be wrong.', style: _noteStyle)),
        ]);
      },
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHeader(title: 'Keywords to use'),
      const SizedBox(height: AppSpacing.sm),
      AppCard(padding: const EdgeInsets.symmetric(vertical: 6), child: body),
      const SizedBox(height: AppSpacing.sm),
      const Text(_disclaimer, style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
    ]);
  }
}

class _KeywordRow extends ConsumerWidget {
  const _KeywordRow({required this.term, required this.missing});
  final KeywordGap term;
  final bool missing; // missing from the description and/or recent posts

  Widget _tick(String label, bool present) => Semantics(
        label: present ? '$label: yes' : '$label: no',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(present ? Icons.check_circle_rounded : Icons.remove_rounded,
              size: 18, color: present ? AppColors.success : AppColors.muted),
          const SizedBox(width: 4),
          Flexible(child: Text(label, style: TextStyle(fontSize: AppFont.chip, color: present ? AppColors.ink : AppColors.muted))),
        ]),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seen = keywordSeen(term);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(term.keyword, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle))),
          if (seen.isNotEmpty) Text(seen, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.chip, color: AppColors.violet700)),
        ]),
        const SizedBox(height: 4),
        Wrap(spacing: 14, runSpacing: 4, children: [
          _tick('In your description', term.inDescription && !term.partialDescription),
          _tick('In your recent posts', term.inPosts && !term.partialPosts),
        ]),
        if (missing && term.reason.isNotEmpty) Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(term.reason, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
        ),
        if (missing)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => startNewPost(context, ref, initialBrief: term.keyword),
              icon: const Icon(Icons.edit, size: 18),
              label: const Text('Write a post about this'),
            ),
          )
        else
          const SizedBox(height: 8),
      ]),
    );
  }
}
