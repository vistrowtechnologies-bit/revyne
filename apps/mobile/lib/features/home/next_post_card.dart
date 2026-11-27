// Home "Next post" card (linked profiles only). No Google call: it reads the
// scheduled posts RevYne already holds. Approve-first: a post is only scheduled
// after the owner confirmed it, so this shows when it goes out, never an
// auto-post countdown.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/ui.dart';
import '../google_content/content_repository.dart';
import '../google_content/content_sections.dart';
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
  const NextPostCard({super.key, this.now});

  /// For tests; defaults to the current time.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(scheduledPostsProvider);
    final posts = async.value;
    return HomeSection(
      title: 'Next post',
      action: 'All posts',
      onAction: () => context.go(Routes.google),
      child: posts == null
          ? (async.hasError
              ? const AppCard(padding: EdgeInsets.all(18), child: Text("Couldn't load your scheduled posts.", style: TextStyle(color: AppColors.muted, fontSize: 14)))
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
          if (next != null) _scheduled(next) else _empty(context, ref),
          if (failed > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              button: true,
              label: failedPostsLine(failed),
              excludeSemantics: true,
              child: InkWell(
                onTap: () => context.go(Routes.google),
                borderRadius: BorderRadius.circular(AppRadius.chip),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(children: [
                    const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.danger),
                    const SizedBox(width: 8),
                    Expanded(child: Text(failedPostsLine(failed), style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700, fontSize: 14))),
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

  Widget _scheduled(ScheduledPost p) {
    final publishing = p.status == 'publishing';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const IconTile(Icons.event_available_outlined),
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
                  StatusPill(label: publishing ? 'Posting now' : 'Scheduled', background: AppColors.violet50, foreground: AppColors.violet700, dot: true),
                  Text('${p.type.label} · Scheduled for ${_when(p.publishAt)}', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                ],
              ),
              if (p.title != null) ...[
                const SizedBox(height: 6),
                Text(p.title!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
              ],
              const SizedBox(height: 4),
              Text(p.summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5)),
              const SizedBox(height: 6),
              const Text(nextPostApprovalNote, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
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
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nothing scheduled', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                Text('A weekly post keeps your profile fresh on Google.', style: TextStyle(color: AppColors.muted, fontSize: 14)),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: TextButton(onPressed: () => startNewPost(context, ref), child: const Text('Create')),
          ),
        ],
      );
}
