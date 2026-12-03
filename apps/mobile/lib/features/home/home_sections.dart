// Home dashboard sections, matching the web app: key numbers, reviews waiting
// for a reply, Google Score, recent private messages and recent activity.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/format.dart';
import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/card_action_button.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/ui.dart';
import '../activity/activity_screen.dart';
import '../google_profile/profile_repository.dart';
import '../google_reviews/google_reviews_repository.dart';
import '../insights/insights_repository.dart';
import '../insights/insights_screen.dart';
import '../reviews/reviews_repository.dart';
import 'dashboard.dart';
import 'home_i18n.dart';

void pushScreen(BuildContext context, Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

/// A number that counts up from 0 when it first appears.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, this.style});
  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) return Text(_n(value), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text(_n(v.round()), style: style),
    );
  }

  static String _n(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }
}

// ── Key numbers ─────────────────────────────────────────────────────────────

class _Kpi extends StatelessWidget {
  const _Kpi({required this.icon, required this.label, required this.value, this.sub, this.badge, this.onTap});
  final IconData icon;
  final String label;
  final Widget value;
  final String? sub;
  final Widget? badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(16),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile(icon, size: 36),
            const SizedBox(height: 12),
            // The number is the loudest thing; its change badge sits right beside it.
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                DefaultTextStyle.merge(style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.1, color: AppColors.ink), child: value),
                ?badge,
              ],
            ),
            const SizedBox(height: 4),
            Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip, fontWeight: FontWeight.w600)),
            Text(sub ?? ' ', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
          ],
        ),
      );
}

/// One row of equal-height cards that scrolls sideways. It runs 16 dp past the
/// page padding on both sides so the next card peeks in at the edge.
class _KpiGrid extends StatelessWidget {
  const _KpiGrid(this.tiles);
  final List<Widget> tiles;

  static const double cardWidth = 150;

  // A plain horizontal scroller inside the page's own padding. (An OverflowBox here
  // gets unbounded height inside Home's list and breaks everything below it.)
  // clipBehavior none lets the next card paint into the page margin while scrolling.
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        key: const ValueKey('kpi-row'),
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                SizedBox(width: cardWidth, child: tiles[i]),
              ],
            ],
          ),
        ),
      );
}

const _dash = Text('–', style: TextStyle(color: AppColors.muted));

/// Once Google is linked: rating, replies waiting, views, calls & directions.
class GoogleKpis extends ConsumerWidget {
  const GoogleKpis({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gr = ref.watch(googleReviewsProvider);
    final ins = ref.watch(insightsProvider(last28Days)).value;
    final fb = ref.watch(privateFeedbackProvider).value;
    final page = gr.value;
    final waiting = page?.reviews.where((r) => r.needsReply).length;
    final unread = fb?.where((f) => f.isUnread).length ?? 0;
    final t = ins?.totals;
    final p = ins?.previous;
    void stats() => pushScreen(context, const InsightsScreen());
    return _KpiGrid([
      _Kpi(
        icon: Icons.star_rounded,
        label: trWatch(ref, 'home.kpi.googleRating'),
        value: page?.averageRating == null
            ? _dash
            : Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text(page!.averageRating!.toStringAsFixed(1)),
                const SizedBox(width: 4),
                const Text('★', style: TextStyle(fontSize: AppFont.section, color: AppColors.star)),
              ]),
        sub: page != null ? trPluralWatch(ref, 'common.review', page.totalCount) : (gr.hasError ? trWatch(ref, 'common.notAvailable') : null),
        onTap: () => context.go('${Routes.reviews}?tab=google'),
      ),
      _Kpi(
        icon: Icons.rate_review_outlined,
        label: trWatch(ref, 'home.kpi.waiting'),
        value: waiting == null ? _dash : Text('$waiting'),
        sub: unread > 0 ? trPluralWatch(ref, 'home.kpi.privateMsgs', unread) : trWatch(ref, 'home.kpi.googleReviews'),
        onTap: () => context.go('${Routes.reviews}?tab=google'),
      ),
      _Kpi(
        icon: Icons.visibility_outlined,
        label: trWatch(ref, 'home.kpi.profileViews'),
        value: t == null ? _dash : CountUp(t.views),
        sub: trWatch(ref, 'home.kpi.last28Google'),
        badge: t != null && p != null ? ChangeBadge(now: t.views, before: p.views) : null,
        onTap: stats,
      ),
      _Kpi(
        icon: Icons.call_outlined,
        label: trWatch(ref, 'home.kpi.callsDirections'),
        value: t == null ? _dash : CountUp(t.calls + t.directions),
        sub: t == null
            ? trWatch(ref, 'home.range.28')
            : trWatch(ref, 'home.kpi.callsDirectionsSub', args: {'calls': trPluralWatch(ref, 'home.kpi.call', t.calls), 'directions': trPluralWatch(ref, 'home.kpi.direction', t.directions)}),
        badge: t != null && p != null ? ChangeBadge(now: t.calls + t.directions, before: p.calls + p.directions) : null,
        onTap: stats,
      ),
    ]);
  }
}

