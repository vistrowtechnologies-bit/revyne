import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/home/weekly.dart';

// Port of the web app's weekly.ts assertions.
void main() {
  final now = DateTime(2026, 11, 27, 12);
  WeeklyInput input({
    bool verified = true,
    int? waiting = 0,
    List<DateTime>? requests = const [],
    List<WeeklyActivity>? activity = const [],
    WeeklyTargets targets = WeeklyTargets.defaults,
  }) =>
      WeeklyInput(now: now, verified: verified, reviewsWaiting: waiting, requests: requests, activity: activity, targets: targets);
  WeeklyTask task(List<WeeklyTask> ts, WeeklyKey k) => ts.firstWhere((t) => t.key == k);
  WeeklyActivity act(String kind, Duration ago) => WeeklyActivity(kind, now.subtract(ago));

  group('targets', () {
    test('defaults are 3 / 5 / 1 / 1', () {
      const d = WeeklyTargets.defaults;
      expect([d.reply, d.ask, d.photo, d.post], [3, 5, 1, 1]);
      expect(WeeklyTargets.fromJson(null), d);
      expect(WeeklyTargets.fromJson('nonsense'), d);
      expect(WeeklyTargets.fromJson(<String, Object?>{}), d);
    });

    test('clamps to 1..50, rounds, and falls back on odd values', () {
      final t = WeeklyTargets.fromJson({'reply': 0, 'ask': 99, 'photo': 2.6, 'post': 'abc'});
      expect([t.reply, t.ask, t.photo, t.post], [1, 50, 3, 1]);
      expect(WeeklyTargets.fromJson({'reply': -5}).reply, weeklyTargetMin);
      expect(WeeklyTargets.fromJson({'reply': 50}).reply, 50);
      expect(WeeklyTargets.fromJson({'reply': 51}).reply, 50);
      expect(WeeklyTargets.fromJson({'reply': '7'}).reply, 7);
      expect(WeeklyTargets.fromJson({'reply': double.nan}).reply, 3);
      expect(const WeeklyTargets(reply: 500, ask: -1).normalized().reply, 50);
      expect(const WeeklyTargets(reply: 500, ask: -1).normalized().ask, 1);
    });

    test('round-trips through json', () {
      const t = WeeklyTargets(reply: 4, ask: 10, photo: 2, post: 3);
      expect(WeeklyTargets.fromJson(t.toJson()), t);
    });
  });

  group('linked profile', () {
    test('has four tasks, in order', () {
      expect(weeklyTasks(input()).map((t) => t.key).toList(), [WeeklyKey.reply, WeeklyKey.ask, WeeklyKey.photo, WeeklyKey.post]);
    });

    test('titles and actions', () {
      final ts = weeklyTasks(input());
      expect(ts.map((t) => t.title).toList(), ['Reply to reviews', 'Ask customers for reviews', 'Add a photo', "Approve this week's post"]);
      expect(ts.map((t) => t.actionLabel).toList(), ['Reply', 'Ask', 'Add', 'Review']);
      expect(ts.map((t) => t.action).toList(), [WeeklyAction.reviewsGoogle, WeeklyAction.getReviews, WeeklyAction.photos, WeeklyAction.posts]);
    });

    test('reply: counts reply_posted in 7 days, waiting reviews decide done', () {
      final t = task(weeklyTasks(input(waiting: 1, activity: [act('reply_posted', const Duration(days: 1)), act('reply_posted', const Duration(days: 2))])), WeeklyKey.reply);
      expect(t.detail, '2 of 3 replies in 7 days · 1 waiting');
      expect(t.count, 2);
      expect(t.target, 3);
      expect(t.done, isFalse);
      final met = task(weeklyTasks(input(waiting: 4, activity: [for (var i = 0; i < 3; i++) act('reply_posted', const Duration(hours: 5))])), WeeklyKey.reply);
      expect(met.done, isTrue);
    });

    test('reply: nothing waiting counts as done', () {
      final t = task(weeklyTasks(input(waiting: 0)), WeeklyKey.reply);
      expect(t.done, isTrue);
      expect(t.detail, 'No reviews are waiting for a reply');
      expect(t.count, 0);
    });

    test('reply: singular wording when the target is 1', () {
      final t = task(weeklyTasks(input(waiting: 2, targets: const WeeklyTargets(reply: 1))), WeeklyKey.reply);
      expect(t.detail, '0 of 1 reply in 7 days · 2 waiting');
    });

    test('reply: null while reviews or activity are loading', () {
      for (final i in [input(waiting: null), input(activity: null)]) {
        final t = task(weeklyTasks(i), WeeklyKey.reply);
        expect(t.done, isNull);
        expect(t.count, anyOf(isNull, isZero));
        expect(t.detail, 'Checking your reviews…');
      }
      expect(task(weeklyTasks(input(activity: null)), WeeklyKey.reply).count, isNull);
    });

    test('reply: other kinds do not count', () {
      final t = task(weeklyTasks(input(waiting: 1, activity: [act('reply_deleted', const Duration(days: 1)), act('post_created', const Duration(days: 1))])), WeeklyKey.reply);
      expect(t.count, 0);
    });

    test('boundary: exactly 7 days counts, 7 days and a second does not', () {
      expect(task(weeklyTasks(input(activity: [act('photo_added', const Duration(days: 7))])), WeeklyKey.photo).count, 1);
      expect(task(weeklyTasks(input(activity: [act('photo_added', const Duration(days: 7, seconds: 1))])), WeeklyKey.photo).count, 0);
      expect(task(weeklyTasks(input(requests: [now.subtract(const Duration(days: 7))])), WeeklyKey.ask).count, 1);
      expect(task(weeklyTasks(input(requests: [now.subtract(const Duration(days: 7, seconds: 1))])), WeeklyKey.ask).count, 0);
    });

    test('boundary: an entry more than a minute in the future does not count', () {
      expect(task(weeklyTasks(input(activity: [WeeklyActivity('photo_added', now.add(const Duration(seconds: 30)))])), WeeklyKey.photo).count, 1);
      expect(task(weeklyTasks(input(activity: [WeeklyActivity('photo_added', now.add(const Duration(minutes: 2)))])), WeeklyKey.photo).count, 0);
    });

    test('ask: counts requests in the last 7 days against the target', () {
      final reqs = [now.subtract(const Duration(days: 1)), now.subtract(const Duration(days: 3)), now.subtract(const Duration(days: 20))];
      final t = task(weeklyTasks(input(requests: reqs)), WeeklyKey.ask);
      expect(t.detail, '2 of 5 requests sent in 7 days');
      expect(t.done, isFalse);
      final done = task(weeklyTasks(input(requests: reqs, targets: const WeeklyTargets(ask: 2))), WeeklyKey.ask);
      expect(done.done, isTrue);
      expect(task(weeklyTasks(input(requests: const [])), WeeklyKey.ask).detail, '0 of 5 requests sent in 7 days');
      expect(task(weeklyTasks(input(requests: const [], targets: const WeeklyTargets(ask: 1))), WeeklyKey.ask).detail, '0 of 1 request sent in 7 days');
    });

    test('ask: null while loading', () {
      final t = task(weeklyTasks(input(requests: null)), WeeklyKey.ask);
      expect(t.done, isNull);
      expect(t.count, isNull);
      expect(t.detail, 'Checking your requests…');
    });

    test('photo: only photo_added counts', () {
      final t = task(weeklyTasks(input(activity: [act('photo_added', const Duration(days: 3)), act('photo_deleted', const Duration(days: 1))])), WeeklyKey.photo);
      expect(t.count, 1);
      expect(t.done, isTrue);
      expect(t.detail, '1 of 1 photo added in 7 days');
      final none = task(weeklyTasks(input()), WeeklyKey.photo);
      expect(none.detail, '0 of 1 photo added in 7 days');
      expect(none.done, isFalse);
      expect(task(weeklyTasks(input(targets: const WeeklyTargets(photo: 3))), WeeklyKey.photo).detail, '0 of 3 photos added in 7 days');
    });

    test('post: created or scheduled counts, deleted does not', () {
      final ts = weeklyTasks(input(activity: [
        act('post_created', const Duration(days: 2)),
        act('post_scheduled', const Duration(days: 6)),
        act('post_deleted', const Duration(days: 1)),
      ]));
      final t = task(ts, WeeklyKey.post);
      expect(t.count, 2);
      expect(t.detail, '2 of 1 post approved in 7 days');
      expect(t.done, isTrue);
      expect(task(weeklyTasks(input()), WeeklyKey.post).detail, '0 of 1 post approved in 7 days');
    });

    test('photo and post: null while the activity log loads', () {
      final ts = weeklyTasks(input(activity: null));
      for (final k in [WeeklyKey.photo, WeeklyKey.post]) {
        expect(task(ts, k).done, isNull);
        expect(task(ts, k).count, isNull);
        expect(task(ts, k).detail, 'Checking…');
      }
    });
  });

  group('not linked', () {
    test('Connect replaces reply, photo and post; Ask stays', () {
      final ts = weeklyTasks(input(verified: false, waiting: null));
      expect(ts.map((t) => t.key).toList(), [WeeklyKey.connect, WeeklyKey.ask]);
      final c = task(ts, WeeklyKey.connect);
      expect(c.title, 'Connect your Google profile');
      expect(c.done, isFalse);
      expect(c.actionLabel, 'Connect');
      expect(c.action, WeeklyAction.google);
    });
  });

  group('progress', () {
    test('done over known tasks; loading when any is unknown', () {
      final p = weeklyProgress(weeklyTasks(input(waiting: 0, requests: null, activity: const [])));
      expect(p.total, 4);
      expect(p.loading, isTrue);
      expect(p.done, 1); // reply: nothing waiting
      final all = weeklyProgress(weeklyTasks(input(waiting: 0, requests: [for (var i = 0; i < 5; i++) now], activity: [act('photo_added', Duration.zero), act('post_created', Duration.zero)])));
      expect((all.done, all.total, all.loading), (4, 4, false));
    });

    test('total follows the real task count (2 when not linked: Connect and Ask)', () {
      expect(weeklyProgress(weeklyTasks(input(verified: false))).total, 2);
    });
  });

  test('unread line', () {
    expect(unreadMessagesLine(0), isNull);
    expect(unreadMessagesLine(1), '1 unread private message');
    expect(unreadMessagesLine(2), '2 unread private messages');
  });
}
