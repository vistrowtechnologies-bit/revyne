// Home "Next post" card (linked profiles only). No Google call: it reads the
// scheduled posts RevYne already holds. Approve-first: a post is only scheduled
// after the owner confirmed it, so this shows when it goes out, never an
// auto-post countdown.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/ui.dart';
import '../google_content/content_repository.dart';
import '../../core/widgets/kit/card_action_button.dart';
import '../google_content/content_sections.dart';
import '../posts/post_detail_screen.dart';
import '../posts/post_filters.dart';
import 'home_i18n.dart';
import 'home_sections.dart';

/// The soonest post still waiting to go out (pending or publishing), or null.
ScheduledPost? nextScheduledPost(List<ScheduledPost> posts) {
  ScheduledPost? best;
  for (final p in posts) {
    if (p.status != 'pending' && p.status != 'publishing') continue;
    if (best == null || p.publishAt.isBefore(best.publishAt)) best = p;
  }
  return best;
}

/// Posts that failed to publish in the 7 days before [now].
int failedInLastWeek(List<ScheduledPost> posts, DateTime now) {
  final since = now.subtract(const Duration(days: 7));
  return posts.where((p) => p.status == 'failed' && !p.publishAt.isBefore(since)).length;
}

String failedPostsLine(int n) => "$n post${n == 1 ? '' : 's'} couldn't be published in the last 7 days";

const nextPostApprovalNote = 'You approved this post when you scheduled it. Cancel it any time before it goes out.';

String _when(DateTime d) {
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${days[d.weekday - 1]} ${d.day} ${months[d.month - 1]}, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
}

class NextPostCard extends ConsumerWidget {
  const NextPostCard({super.key, this.now, this.imageUrlFor});

  /// Overrides where a post's poster image comes from (a test hook); by default the card signs the
  /// post's own gbp-media path (the owner may read their own files).
  final String? Function(ScheduledPost)? imageUrlFor;

  /// For tests; defaults to the current time.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(scheduledPostsProvider);
    final posts = async.value;
    return HomeSection(
      title: trWatch(ref, 'home.nextPost.title'),
      action: trWatch(ref, 'home.nextPost.allPosts'),
      onAction: () => context.go(Routes.posts),
      child: posts == null
          ? (async.hasError
              ? const AppCard(padding: EdgeInsets.all(18), child: Text("Couldn't load your scheduled posts.", style: TextStyle(color: AppColors.muted, fontSize: AppFont.body)))
              : const SkeletonPulse(label: 'Checking scheduled posts…', child: CardSkeleton(lines: 2)))
          : _body(context, ref, posts),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, List<ScheduledPost> posts) {
    final next = nextScheduledPost(posts);
    final failed = failedInLastWeek(posts, now ?? DateTime.now());
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (next != null) _scheduled(context, ref, next) else _empty(context, ref),
          if (failed > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              button: true,
              label: trPluralWatch(ref, 'home.nextPost.failed', failed),
              excludeSemantics: true,
              child: InkWell(
                onTap: () => context.go(Routes.posts),
                borderRadius: BorderRadius.circular(AppRadius.chip),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(children: [
                    const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.danger),
                    const SizedBox(width: 8),
                    Expanded(child: Text(trPluralWatch(ref, 'home.nextPost.failed', failed), style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700, fontSize: AppFont.body))),
                    const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.muted),
                  ]),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref, ScheduledPost p) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(tr(ref, 'home.nextPost.confirmTitle')),
            content: Text(tr(ref, 'home.nextPost.confirmBody')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it')),
              TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(ref, 'home.nextPost.confirmAction'))),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    try {
      await ref.read(contentRepositoryProvider).cancelScheduled(p.id);
      ref.invalidate(scheduledPostsProvider);
    } catch (e) {
      final m = e is ContentException ? e.message : e.toString().replaceFirst('Exception: ', '');
      messenger.showSnackBar(SnackBar(content: Text(m)));
    }
  }

  Widget _scheduled(BuildContext context, WidgetRef ref, ScheduledPost p) {
    final publishing = p.status == 'publishing';
    final url = imageUrlFor != null ? imageUrlFor!(p) : ref.watch(scheduledMediaUrlProvider(p.mediaPath)).value;
    final thumb = _thumb(url);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _scheduledInfo(ref, p, publishing, thumb),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: TextButton(onPressed: () => _cancel(context, ref, p), child: Text(trWatch(ref, 'common.cancel'))),
            ),
            const SizedBox(width: 8),
            CardActionButton(label: trWatch(ref, 'common.edit'), onPressed: () => PostDetailScreen.open(context, PostItem.fromScheduled(p))),
          ],
        ),
      ],
    );
  }

  Widget _thumb(String? url) {
    const size = 72.0;
    const fallback = IconTile(Icons.event_available_outlined, size: size);
    if (url == null || url.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
    );
  }

  Widget _scheduledInfo(WidgetRef ref, ScheduledPost p, bool publishing, Widget thumb) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        thumb,
        const SizedBox(width: AppSpacing.gutter),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusPill(label: trWatch(ref, publishing ? 'common.postingNow' : 'common.scheduled'), background: AppColors.violet50, foreground: AppColors.violet700, dot: true),
                  Text('${trWatch(ref, p.type.key)} · ${trWatch(ref, 'home.nextPost.scheduledFor', args: {'when': _when(p.publishAt)})}', style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                ],
              ),
              if (p.title != null) ...[
                const SizedBox(height: 6),
                Text(p.title!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
              ],
              const SizedBox(height: 4),
              Text(p.summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppFont.body)),
              const SizedBox(height: 6),
              Text(trWatch(ref, 'home.nextPost.approved'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _empty(BuildContext context, WidgetRef ref) => Row(
        children: [
          const IconTile(Icons.edit_note_rounded),
          const SizedBox(width: AppSpacing.gutter),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trWatch(ref, 'home.nextPost.nothing'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
                Text(trWatch(ref, 'home.nextPost.nothingBody'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: TextButton(onPressed: () => startNewPost(context, ref), child: Text(trWatch(ref, 'common.create'))),
          ),
        ],
      );
}
