import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../activity/activity_screen.dart';
import '../google_content/content_sections.dart';
import '../google_reviews/google_reviews_repository.dart';
import 'dashboard.dart';
import 'home_sections.dart';
import 'weekly.dart';

/// "This week" checklist on Home. Same tasks as the web app (see `weekly.dart`):
/// each is done when a real number says so, nothing is posted from here, and no
/// extra Google calls are made (it reads what Home already loads).
class WeeklyTodoCard extends ConsumerWidget {
  const WeeklyTodoCard({super.key, required this.stats, required this.verified});

  final DashboardStats stats;
  final bool verified;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = verified ? ref.watch(googleReviewsProvider) : null;
    final log = ref.watch(activityProvider);
    final input = WeeklyInput(
      now: DateTime.now(),
      verified: verified,
      reviewsWaiting: reviews?.value?.reviews.where((r) => r.needsReply).length,
      unreadMessages: stats.unreadFeedback,
      visits7d: stats.visits7d,
      activity: log.value == null ? null : [for (final a in log.value!) WeeklyActivity(a.kind, a.at)],
    );
    var tasks = weeklyTasks(input);
    // A failed load must not read as "Checking…" forever.
    tasks = [
      for (final t in tasks)
        if (t.key == WeeklyKey.reviews && (reviews?.hasError ?? false))
          WeeklyTask(key: t.key, title: t.title, detail: "Couldn't load your reviews", done: null, actionLabel: t.actionLabel, action: t.action)
        else if ((t.key == WeeklyKey.post || t.key == WeeklyKey.photo) && log.hasError)
          WeeklyTask(key: t.key, title: t.title, detail: "Couldn't load your activity", done: null, actionLabel: t.actionLabel, action: t.action)
        else
          t,
    ];
    final progress = weeklyProgress(tasks);

    return HomeSection(
      title: 'This week',
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  progress.loading ? '${progress.done} of ${progress.total} done so far' : '${progress.done} of ${progress.total} done',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const Spacer(),
                const Text('Last 7 days', style: TextStyle(color: AppColors.muted, fontSize: 13)),
              ],
            ),
            const SizedBox(height: 10),
            Semantics(
              label: '${progress.done} of ${progress.total} tasks done this week',
              excludeSemantics: true,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  minHeight: 6,
                  value: progress.total == 0 ? 0 : progress.done / progress.total,
                  backgroundColor: AppColors.violet50,
                ),
              ),
            ),
            const SizedBox(height: 6),
            for (final t in tasks) _TaskRow(task: t, onTap: () => _open(context, ref, t.action)),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, WeeklyAction action) {
    switch (action) {
      case WeeklyAction.reviewsGoogle:
        context.go('${Routes.reviews}?tab=google');
      case WeeklyAction.reviewsPrivate:
        context.go('${Routes.reviews}?tab=private');
      case WeeklyAction.getReviews:
        context.go(Routes.getReviews);
      case WeeklyAction.google:
        context.go(Routes.google);
      case WeeklyAction.newPost:
        // Same create-post flow as everywhere else, including its confirm step.
        // Refresh the activity log afterwards so the tick appears.
        unawaited(startNewPost(context, ref).whenComplete(() => ref.invalidate(activityProvider)));
    }
  }
}

IconData _icon(WeeklyKey k) => switch (k) {
      WeeklyKey.reviews => Icons.rate_review_outlined,
      WeeklyKey.post => Icons.campaign_outlined,
      WeeklyKey.photo => Icons.add_a_photo_outlined,
      WeeklyKey.messages => Icons.forum_outlined,
      WeeklyKey.ask => Icons.qr_code_2_rounded,
      WeeklyKey.connect => Icons.link_rounded,
    };

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, required this.onTap});

  final WeeklyTask task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = task.done == true;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          done
              ? const IconTile(Icons.check_rounded, size: 40, background: AppColors.successSoft, foreground: AppColors.success)
              : IconTile(_icon(task.key), size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text(task.detail, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              ],
            ),
          ),
          if (task.done == false)
            TextButton(
              onPressed: onTap,
              child: Text(task.actionLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
        ],
      ),
    );
  }
}
