import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_language.dart';
import '../../app/router.dart';
import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/kit.dart';
import '../../core/widgets/ui.dart';
import 'google_reviews_repository.dart';
import 'reply_settings_sheet.dart';
import 'reply_sheet.dart';
import 'review_carousel.dart';
import 'review_trend.dart';
import '../../core/widgets/skeleton.dart';
import 'tr_scope.dart';

/// Google reviews inbox: rating summary with reviews per week, reply and star filters, review cards.
enum _ReplyFilter { all, needs, replied }

class GoogleReviewsInbox extends ConsumerStatefulWidget {
  const GoogleReviewsInbox({super.key});

  @override
  ConsumerState<GoogleReviewsInbox> createState() => _GoogleReviewsInboxState();
}

class _GoogleReviewsInboxState extends ConsumerState<GoogleReviewsInbox> {
  _ReplyFilter _filter = _ReplyFilter.all;
  int? _stars; // null = all ratings
  final List<GoogleReview> _more = [];
  String? _nextToken;
  bool _loadingMore = false;
  GoogleReviewsPage? _seenFirst;

  Future<void> _refresh() async {
    _more.clear();
    _nextToken = null;
    _seenFirst = null;
    ref.invalidate(googleReviewsProvider);
    await ref.read(googleReviewsProvider.future).catchError((_) => const GoogleReviewsPage(reviews: []));
  }

