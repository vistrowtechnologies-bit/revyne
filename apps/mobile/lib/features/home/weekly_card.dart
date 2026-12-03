import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/card_action_button.dart';
import '../../core/widgets/ui.dart';
import '../activity/activity_screen.dart';
import '../get_reviews/review_requests_repository.dart';
import '../google_reviews/google_reviews_repository.dart';
import 'home_i18n.dart';
import 'home_sections.dart';
import 'weekly.dart';
import 'weekly_sheet.dart';
import 'weekly_targets.dart';

/// The weekly tasks as the to-do card, the to-do sheet and Home's progress strip
/// show them, so all three agree. It only watches providers Home already loads
/// (Google reviews, RevYne's activity log and review request log), so no extra
/// Google calls are made.
List<WeeklyTask> weeklyTasksFor(WidgetRef ref, {required bool verified}) {
  final reviews = verified ? ref.watch(googleReviewsProvider) : null;
  final log = ref.watch(activityProvider);
  final requests = ref.watch(reviewRequestsProvider);
  final targets = ref.watch(weeklyTargetsProvider);
  final input = WeeklyInput(
    now: DateTime.now(),
    verified: verified,
    reviewsWaiting: reviews?.value?.reviews.where((r) => r.needsReply).length,
    requests: requests.value == null ? null : [for (final r in requests.value!) r.createdAt],
    activity: log.value == null ? null : [for (final a in log.value!) WeeklyActivity(a.kind, a.at, a.detail)],
    targets: targets,
  );
  final reviewsFailed = reviews != null && reviews.hasError && reviews.value == null;
  final logFailed = log.hasError && log.value == null;
  final requestsFailed = requests.hasError && requests.value == null;
  // A failed load must not read as "Checking…" forever.
  return [
    for (final t in weeklyTasks(input).map((t) => translateTaskWatch(ref, t)))
      if (t.key == WeeklyKey.reply && reviewsFailed)
        t.failed("Couldn't load your reviews")
      else if ((t.key == WeeklyKey.reply || t.key == WeeklyKey.photo || t.key == WeeklyKey.post) && logFailed)
        t.failed("Couldn't load your activity")
      else if (t.key == WeeklyKey.ask && requestsFailed)
        t.failed("Couldn't load your requests")
      else
        t,
  ];
}

/// Weekly to-do on Home: four rows (Connect replaces reply, photo and post while
/// the profile is not linked), each with a progress bar. Nothing is posted from
/// here, and the owner can change the targets.
class WeeklyTodoCard extends ConsumerWidget {
  const WeeklyTodoCard({super.key, required this.unread, required this.verified});

  /// Unread private messages (a plain line under the list, not a row).
  final int unread;
  final bool verified;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HomeSection(
      title: trWatch(ref, 'home.range.thisWeek'),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
        child: WeeklyTodoBody(unread: unread, verified: verified),
      ),
    );
  }
}

/// The card's contents (header, rows, unread line). The to-do sheet reuses it.
class WeeklyTodoBody extends ConsumerWidget {
  const WeeklyTodoBody({super.key, required this.unread, required this.verified, this.onNavigate});

  final int unread;
  final bool verified;

  /// Called just before a button navigates (the sheet closes itself with it).
  final VoidCallback? onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = weeklyTasksFor(ref, verified: verified);
    final progress = weeklyProgress(tasks);
    final firstOpen = tasks.indexWhere((t) => t.done == false);
    final unreadLine = unreadMessagesLine(unread);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                progress.loading ? '${progress.done} of ${progress.total} done so far' : trWatch(ref, 'home.week.doneOf', args: {'done': '${progress.done}', 'total': '${progress.total}'}),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle),
              ),
            ),
            const SizedBox(width: 8),
            Text(trWatch(ref, 'home.week.range'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
            const SizedBox(width: 4),
            TextButton(
              onPressed: () => showWeeklyTargetsSheet(context),
              style: TextButton.styleFrom(foregroundColor: AppColors.violet, minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 8)),
              child: Text(trWatch(ref, 'home.week.targets'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.chip)),
            ),
          ],
        ),
        for (final (i, t) in tasks.indexed)
          WeeklyTaskRow(
            task: t,
            primary: i == firstOpen,
            onTap: () {
              final go = GoRouter.of(context);
              onNavigate?.call();
              _go(go, t.action);
            },
          ),
        if (unreadLine != null)
          InkWell(
            onTap: () {
              final go = GoRouter.of(context);
              onNavigate?.call();
              go.go('${Routes.reviews}?tab=private');
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(unreadLine, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
              ),
            ),
          ),
      ],
    );
  }
}

/// Where each button goes: the same tabs the rest of Home uses.
void _go(GoRouter router, WeeklyAction action) {
  switch (action) {
    case WeeklyAction.reviewsGoogle:
      router.go('${Routes.reviews}?tab=google');
    case WeeklyAction.getReviews:
      router.go(Routes.getReviews);
    case WeeklyAction.photos:
      router.go(Routes.photos);
    case WeeklyAction.posts:
      router.go(Routes.posts);
    case WeeklyAction.google:
      router.go(Routes.google);
  }
}

IconData _icon(WeeklyKey k) => switch (k) {
      WeeklyKey.reply => Icons.rate_review_outlined,
      WeeklyKey.ask => Icons.qr_code_2_rounded,
      WeeklyKey.photo => Icons.add_a_photo_outlined,
      WeeklyKey.post => Icons.campaign_outlined,
      WeeklyKey.connect => Icons.link_rounded,
    };

class WeeklyTaskRow extends StatelessWidget {
  const WeeklyTaskRow({super.key, required this.task, required this.primary, required this.onTap});

  final WeeklyTask task;

  /// The first open task keeps the one strong button; the rest are text buttons.
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = task.done == true;
    final count = task.count;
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
                Text(task.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle)),
                const SizedBox(height: 2),
                Text(task.detail, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                if (count != null && task.key != WeeklyKey.connect) ...[
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        key: ValueKey('weekly-bar-${task.key.name}'),
                        minHeight: 6,
                        value: (count / task.target).clamp(0.0, 1.0),
                        color: AppColors.violet,
                        backgroundColor: AppColors.violet50,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (task.done == false)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: primary
                  ? CardActionButton(label: task.actionLabel, onPressed: onTap)
                  : TextButton(
                      onPressed: onTap,
                      style: TextButton.styleFrom(foregroundColor: AppColors.violet, minimumSize: const Size(48, 48)),
                      child: Text(task.actionLabel, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.chip)),
                    ),
            ),
        ],
      ),
    );
  }
}
