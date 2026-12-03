import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/home/weekly_idea.dart';
import 'package:revyne_app/features/posts/post_filters.dart';

final now = DateTime(2026, 11, 27, 12); // a Friday

GbpPost gbp(String name, String state, DateTime at) =>
    GbpPost(name: name, type: PostType.update, summary: 'caption $name', state: state, createdAt: at);

ScheduledPost sched(String id, String status, DateTime at) =>
    ScheduledPost(id: id, type: PostType.update, summary: 'sched $id', publishAt: at, status: status);

Suggestion idea(String id, String status) => Suggestion(id: id, topic: 'Topic $id', summary: 'Sum', status: status);

void main() {
  rangeBoundaryTests();
  group('PostRange boundaries', () {
    test('this week starts Monday 00:00', () {
      expect(PostRange.thisWeek.contains(DateTime(2026, 11, 23), now), isTrue);
      expect(PostRange.thisWeek.contains(DateTime(2026, 11, 22, 23, 59), now), isFalse);
    });
    test('this month starts on the 1st', () {
      expect(PostRange.thisMonth.contains(DateTime(2026, 11, 1), now), isTrue);
      expect(PostRange.thisMonth.contains(DateTime(2026, 10, 31, 23, 59), now), isFalse);
    });
    test('last 3 months goes back to the same day', () {
      expect(PostRange.last3Months.contains(DateTime(2026, 8, 27), now), isTrue);
      expect(PostRange.last3Months.contains(DateTime(2026, 8, 26, 23, 59), now), isFalse);
    });
    test('all time takes everything', () {
      expect(PostRange.allTime.contains(DateTime(2001), now), isTrue);
    });
  });

  group('lists per chip', () {
    final src = PostSources(
      ideas: [idea('a', 'new'), idea('b', 'used'), idea('c', 'dismissed')],
      scheduled: [
        sched('p2', 'pending', DateTime(2026, 12, 5)),
        sched('p1', 'publishing', DateTime(2026, 12, 1)),
        sched('f1', 'failed', DateTime(2026, 11, 25)),
        sched('f-old', 'failed', DateTime(2026, 11, 10)),
      ],
      posts: [
        gbp('live-old', 'LIVE', DateTime(2026, 9, 1)),
        gbp('live-new', 'LIVE', DateTime(2026, 11, 26)),
        gbp('wait', 'PROCESSING', DateTime(2026, 11, 27)),
        gbp('bad', 'REJECTED', DateTime(2026, 11, 20)),
      ],
    );
    List<String> ids(PostTab t, {IdeaFilter f = IdeaFilter.pending, PostRange r = PostRange.allTime}) =>
        [for (final i in postItemsFor(src, t, ideaFilter: f, range: r, now: now)) i.id];

    test('ideas sub chips map to status', () {
      expect(ids(PostTab.ideas), ['idea:a']);
      expect(ids(PostTab.ideas, f: IdeaFilter.approved), ['idea:b']);
      expect(ids(PostTab.ideas, f: IdeaFilter.rejected), ['idea:c']);
    });
    test('scheduled = pending and publishing, soonest first', () {
      expect(ids(PostTab.scheduled), ['scheduled:p1', 'scheduled:p2']);
    });
    test('posted = LIVE and PROCESSING, newest first, filtered by date', () {
      expect(ids(PostTab.posted), ['gbp:wait', 'gbp:live-new', 'gbp:live-old']);
      expect(ids(PostTab.posted, r: PostRange.thisMonth), ['gbp:wait', 'gbp:live-new']);
    });
    test('not posted = failed (last 7 days) + rejected; dismissed ideas are not here', () {
      expect(ids(PostTab.notPosted), ['scheduled:f1', 'gbp:bad']);
    });
  });

  group('status lines', () {
    test('scheduled is amber with a date and time, never a countdown', () {
      final s = statusLineFor(PostItem.fromScheduled(sched('x', 'pending', DateTime(2026, 12, 3, 16, 30))));
      expect(s.text, 'Scheduled for Thu 3 Dec, 4:30 pm');
      expect(s.tone, StatusTone.amber);
      expect(s.text.toLowerCase(), isNot(contains('countdown')));
      expect(s.text, isNot(contains('in 2 hours')));
    });
    test('posted green, processing amber, rejected red, failed red', () {
      final live = statusLineFor(PostItem.fromGbp(gbp('a', 'LIVE', DateTime(2026, 11, 27))));
      expect((live.text, live.tone), ('Posted 27 Nov', StatusTone.green));
      final wait = statusLineFor(PostItem.fromGbp(gbp('a', 'PROCESSING', DateTime(2026, 11, 27))));
      expect((wait.text, wait.tone), ('Waiting for Google', StatusTone.amber));
      final bad = statusLineFor(PostItem.fromGbp(gbp('a', 'REJECTED', DateTime(2026, 11, 27))));
      expect((bad.text, bad.tone), ("Google didn't accept this post", StatusTone.red));
      final failed = statusLineFor(PostItem.fromScheduled(sched('a', 'failed', DateTime(2026, 11, 27))));
      expect((failed.text, failed.tone), ('Failed', StatusTone.red));
    });
  });

  test('empty copy has a title and a hint for every list', () {
    for (final t in PostTab.values) {
      for (final f in IdeaFilter.values) {
        final c = emptyCopyFor(t, f);
        expect(c.title, isNotEmpty);
        expect(c.hint, isNotEmpty);
      }
    }
    expect(emptyCopyFor(PostTab.scheduled, IdeaFilter.pending).title, 'No scheduled posts');
  });
}

void rangeBoundaryTests() {
  group('PostRange calendar boundaries', () {
    test('last 3 months from 31 May starts 28 Feb (not 3 Mar)', () {
      final now = DateTime(2026, 5, 31, 12);
      expect(PostRange.last3Months.contains(DateTime(2026, 2, 28, 9), now), isTrue);
      expect(PostRange.last3Months.contains(DateTime(2026, 2, 27, 23), now), isFalse);
    });
    test('31 Aug starts 31 May; 30 Nov starts 30 Aug; leap year 29 May -> 29 Feb', () {
      expect(threeMonthsBefore(DateTime(2026, 8, 31)), DateTime(2026, 5, 31));
      expect(threeMonthsBefore(DateTime(2026, 11, 30)), DateTime(2026, 8, 30));
      expect(threeMonthsBefore(DateTime(2028, 5, 31)), DateTime(2028, 2, 29));
      expect(threeMonthsBefore(DateTime(2027, 5, 31)), DateTime(2027, 2, 28));
      expect(threeMonthsBefore(DateTime(2026, 1, 31)), DateTime(2025, 10, 31));
    });
    test('this week starts on the Monday midnight even after a DST change', () {
      // Wed 1 Apr 2026 and Wed 4 Nov 2026 sit right after DST shifts in many zones.
      for (final now in [DateTime(2026, 4, 1, 10), DateTime(2026, 11, 4, 10), DateTime(2026, 3, 30, 8)]) {
        final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
        expect(PostRange.thisWeek.contains(monday, now), isTrue);
        expect(PostRange.thisWeek.contains(monday.subtract(const Duration(minutes: 1)), now), isFalse);
      }
    });
  });
}
