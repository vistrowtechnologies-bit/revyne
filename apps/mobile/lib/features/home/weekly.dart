/// Weekly to-do for Home (SCREEN_BRIEF Home item 3). Pure Dart, ported from the
/// web app's `apps/web-preview/src/lib/weekly.ts` so both apps show the same
/// four rows: reply to reviews, ask for reviews, add a photo, approve this
/// week's post, each with a count, a target the owner can change and a bar.
///
/// Built only from data Home already loads (RevYne's activity log, its review
/// request log, Google reviews), so it adds no Google calls. Every task is
/// something the owner does and approves; nothing here posts anything.
library;

import '../../core/format.dart';

/// Where a task's button takes the owner. The widget maps these to routes.
enum WeeklyAction { reviewsGoogle, getReviews, photos, posts, google }

enum WeeklyKey { reply, ask, photo, post, connect }

/// Smallest and largest target the owner can pick.
const weeklyTargetMin = 1;
const weeklyTargetMax = 50;

/// The owner's weekly numbers. Immutable; use [copyWith] to change one.
class WeeklyTargets {
  const WeeklyTargets({this.reply = 3, this.ask = 5, this.photo = 1, this.post = 1});

  /// Starting targets (a small, calm number each).
  static const defaults = WeeklyTargets();

  final int reply;
  final int ask;
  final int photo;
  final int post;

  WeeklyTargets copyWith({int? reply, int? ask, int? photo, int? post}) =>
      WeeklyTargets(reply: reply ?? this.reply, ask: ask ?? this.ask, photo: photo ?? this.photo, post: post ?? this.post);

  /// Reads stored values safely: anything missing or odd falls back to the
  /// default, numbers are rounded and clamped to 1..50.
  factory WeeklyTargets.fromJson(Object? raw) {
    final m = raw is Map ? raw : const <Object?, Object?>{};
    int one(String k, int fallback) {
      final v = m[k];
      final n = v is num ? v : (v is String ? num.tryParse(v) : null);
      if (n == null || n.isNaN || n.isInfinite) return fallback;
      return n.round().clamp(weeklyTargetMin, weeklyTargetMax);
    }

    return WeeklyTargets(
      reply: one('reply', defaults.reply),
      ask: one('ask', defaults.ask),
      photo: one('photo', defaults.photo),
      post: one('post', defaults.post),
    );
  }

  /// Same clamping, for numbers set in code.
  WeeklyTargets normalized() => WeeklyTargets.fromJson(toJson());

  Map<String, int> toJson() => {'reply': reply, 'ask': ask, 'photo': photo, 'post': post};

  @override
  bool operator ==(Object other) => other is WeeklyTargets && other.reply == reply && other.ask == ask && other.photo == photo && other.post == post;

  @override
  int get hashCode => Object.hash(reply, ask, photo, post);
}

class WeeklyActivity {
  const WeeklyActivity(this.kind, this.at, [this.detail]);
  final String kind;
  final DateTime at;

  /// The log line's detail text, when known (the scheduler writes "scheduled" plus the type).
  final String? detail;
}

class WeeklyInput {
  const WeeklyInput({
    required this.now,
    required this.verified,
    required this.reviewsWaiting,
    required this.requests,
    required this.activity,
    this.targets = WeeklyTargets.defaults,
  });

  final DateTime now;

  /// Google Business Profile linked.
  final bool verified;

  /// Google reviews without a reply; null = not loaded yet.
  final int? reviewsWaiting;

  /// When review requests were sent (RevYne's log); null = not loaded yet.
  final List<DateTime>? requests;

  /// RevYne's activity log; null = not loaded yet.
  final List<WeeklyActivity>? activity;

  final WeeklyTargets targets;
}

class WeeklyTask {
  const WeeklyTask({
    required this.key,
    required this.title,
    required this.detail,
    required this.count,
    required this.target,
    required this.done,
    required this.actionLabel,
    required this.action,
  });

  final WeeklyKey key;
  final String title;
  final String detail;

  /// Done this week; null = still loading.
  final int? count;
  final int target;

  /// null = still loading.
  final bool? done;
  final String actionLabel;
  final WeeklyAction action;

  /// The same task with another detail line and an unknown state (used when a load failed).
  WeeklyTask failed(String detail) => WeeklyTask(
        key: key,
        title: title,
        detail: detail,
        count: null,
        target: target,
        done: null,
        actionLabel: actionLabel,
        action: action,
      );
}

/// Midnight at the start of [now]'s Monday, local time. Calendar arithmetic, not a
/// 7 x 24 h subtraction, so a daylight-saving change cannot move it off 00:00.
DateTime weekStart(DateTime now) => DateTime(now.year, now.month, now.day - (now.weekday - DateTime.monday));