  Future<void> _loadMore() async {
    if (_nextToken == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ref.read(googleReviewsRepositoryProvider).list(pageToken: _nextToken);
      setState(() {
        _more.addAll(page.reviews);
        _nextToken = page.nextPageToken;
      });
    } on GoogleReviewsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _open(GoogleReview review) async {
    final changed = await ReplySheet.show(context, review);
    if (changed == true) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(googleReviewsProvider);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: async.when(
        loading: () => ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [ListSkeleton(rows: 4, label: trWatch(ref, 'reviews.loading'))],
        ),
        error: (e, _) => _Blocked(error: e),
        data: (first) {
          if (!identical(first, _seenFirst)) {
            // A fresh first page (refresh or re-link): restart paging from it.
            _seenFirst = first;
            _more.clear();
            _nextToken = first.nextPageToken;
          }
          final all = [...first.reviews, ..._more];
          final waiting = all.where((r) => r.needsReply).length;
          final replied = all.length - waiting;
          final shown = all
              .where((r) => (_filter == _ReplyFilter.all || (_filter == _ReplyFilter.needs) == r.needsReply) && (_stars == null || r.rating == _stars))
              .toList();
          final filtered = _filter != _ReplyFilter.all || _stars != null;
          final caughtUp = _filter == _ReplyFilter.needs && _stars == null;

          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 120),
            children: [
              if (all.isNotEmpty) ...[
                GoogleRatingSummary(
                  page: first,
                  waiting: waiting,
                  weeks: reviewsPerWeek([for (final r in all) r.createdAt], DateTime.now(), morePages: _nextToken != null),
                ),
                const SizedBox(height: AppSpacing.md),
                FilterChips<_ReplyFilter>(
                  label: trWatch(ref, 'reviews.filter.label'),
                  value: _filter,
                  onChanged: (v) => setState(() => _filter = v),
                  options: [
                    KitOption(_ReplyFilter.all, trWatch(ref, 'reviews.filter.all', args: {'n': '${all.length}'})),
                    KitOption(_ReplyFilter.needs, trWatch(ref, 'reviews.filter.needs', args: {'n': '$waiting'})),
                    KitOption(_ReplyFilter.replied, trWatch(ref, 'reviews.filter.replied', args: {'n': '$replied'})),
                  ],
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  children: [
                    DateFilter<int?>(
                      title: trWatch(ref, 'common.rating'),
                      icon: Icons.star_rounded,
                      value: _stars,
                      onChanged: (v) => setState(() => _stars = v),
                      options: [
                        KitOption<int?>(null, trWatch(ref, 'reviews.star.all')),
                        for (final n in [5, 4, 3, 2, 1]) KitOption<int?>(n, trWatch(ref, n == 1 ? 'reviews.star.one' : 'reviews.star.other', args: {'n': '$n'})),
                      ],
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                      onPressed: () => ReplySettingsSheet.show(context, ref),
                      icon: const Icon(Icons.tune_rounded, size: 18),
                      label: Text(trWatch(ref, 'reviews.replySettings')),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              if (shown.isEmpty)
                EmptyState(
                  icon: caughtUp ? Icons.task_alt_rounded : Icons.reviews_outlined,
                  title: !filtered
                      ? trWatch(ref, 'reviews.empty.none.title')
                      : caughtUp
                      ? trWatch(ref, 'home.caughtUp.title')
                      : trWatch(ref, 'reviews.empty.nomatch.title'),
                  body: !filtered
                      ? trWatch(ref, 'reviews.empty.none.body')
                      : caughtUp
                      ? trWatch(ref, 'reviews.empty.caughtUp.body')
                      : trWatch(ref, 'reviews.empty.nomatch.body'),
                ),
              for (final r in shown) GoogleReviewCard(review: r, onTap: () => _open(r)),
              if (_nextToken != null) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(onPressed: _loadingMore ? null : _loadMore, child: Text(trWatch(ref, _loadingMore ? 'common.loading' : 'reviews.loadOlder'))),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Rating summary: the two-page carousel (reviews per week, Google rating).
class GoogleRatingSummary extends ReviewCarousel {
  const GoogleRatingSummary({super.key, required super.page, required super.waiting, super.weeks});
}

class GoogleReviewCard extends StatelessWidget {
  const GoogleReviewCard({super.key, required this.review, required this.onTap});

  final GoogleReview review;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TrBuilder(builder: _card);

  Widget _card(BuildContext context, Tr t) {
    final r = review;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.gutter),
      child: AppCard(
        padding: const EdgeInsets.all(18),
        borderColor: r.needsReply ? AppColors.violet200 : null,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InitialsAvatar(r.reviewer),
                const SizedBox(width: AppSpacing.gutter),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.reviewer ?? t('common.googleUser'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle),
                      ),
                      Text(timeAgo(r.createdAt), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                    ],
                  ),
                ),
                if (r.rating > 0) Stars(r.rating, size: 17),
              ],
            ),
            if (r.displayComment.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.gutter),
              Text(r.displayComment, maxLines: 5, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppFont.cardTitle, height: 1.5)),
            ],
            const SizedBox(height: AppSpacing.gutter),
            if (r.needsReply)
              Row(
                children: [
                  StatusPill(label: t('reviews.needsReply'), background: AppColors.violet50, foreground: AppColors.violet700, dot: true),
                  const Spacer(),
                  CardActionButton(label: t('common.reply'), icon: Icons.auto_awesome_rounded, small: true, onPressed: onTap),
                ],
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.violet50, borderRadius: BorderRadius.circular(14)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('reviews.yourReplyCaps'),
                      style: TextStyle(color: AppColors.violet700, fontSize: AppFont.caption, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      r.reply!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: AppFont.body, color: AppColors.ink),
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

class _Blocked extends ConsumerWidget {
  const _Blocked({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = error is GoogleReviewsException ? error as GoogleReviewsException : null;
    final (icon, title, body) = switch (e?.block) {
      ReviewsBlock.notLinked => (
        Icons.lock_outline_rounded,
        trWatch(ref, 'reviews.err.notLinked.title'),
        trWatch(ref, 'reviews.err.notLinked.body'),
      ),
      ReviewsBlock.reconnect => (Icons.link_off_rounded, trWatch(ref, 'reviews.err.reconnect.title'), trWatch(ref, 'reviews.err.reconnect.body')),
      ReviewsBlock.apiNotApproved => (Icons.hourglass_top_rounded, trWatch(ref, 'reviews.err.onTheWay.title'), trWatch(ref, 'reviews.err.onTheWay.body', args: {'message': e!.message})),
      null => (Icons.cloud_off_rounded, trWatch(ref, 'reviews.err.generic.title'), e?.message ?? 'Pull down to try again.'),
    };
    final connect = e?.block == ReviewsBlock.notLinked || e?.block == ReviewsBlock.reconnect;
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 120),
      children: [
        EmptyState(icon: icon, title: title, body: body),
        if (connect) ...[
          const SizedBox(height: AppSpacing.md),
          GradientButton(label: trWatch(ref, 'home.connect.button'), icon: Icons.link_rounded, onPressed: () => context.go(Routes.google)),
        ],
      ],
    );
  }
}
