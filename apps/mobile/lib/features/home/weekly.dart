/// "This week" checklist for Home. Pure Dart, ported from the web app's
/// `apps/web-preview/src/lib/weekly.ts` so both apps show the same tasks.
///
/// It is built only from data Home already loads (dashboard numbers, RevYne's
/// activity log, Google reviews), so it adds no Google API calls. Every task is
/// something the owner does and approves; nothing here posts anything. No
/// targets are invented: a task is done when its real number says so.
library;

/// Where a task's button takes the owner. The screen maps these to routes.
enum WeeklyAction { reviewsGoogle, newPost, google, reviewsPrivate, getReviews }

enum WeeklyKey { reviews, post, photo, messages, ask, connect }

class WeeklyActivity {
  const WeeklyActivity(this.kind, this.at);
  final String kind;
  final DateTime at;
}

class WeeklyInput {
  const WeeklyInput({
    required this.now,
    required this.verified,
    required this.reviewsWaiting,
    required this.unreadMessages,
    required this.visits7d,
    required this.activity,
  });

  final DateTime now;

  /// Google Business Profile linked.
  final bool verified;

  /// Google reviews without a reply; null = not loaded yet.
  final int? reviewsWaiting;

  /// Private messages from the review page that are unread.
  final int unreadMessages;

  /// Review-page visits in the last 7 days.
  final int visits7d;

  /// RevYne's activity log; null = not loaded yet.
  final List<WeeklyActivity>? activity;
}

class WeeklyTask {
  const WeeklyTask({
    required this.key,
    required this.title,
    required this.detail,
    required this.done,
    required this.actionLabel,
    required this.action,
  });

  final WeeklyKey key;
  final String title;
  final String detail;

  /// null = still loading.
  final bool? done;
  final String actionLabel;
  final WeeklyAction action;
}

const _week = Duration(days: 7);

bool? _didRecently(List<WeeklyActivity>? activity, List<String> kinds, DateTime now) {
  if (activity == null) return null;
  return activity.any((a) => kinds.contains(a.kind) && now.difference(a.at) <= _week);
}

List<WeeklyTask> weeklyTasks(WeeklyInput i) {
  final tasks = <WeeklyTask>[];
  if (i.verified) {
    final w = i.reviewsWaiting;
    tasks.add(WeeklyTask(
      key: WeeklyKey.reviews,
      title: 'Reply to Google reviews',
      detail: w == null ? 'Checking your reviews…' : (w == 0 ? 'Every loaded review has a reply' : '$w waiting for your reply'),
      done: w == null ? null : w == 0,
      actionLabel: 'Reply',
      action: WeeklyAction.reviewsGoogle,
    ));
    final posted = _didRecently(i.activity, const ['post_created', 'post_scheduled'], i.now);
    tasks.add(WeeklyTask(
      key: WeeklyKey.post,
      title: 'Post on Google',
      // The web file says "No post…" while loading; here a loading state is
      // shown as "Checking…" so an unloaded log is never reported as "nothing done".
      detail: posted == null ? 'Checking your activity…' : (posted ? 'Posted or scheduled in the last 7 days' : 'No post in the last 7 days'),
      done: posted,
      actionLabel: 'Create',
      action: WeeklyAction.newPost,
    ));
    final photo = _didRecently(i.activity, const ['photo_added'], i.now);
    tasks.add(WeeklyTask(
      key: WeeklyKey.photo,
      title: 'Add a photo',
      detail: photo == null ? 'Checking your activity…' : (photo ? 'Added in the last 7 days' : 'No new photo in the last 7 days'),
      done: photo,
      actionLabel: 'Add',
      action: WeeklyAction.google,
    ));
  } else {
    tasks.add(const WeeklyTask(
      key: WeeklyKey.connect,
      title: 'Connect your Google profile',
      detail: 'Needed to read reviews, post and add photos',
      done: false,
      actionLabel: 'Connect',
      action: WeeklyAction.google,
    ));
  }
  tasks.add(WeeklyTask(
    key: WeeklyKey.messages,
    title: 'Answer private messages',
    detail: i.unreadMessages == 0 ? 'No unread messages' : '${i.unreadMessages} unread',
    done: i.unreadMessages == 0,
    actionLabel: 'Open',
    action: WeeklyAction.reviewsPrivate,
  ));
  tasks.add(WeeklyTask(
    key: WeeklyKey.ask,
    title: 'Ask customers for reviews',
    detail: i.visits7d > 0
        ? '${i.visits7d} review-page visit${i.visits7d == 1 ? '' : 's'} in the last 7 days'
        : 'No review-page visits in the last 7 days',
    done: i.visits7d > 0,
    actionLabel: 'Share',
    action: WeeklyAction.getReviews,
  ));
  return tasks;
}

class WeeklyProgress {
  const WeeklyProgress(this.done, this.total, this.loading);
  final int done;
  final int total;
  final bool loading;
}

/// Done count over tasks whose state is known.
WeeklyProgress weeklyProgress(List<WeeklyTask> tasks) {
  final known = tasks.where((t) => t.done != null).toList();
  return WeeklyProgress(known.where((t) => t.done == true).length, tasks.length, known.length < tasks.length);
}