/// In this calendar week (Monday 00:00 local up to now); a minute of clock slack for entries stamped just ahead of now.
bool _within(DateTime at, DateTime now) => !at.isBefore(weekStart(now)) && !at.isAfter(now.add(const Duration(minutes: 1)));

int? _countKinds(List<WeeklyActivity>? activity, List<String> kinds, DateTime now) =>
    activity?.where((a) => kinds.contains(a.kind) && _within(a.at, now)).length;

/// Posts the owner approved this week; null = activity not loaded yet.
///
/// post_created by hand + post_scheduled (with a detail) - post_schedule_cancelled.
/// The scheduler logs its own post_created ("scheduled" plus the type) when a
/// scheduled post goes out; that one is skipped so a post is not counted twice.
/// A post scheduled last week and cancelled this week lowers this week's count
/// (floor 0); rare. Same rule as the web app's postsApproved().
int? approvedPostsThisWeek(List<WeeklyActivity>? activity, DateTime now) {
  if (activity == null) return null;
  var n = 0;
  for (final a in activity) {
    if (!_within(a.at, now)) continue;
    switch (a.kind) {
      case 'post_created':
        if (!(a.detail ?? '').startsWith('scheduled')) n++;
      case 'post_scheduled':
        // No detail = a failed post being retried; not a new approval.
        if ((a.detail ?? '').isNotEmpty) n++;
      case 'post_schedule_cancelled':
        n--;
    }
  }
  return n < 0 ? 0 : n;
}

List<WeeklyTask> weeklyTasks(WeeklyInput i) {
  final tasks = <WeeklyTask>[];
  if (i.verified) {
    final w = i.reviewsWaiting;
    final replies = _countKinds(i.activity, const ['reply_posted'], i.now);
    final t = i.targets.reply;
    tasks.add(WeeklyTask(
      key: WeeklyKey.reply,
      title: 'Reply to reviews',
      detail: replies == null || w == null
          ? 'Checking your reviews…'
          : (w == 0 ? 'No reviews are waiting for a reply' : '$replies of $t ${t == 1 ? 'reply' : 'replies'} this week · $w waiting'),
      count: replies,
      target: t,
      // Nothing waiting counts as done: there is nobody left to answer.
      done: replies == null || w == null ? null : (w == 0 || replies >= t),
      actionLabel: 'Reply',
      action: WeeklyAction.reviewsGoogle,
    ));
  } else {
    tasks.add(const WeeklyTask(
      key: WeeklyKey.connect,
      title: 'Connect your Google profile',
      detail: 'Needed to read reviews, post and add photos',
      count: 0,
      target: 1,
      done: false,
      actionLabel: 'Connect',
      action: WeeklyAction.google,
    ));
  }
  final asked = i.requests?.where((d) => _within(d, i.now)).length;
  final at = i.targets.ask;
  tasks.add(WeeklyTask(
    key: WeeklyKey.ask,
    title: 'Ask customers for reviews',
    detail: asked == null ? 'Checking your requests…' : '$asked of $at ${at == 1 ? 'request' : 'requests'} sent this week',
    count: asked,
    target: at,
    done: asked == null ? null : asked >= at,
    actionLabel: 'Ask',
    action: WeeklyAction.getReviews,
  ));
  if (i.verified) {
    final photos = _countKinds(i.activity, const ['photo_added'], i.now);
    final pt = i.targets.photo;
    tasks.add(WeeklyTask(
      key: WeeklyKey.photo,
      title: 'Add a photo',
      detail: photos == null ? 'Checking…' : '$photos of $pt ${pt == 1 ? 'photo' : 'photos'} added this week',
      count: photos,
      target: pt,
      done: photos == null ? null : photos >= pt,
      actionLabel: 'Add',
      action: WeeklyAction.photos,
    ));
    final posts = approvedPostsThisWeek(i.activity, i.now);
    final qt = i.targets.post;
    tasks.add(WeeklyTask(
      key: WeeklyKey.post,
      title: "Approve this week's post",
      detail: posts == null ? 'Checking…' : '$posts of $qt ${qt == 1 ? 'post' : 'posts'} approved this week',
      count: posts,
      target: qt,
      done: posts == null ? null : posts >= qt,
      actionLabel: 'Review',
      action: WeeklyAction.posts,
    ));
  }
  return tasks;
}

/// "2 unread private messages", or null when there are none.
String? unreadMessagesLine(int unread) => unread > 0 ? count(unread, 'unread private message') : null;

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