/// Before Google is linked: numbers from the RevYne review page.
class PageKpis extends ConsumerWidget {
  const PageKpis({super.key, required this.stats});
  final DashboardStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = stats;
    return _KpiGrid([
      _Kpi(icon: Icons.visibility_outlined, label: trWatch(ref, 'home.kpi.pageVisits'), value: CountUp(d.visits7d), sub: trWatch(ref, 'home.range.thisWeek'), onTap: () => context.go('${Routes.reviews}?tab=visits')),
      _Kpi(icon: Icons.open_in_new_rounded, label: trWatch(ref, 'home.kpi.wentToGoogle'), value: CountUp(d.google7d), sub: weekDeltaWatch(ref, d.google7d, d.googlePrev7d), onTap: () => context.go('${Routes.reviews}?tab=visits')),
      _Kpi(icon: Icons.star_rounded, label: trWatch(ref, 'home.kpi.avgRating'), value: d.avgRating30d == null ? _dash : Text(d.avgRating30d!.toStringAsFixed(1)), sub: trWatch(ref, 'home.range.30')),
      _Kpi(icon: Icons.forum_outlined, label: trWatch(ref, 'home.kpi.unreadMessages'), value: Text('${d.unreadFeedback}'), sub: trWatch(ref, 'home.kpi.privateOnly'), onTap: () => context.go('${Routes.reviews}?tab=private')),
    ]);
  }
}

// ── Sections ────────────────────────────────────────────────────────────────

class HomeSection extends StatelessWidget {
  const HomeSection({super.key, required this.title, required this.child, this.action, this.onAction});
  final String title;
  final Widget child;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 36, child: SectionHeader(title: title, action: action, onAction: onAction)),
            const SizedBox(height: 4),
            child,
          ],
        ),
      );
}

