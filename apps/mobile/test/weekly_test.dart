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

    test('reply: counts reply_posted this week, waiting reviews decide done', () {
      final t = task(weeklyTasks(input(waiting: 1, activity: [act('reply_posted', const Duration(days: 1)), act('reply_posted', const Duration(days: 2))])), WeeklyKey.reply);
      expect(t.detail, '2 of 3 replies this week · 1 waiting');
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
      expect(t.detail, '0 of 1 reply this week · 2 waiting');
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

    // `now` is Friday 27 Nov 2026 12:00; this week began Monday 23 Nov 00:00.
    int photos(DateTime at) => task(weeklyTasks(input(activity: [WeeklyActivity('photo_added', at)])), WeeklyKey.photo).count!;
    int asked(DateTime at) => task(weeklyTasks(input(requests: [at])), WeeklyKey.ask).count!;

    test('boundary: Monday 00:00 counts, Sunday 23:59 of last week does not', () {
      expect(photos(DateTime(2026, 11, 23)), 1);
      expect(photos(DateTime(2026, 11, 22, 23, 59)), 0);
      expect(photos(DateTime(2026, 11, 22, 23, 59, 59, 999)), 0);
      expect(asked(DateTime(2026, 11, 23)), 1);
      expect(asked(DateTime(2026, 11, 22, 23, 59)), 0);
      for (final k in ['reply_posted', 'post_created', 'post_scheduled']) {
        final key = k == 'reply_posted' ? WeeklyKey.reply : WeeklyKey.post;
        int n(DateTime at) => task(weeklyTasks(input(waiting: 1, activity: [WeeklyActivity(k, at, 'update')])), key).count!;
        expect(n(DateTime(2026, 11, 23)), 1, reason: k);
        expect(n(DateTime(2026, 11, 22, 23, 59)), 0, reason: k);
      }
    });

    test('boundary: today and a moment ago count', () {
      expect(photos(now), 1);
      expect(photos(now.subtract(const Duration(minutes: 5))), 1);
      expect(photos(DateTime(2026, 11, 27)), 1);
      expect(asked(now), 1);
    });

    test('boundary: 6 days ago counts only when it is on or after Monday', () {
      // Friday now: 6 days ago is Saturday of last week, 4 days ago is Monday noon.
      expect(photos(now.subtract(const Duration(days: 6))), 0);
      expect(photos(now.subtract(const Duration(days: 4))), 1);
      // Tuesday now (24 Nov 12:00): 6 days ago is last Wednesday (no), 1 day ago is Monday (yes).
      final tue = DateTime(2026, 11, 24, 12);
      int onTue(DateTime at) => weeklyTasks(WeeklyInput(now: tue, verified: true, reviewsWaiting: 0, requests: [at], activity: [WeeklyActivity('photo_added', at)]))
          .where((t) => t.key == WeeklyKey.photo || t.key == WeeklyKey.ask)
          .fold(0, (a, t) => a + t.count!);
      expect(onTue(tue.subtract(const Duration(days: 6))), 0);
      expect(onTue(tue.subtract(const Duration(days: 1))), 2);
      expect(onTue(DateTime(2026, 11, 23, 0, 0)), 2);
      expect(onTue(DateTime(2026, 11, 22, 23, 59)), 0);
    });

    test('week starts on Monday when now is a Sunday or a Monday', () {
      final sun = DateTime(2026, 11, 29, 23, 30);
      final mon = DateTime(2026, 11, 30, 0, 5);
      expect(weekStart(sun), DateTime(2026, 11, 23));
      expect(weekStart(mon), DateTime(2026, 11, 30));
      WeeklyInput at(DateTime n, DateTime e) => WeeklyInput(now: n, verified: true, reviewsWaiting: 0, requests: [e], activity: const []);
      expect(task(weeklyTasks(at(sun, DateTime(2026, 11, 23))), WeeklyKey.ask).count, 1);
      expect(task(weeklyTasks(at(mon, DateTime(2026, 11, 29, 23, 59))), WeeklyKey.ask).count, 0);
      expect(task(weeklyTasks(at(mon, DateTime(2026, 11, 30))), WeeklyKey.ask).count, 1);
    });

    test('weekStart is local midnight across a daylight-saving change', () {
      expect(weekStart(DateTime(2026, 3, 11, 15)), DateTime(2026, 3, 9));
      expect(weekStart(DateTime(2026, 11, 4, 9)), DateTime(2026, 11, 2));
    });

    test('boundary: an entry more than a minute in the future does not count', () {
      expect(task(weeklyTasks(input(activity: [WeeklyActivity('photo_added', now.add(const Duration(seconds: 30)))])), WeeklyKey.photo).count, 1);
      expect(task(weeklyTasks(input(activity: [WeeklyActivity('photo_added', now.add(const Duration(minutes: 2)))])), WeeklyKey.photo).count, 0);
    });

    test('ask: counts requests this week against the target', () {
      final reqs = [now.subtract(const Duration(days: 1)), now.subtract(const Duration(days: 3)), now.subtract(const Duration(days: 20))];
      final t = task(weeklyTasks(input(requests: reqs)), WeeklyKey.ask);
      expect(t.detail, '2 of 5 requests sent this week');
      expect(t.done, isFalse);
      final done = task(weeklyTasks(input(requests: reqs, targets: const WeeklyTargets(ask: 2))), WeeklyKey.ask);
      expect(done.done, isTrue);
      expect(task(weeklyTasks(input(requests: const [])), WeeklyKey.ask).detail, '0 of 5 requests sent this week');
      expect(task(weeklyTasks(input(requests: const [], targets: const WeeklyTargets(ask: 1))), WeeklyKey.ask).detail, '0 of 1 request sent this week');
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
      expect(t.detail, '1 of 1 photo added this week');
      final none = task(weeklyTasks(input()), WeeklyKey.photo);
      expect(none.detail, '0 of 1 photo added this week');
      expect(none.done, isFalse);
      expect(task(weeklyTasks(input(targets: const WeeklyTargets(photo: 3))), WeeklyKey.photo).detail, '0 of 3 photos added this week');
    });

    test('post: created or scheduled counts, deleted does not', () {
      final ts = weeklyTasks(input(activity: [
        act('post_created', const Duration(days: 2)),
        WeeklyActivity('post_scheduled', now.subtract(const Duration(days: 4)), 'update'),
        act('post_deleted', const Duration(days: 1)),
      ]));
      final t = task(ts, WeeklyKey.post);
      expect(t.count, 2);
      expect(t.detail, '2 of 1 post approved this week');
      expect(t.done, isTrue);
      expect(task(weeklyTasks(input()), WeeklyKey.post).detail, '0 of 1 post approved this week');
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

  group('approved posts this week', () {
    WeeklyActivity a(String kind, {String? detail, Duration ago = const Duration(days: 1)}) => WeeklyActivity(kind, now.subtract(ago), detail);
    int? posts(List<WeeklyActivity>? act) => task(weeklyTasks(input(activity: act)), WeeklyKey.post).count;

    test('created by hand counts 1', () => expect(posts([a('post_created', detail: 'update')]), 1));
    test('scheduled counts 1', () => expect(posts([a('post_scheduled', detail: 'update')]), 1));
    test('scheduled then cancelled is 0', () => expect(posts([a('post_scheduled', detail: 'update'), a('post_schedule_cancelled', ago: const Duration(hours: 2))]), 0));
    test('scheduled and published counts once', () {
      expect(posts([a('post_scheduled', detail: 'update', ago: const Duration(days: 2)), a('post_created', detail: 'scheduled update', ago: const Duration(hours: 1))]), 1);
    });
    test('post_scheduled without detail (a retry) is not counted', () {
      expect(posts([a('post_scheduled')]), 0);
      expect(posts([a('post_scheduled', detail: '')]), 0);
      expect(posts([a('post_scheduled', detail: 'update'), a('post_scheduled', ago: const Duration(hours: 3))]), 1);
    });
    test('scheduled last week, cancelled this week floors at 0', () {
      expect(posts([a('post_scheduled', detail: 'update', ago: const Duration(days: 9)), a('post_schedule_cancelled')]), 0);
      expect(posts([a('post_created', detail: 'update'), a('post_scheduled', detail: 'update', ago: const Duration(days: 9)), a('post_schedule_cancelled')]), 0);
    });
    test('never below 0', () => expect(posts([a('post_schedule_cancelled'), a('post_schedule_cancelled')]), 0));
    test('last week is ignored', () {
      expect(posts([a('post_created', ago: const Duration(days: 6)), a('post_scheduled', detail: 'update', ago: const Duration(days: 9))]), 0);
      expect(posts([a('post_scheduled', detail: 'update', ago: const Duration(days: 9)), a('post_schedule_cancelled')]), 0);
    });
    test('null activity stays Checking…', () {
      final t = task(weeklyTasks(input(activity: null)), WeeklyKey.post);
      expect(t.count, isNull);
      expect(t.detail, 'Checking…');
    });
  });
}
