import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_reviews/review_trend.dart';

void main() {
  // Wed 8 Oct 2025 (local). Monday of that week = 6 Oct.
  final now = DateTime(2025, 10, 8, 15);

  test('weeks start on Monday, Sundays belong to the week before', () {
    expect(weekStartOf(DateTime(2025, 10, 6)), DateTime(2025, 10, 6)); // Monday
    expect(weekStartOf(DateTime(2025, 10, 8, 23, 59)), DateTime(2025, 10, 6));
    expect(weekStartOf(DateTime(2025, 10, 12, 23, 59)), DateTime(2025, 10, 6)); // Sunday
    expect(weekStartOf(DateTime(2025, 10, 13)), DateTime(2025, 10, 13)); // next Monday
    expect(weekStartOf(DateTime(2025, 10, 6)).weekday, DateTime.monday);
  });

  test('empty list gives 8 zero weeks ending this week', () {
    final w = reviewsPerWeek([], now);
    expect(w.length, 8);
    expect(w.every((x) => x.count == 0), isTrue);
    expect(w.last.start, DateTime(2025, 10, 6));
    expect(w.first.start, DateTime(2025, 8, 18));
    expect(reviewsPerWeek([], now, morePages: true).length, 8);
  });

  test('a review in the current week lands in the last bar', () {
    final w = reviewsPerWeek([DateTime(2025, 10, 8, 9), DateTime(2025, 10, 6, 0, 1)], now);
    expect(w.last.count, 2);
    expect(w.take(7).every((x) => x.count == 0), isTrue);
  });

  test('counts per week, Sunday goes to the earlier week, older than 8 weeks ignored', () {
    final w = reviewsPerWeek([
      DateTime(2025, 10, 5, 22), // Sunday, week of 29 Sep
      DateTime(2025, 10, 1),
      DateTime(2025, 9, 30),
      DateTime(2025, 10, 7),
      DateTime(2025, 8, 18), // first window week
      DateTime(2025, 8, 17), // Sunday before the window: dropped
    ], now);
    expect(w.map((x) => x.count).toList(), [1, 0, 0, 0, 0, 0, 3, 1]);
  });

  test('more pages: weeks older than the oldest loaded review are left out', () {
    // Oldest loaded is Wed 24 Sep, so 22 Sep week is partial; first full week is 29 Sep.
    final w = reviewsPerWeek([DateTime(2025, 10, 7), DateTime(2025, 9, 24)], now, morePages: true);
    expect(w.map((x) => x.start).toList(), [DateTime(2025, 9, 29), DateTime(2025, 10, 6)]);
    expect(w.map((x) => x.count).toList(), [0, 1]);
  });

  test('more pages: oldest exactly on a Monday keeps that week', () {
    final w = reviewsPerWeek([DateTime(2025, 9, 22), DateTime(2025, 10, 7)], now, morePages: true);
    expect(w.first.start, DateTime(2025, 9, 22));
    expect(w.length, 3);
    expect(w.first.count, 1);
  });

  test('no more pages: unloaded older weeks show as zero', () {
    final w = reviewsPerWeek([DateTime(2025, 10, 7), DateTime(2025, 9, 24)], now);
    expect(w.length, 8);
    expect(w.map((x) => x.count).toList(), [0, 0, 0, 0, 0, 1, 0, 1]);
  });

  test('more pages with an old oldest review keeps the full 8 weeks', () {
    final w = reviewsPerWeek([DateTime(2025, 10, 7), DateTime(2025, 1, 1)], now, morePages: true);
    expect(w.length, 8);
  });

  test('label and title formats', () {
    final w = WeekCount(DateTime(2025, 10, 5), 3);
    expect(w.label, '5/10');
    expect(w.title, 'Week of 5 Oct');
    expect(WeekCount(DateTime(2025, 12, 29), 0).label, '29/12');
    expect(shortDate(DateTime(2026, 1, 12)), '12 Jan');
  });

  test('crosses a month boundary', () {
    final w = reviewsPerWeek([], DateTime(2025, 11, 2), weeks: 2); // Sunday 2 Nov -> week of 27 Oct
    expect(w.map((x) => x.label).toList(), ['20/10', '27/10']);
  });
}