class NeedsReply extends ConsumerWidget {
  const NeedsReply({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gr = ref.watch(googleReviewsProvider);
    final waiting = gr.value?.reviews.where((r) => r.needsReply).toList() ?? const <GoogleReview>[];
    void open() => context.go('${Routes.reviews}?tab=google');
    return HomeSection(
      title: trWatch(ref, 'home.needsReply.title'),
      action: waiting.isNotEmpty ? trWatch(ref, 'common.seeAll') : trWatch(ref, 'nav.reviews'),
      onAction: open,
      child: gr.when(
        loading: () => const ListSkeleton(rows: 2, label: 'Loading reviews'),
        error: (e, _) => EmptyState(icon: Icons.reviews_outlined, title: trWatch(ref, 'home.needsReply.unavailable'), body: e.toString()),
        data: (_) => waiting.isEmpty
            ? AppCard(
                padding: const EdgeInsets.all(18),
                child: Row(children: [
                  const IconTile(Icons.task_alt_rounded, background: AppColors.successSoft, foreground: AppColors.success),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(trWatch(ref, 'home.caughtUp.title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
                      Text(trWatch(ref, 'home.caughtUp.body'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
                    ]),
                  ),
                ]),
              )
            : AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final (i, r) in waiting.take(3).indexed) ...[
                    if (i > 0) const Divider(height: 1, indent: 68),
                    InkWell(
                      onTap: open,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          InitialsAvatar(r.reviewer, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(child: Text(r.reviewer ?? trWatch(ref, 'common.googleUser'), overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle))),
                                const SizedBox(width: 8),
                                Text(timeAgo(r.createdAt), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                              ]),
                              if (r.rating > 0) ...[const SizedBox(height: 3), Stars(r.rating, size: 14)],
                              const SizedBox(height: 4),
                              Text(r.displayComment.isEmpty ? trWatch(ref, 'common.ratingOnly') : r.displayComment,
                                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: CardActionButton(label: 'Reply with AI', icon: Icons.auto_awesome_rounded, small: true, onPressed: open),
                              ),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ),
      ),
    );
  }
}

class ScorePeek extends ConsumerWidget {
  const ScorePeek({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(gbpProfileProvider);
    if (p.hasError) return const SizedBox.shrink();
    final v = p.value;
    return HomeSection(
      title: trWatch(ref, 'home.score.title'),
      action: trWatch(ref, 'home.score.improve'),
      onAction: () => context.go(Routes.google),
      child: AppCard(
        padding: const EdgeInsets.all(18),
        onTap: () => context.go(Routes.google),
        child: v == null
            ? const SkeletonPulse(
                label: 'Loading your Google Score',
                child: Row(children: [
                  Sk(width: 64, height: 64, radius: 32),
                  SizedBox(width: 16),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SkLine(0.7, height: 15), SizedBox(height: 8), SkLine(0.4, height: 12)])),
                ]),
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  ScoreRing(score: v.score, size: 64),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(trWatch(ref, v.score >= 80 ? 'home.score.strong' : v.score >= 55 ? 'home.score.good' : 'home.score.room'),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
                      Text(v.tasks.isEmpty ? trWatch(ref, 'home.score.nothingLeft') : trPluralWatch(ref, 'home.score.ways', v.tasks.length),
                          style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                    ]),
                  ),
                ]),
                for (final t in v.tasks.take(2)) ...[
                  const SizedBox(height: 12),
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.successSoft, borderRadius: BorderRadius.circular(AppRadius.chip)),
                      child: Text('+${t.max - t.earned}', style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.w800, fontSize: AppFont.chip)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(t.label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.body))),
                  ]),
                ],
              ]),
      ),
    );
  }
}

class PrivateMessagesPeek extends ConsumerWidget {
  const PrivateMessagesPeek({super.key, required this.unread});
  final int unread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = (ref.watch(privateFeedbackProvider).value ?? const <PrivateFeedback>[]).take(2).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    void open() => context.go('${Routes.reviews}?tab=private');
    return HomeSection(
      title: unread > 0 ? trWatch(ref, 'home.private.titleNew', args: {'n': '$unread'}) : trWatch(ref, 'home.private.title'),
      action: trWatch(ref, 'common.all'),
      onAction: open,
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (final (i, f) in items.indexed) ...[
            if (i > 0) const Divider(height: 1, indent: 68),
            InkWell(
              onTap: open,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  InitialsAvatar(f.contactName, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: Text(f.contactName ?? trWatch(ref, 'common.customer'),
                              overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: f.isUnread ? FontWeight.w800 : FontWeight.w700, fontSize: AppFont.cardTitle)),
                        ),
                        Text(timeAgo(f.createdAt), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                        if (f.isUnread) ...[
                          const SizedBox(width: 6),
                          Container(width: 8, height: 8, decoration: BoxDecoration(color: AppColors.magenta, shape: BoxShape.circle)),
                        ],
                      ]),
                      const SizedBox(height: 2),
                      Text('"${f.message}"', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
                    ]),
                  ),
                ]),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

class RecentActivity extends ConsumerWidget {
  const RecentActivity({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(activityProvider).value;
    if (all == null) return const SizedBox.shrink();
    final items = all.take(4).toList();
    return HomeSection(
      title: trWatch(ref, 'home.recent.title'),
      action: items.isEmpty ? null : trWatch(ref, 'nav.activityLog'),
      onAction: () => pushScreen(context, const ActivityScreen()),
      child: items.isEmpty
          ? AppCard(
              padding: const EdgeInsets.all(18),
              child: Text(trWatch(ref, 'home.recent.empty'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
            )
          : AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                for (final e in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(children: [
                      IconTile(e.display.$1, size: 34),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(e.display.$2, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.body)),
                          const SizedBox(height: 2),
                          Text(timeAgo(e.at), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                        ]),
                      ),
                    ]),
                  ),
              ]),
            ),
    );
  }
}
