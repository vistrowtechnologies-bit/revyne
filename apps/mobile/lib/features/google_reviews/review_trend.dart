// Reviews per week (build order step 3). Pure: counts the Google reviews the app has
// already loaded. Google returns reviews newest first, 50 per page, so when more pages
// exist the oldest loaded review marks how far back the count is complete; weeks before
// that are left out rather than shown as zero. Mirrors web-preview lib/reviewTrend.ts.

class WeekCount {
  const WeekCount(this.start, this.count);

  /// Monday 00:00 (local time) of the week.
  final DateTime start;
  final int count;

  /// Bar label: day/month of the Monday, e.g. "5/10".
  String get label => '${start.day}/${start.month}';

  /// Tooltip title, e.g. "Week of 5 Oct".
  String get title => 'Week of ${shortDate(start)}';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "5 Oct".
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// Monday 00:00 (local time) of the week containing [d].
DateTime weekStartOf(DateTime d) {
  final local = d.toLocal();
  final day = DateTime(local.year, local.month, local.day);
  return DateTime(day.year, day.month, day.day - (day.weekday - DateTime.monday));
}

DateTime _addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

List<WeekCount> reviewsPerWeek(List<DateTime> createdAt, DateTime now, {int weeks = 8, bool morePages = false}) {
  final thisWeek = weekStartOf(now);
  var first = _addDays(thisWeek, -7 * (weeks - 1));
  if (morePages && createdAt.isNotEmpty) {
    // Only weeks fully inside the loaded range are complete.
    final oldest = createdAt.map((d) => d.toLocal()).reduce((a, b) => a.isBefore(b) ? a : b);
    var firstFull = weekStartOf(oldest);
    if (firstFull != oldest) firstFull = _addDays(firstFull, 7);
    if (firstFull.isAfter(first)) first = firstFull;
  }
  final starts = <DateTime>[];
  for (var w = first; !w.isAfter(thisWeek); w = _addDays(w, 7)) {
    starts.add(w);
  }
  final counts = List<int>.filled(starts.length, 0);
  for (final d in createdAt) {
    final i = starts.indexOf(weekStartOf(d));
    if (i >= 0) counts[i]++;
  }
  return [for (var i = 0; i < starts.length; i++) WeekCount(starts[i], counts[i])];
}
