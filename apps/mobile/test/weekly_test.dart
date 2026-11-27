import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/home/weekly.dart';

void main() {
  final now = DateTime(2026, 11, 27, 12);
  WeeklyInput input({
    bool verified = true,
    int? waiting = 0,
    int unread = 0,
    int visits = 0,
    List<WeeklyActivity>? activity = const [],
  }) =>
      WeeklyInput(now: now, verified: verified, reviewsWaiting: waiting, unreadMessages: unread, visits7d: visits, activity: activity);
  WeeklyTask task(List<WeeklyTask> ts, WeeklyKey k) => ts.firstWhere((t) => t.key == k);
  WeeklyActivity act(String kind, Duration ago) => WeeklyActivity(kind, now.subtract(ago));

  group('linked profile', () {
    test('has five tasks, in order', () {
      expect(weeklyTasks(input()).map((t) => t.key).toList(),
          [WeeklyKey.reviews, WeeklyKey.post, WeeklyKey.photo, WeeklyKey.messages, WeeklyKey.ask]);
    });

    test('reviews: waiting count, done only at zero', () {
      final t = task(weeklyTasks(input(waiting: 3)), WeeklyKey.reviews);
      expect(t.done, isFalse);
      expect(t.detail, '3 waiting for your reply');
      expect(t.action, WeeklyAction.reviewsGoogle);
      final done = task(weeklyTasks(input(waiting: 0)), WeeklyKey.reviews);
      expect(done.done, isTrue);
      expect(done.detail, 'Every loaded review has a reply');
    });

    test('reviews: null while loading', () {
      final t = task(weeklyTasks(input(waiting: null)), WeeklyKey.reviews);
      expect(t.done, isNull);
      expect(t.detail, 'Checking your reviews…');
    });

    test('post: done after a created or scheduled post in the last 7 days', () {
      expect(task(weeklyTasks(input(activity: [act('post_created', const Duration(days: 2))])), WeeklyKey.post).done, isTrue);
      expect(task(weeklyTasks(input(activity: [act('post_scheduled', const Duration(days: 6))])), WeeklyKey.post).done, isTrue);
    });

    test('post: exactly 7 days still counts, 7 days and a second does not', () {
      expect(task(weeklyTasks(input(activity: [act('post_created', const Duration(days: 7))])), WeeklyKey.post).done, isTrue);
      expect(task(weeklyTasks(input(activity: [act('post_created', const Duration(days: 7, seconds: 1))])), WeeklyKey.post).done, isFalse);
    });

    test('post: other kinds and deleted posts do not count', () {
      final ts = weeklyTasks(input(activity: [
        act('post_deleted', const Duration(days: 1)),
        act('reply_posted', const Duration(days: 1)),
        act('photo_added', const Duration(days: 1)),
      ]));
      expect(task(ts, WeeklyKey.post).done, isFalse);
      expect(task(ts, WeeklyKey.post).detail, 'No post in the last 7 days');
    });

    test('photo: only photo_added in the last 7 days counts', () {
      expect(task(weeklyTasks(input(activity: [act('photo_added', const Duration(days: 3))])), WeeklyKey.photo).done, isTrue);
      expect(task(weeklyTasks(input(activity: [act('photo_added', const Duration(days: 9))])), WeeklyKey.photo).done, isFalse);
      expect(task(weeklyTasks(input(activity: [act('post_created', const Duration(days: 1))])), WeeklyKey.photo).done, isFalse);
    });

    test('post and photo are null while the activity log is loading, and say so', () {
      final ts = weeklyTasks(input(activity: null));
      expect(task(ts, WeeklyKey.post).done, isNull);
      expect(task(ts, WeeklyKey.post).detail, 'Checking your activity…');
      expect(task(ts, WeeklyKey.photo).done, isNull);
    });

    test('messages: unread count, done only at zero', () {
      expect(task(weeklyTasks(input(unread: 2)), WeeklyKey.messages).done, isFalse);
      expect(task(weeklyTasks(input(unread: 2)), WeeklyKey.messages).detail, '2 unread');
      expect(task(weeklyTasks(input(unread: 0)), WeeklyKey.messages).detail, 'No unread messages');
      expect(task(weeklyTasks(input(unread: 0)), WeeklyKey.messages).action, WeeklyAction.reviewsPrivate);
    });

    test('ask: done when there was at least one visit, with singular and plural wording', () {
      expect(task(weeklyTasks(input(visits: 0)), WeeklyKey.ask).done, isFalse);
      expect(task(weeklyTasks(input(visits: 0)), WeeklyKey.ask).detail, 'No review-page visits in the last 7 days');
      expect(task(weeklyTasks(input(visits: 1)), WeeklyKey.ask).detail, '1 review-page visit in the last 7 days');
      expect(task(weeklyTasks(input(visits: 5)), WeeklyKey.ask).detail, '5 review-page visits in the last 7 days');
      expect(task(weeklyTasks(input(visits: 5)), WeeklyKey.ask).action, WeeklyAction.getReviews);
    });
  });

  group('profile not linked', () {
    test('Connect replaces the three Google tasks', () {
      final ts = weeklyTasks(input(verified: false));
      expect(ts.map((t) => t.key).toList(), [WeeklyKey.connect, WeeklyKey.messages, WeeklyKey.ask]);
      expect(task(ts, WeeklyKey.connect).done, isFalse);
      expect(task(ts, WeeklyKey.connect).action, WeeklyAction.google);
    });
  });

  group('progress', () {
    test('counts done over known tasks; total is every task', () {
      final p = weeklyProgress(weeklyTasks(input(waiting: 0, unread: 0, visits: 3, activity: [act('post_created', const Duration(days: 1))])));
      expect(p.done, 4); // reviews, post, messages, ask (photo missing)
      expect(p.total, 5);
      expect(p.loading, isFalse);
    });

    test('loading is true while any state is unknown', () {
      final p = weeklyProgress(weeklyTasks(input(waiting: null, activity: null)));
      expect(p.loading, isTrue);
      expect(p.total, 5);
      expect(p.done, 1); // only messages (0 unread) is known and done; ask is known but false (0 visits)
    });
  });
}
