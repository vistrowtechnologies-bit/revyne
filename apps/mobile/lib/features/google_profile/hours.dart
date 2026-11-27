// Opening hours for the Google profile page. Pure logic, so it can be tested with a fixed `now`.
// Hours come from the Business Profile as {day: 'MONDAY', open: 'HH:MM', close: 'HH:MM'}, possibly
// several periods per day. A close at or before the open runs past midnight; 00:00 to 24:00 (or
// 00:00) is open all day. Holiday hours replace the weekly hours on their date. Times are read in
// the device's local time. Mirrors apps/web-preview/src/lib/hours.ts.
import 'profile_editors.dart' show timeLabel;
import 'profile_repository.dart';

const _short = {
  'MONDAY': 'Mon',
  'TUESDAY': 'Tue',
  'WEDNESDAY': 'Wed',
  'THURSDAY': 'Thu',
  'FRIDAY': 'Fri',
  'SATURDAY': 'Sat',
  'SUNDAY': 'Sun',
};

int _mins(String t) {
  final p = t.split(':');
  return int.parse(p[0]) * 60 + (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
}

bool _allDay(String open, String close) =>
    open == '00:00' && (close == '24:00' || close == '00:00');

String _range(DayHours p) => _allDay(p.open, p.close)
    ? '24 hours'
    : '${timeLabel(p.open)} – ${timeLabel(p.close)}';

String _isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _hhmm(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

class WeekRow {
  const WeekRow({
    required this.day,
    required this.short,
    required this.text,
    required this.closed,
  });
  final String day;
  final String short;
  final String text;
  final bool closed;
}

/// One row per weekday, Monday first: "10 am – 7 pm", "Closed", "24 hours", or several periods.
List<WeekRow> weekRows(List<DayHours> hours) => [
  for (final day in weekDays)
    () {
      final ps = hours.where((p) => p.day == day).toList()
        ..sort((a, b) => _mins(a.open).compareTo(_mins(b.open)));
      return WeekRow(
        day: day,
        short: _short[day]!,
        text: ps.isEmpty ? 'Closed' : ps.map(_range).join(', '),
        closed: ps.isEmpty,
      );
    }(),
];

/// Periods for one calendar date as [start, end) minutes from that midnight; holiday hours win.
List<(int, int)> _periodsOn(
  DateTime date,
  List<DayHours> hours,
  List<SpecialDay> special,
) {
  final iso = _isoDay(date);
  SpecialDay? sp;
  for (final s in special) {
    if (s.date == iso) {
      sp = s;
      break;
    }
  }
  final List<({String open, String close})> list;
  if (sp != null) {
    list = sp.closed || sp.open == null || sp.close == null
        ? const []
        : [(open: sp.open!, close: sp.close!)];
  } else {
    final day = weekDays[date.weekday - 1];
    list = [
      for (final p in hours)
        if (p.day == day) (open: p.open, close: p.close),
    ];
  }
  return [
    for (final p in list)
      if (_allDay(p.open, p.close))
        (0, 1440)
      else
        () {
          final o = _mins(p.open);
          var c = p.close == '24:00' ? 1440 : _mins(p.close);
          if (c <= o) c += 1440; // past midnight
          return (o, c);
        }(),
  ];
}

enum OpenState { open, closed, unknown }

class OpenStatus {
  const OpenStatus(this.state, this.text);
  final OpenState state;
  final String text;
}

OpenStatus openStatus(
  List<DayHours> hours,
  List<SpecialDay> special,
  DateTime now,
) {
  if (hours.isEmpty && special.isEmpty) {
    return const OpenStatus(OpenState.unknown, 'Hours not set');
  }
  final day0 = DateTime(now.year, now.month, now.day);
  final t = now.hour * 60 + now.minute;
  // Open now: today's periods, or yesterday's that run past midnight.
  final today = _periodsOn(day0, hours, special);
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  final candidates = <(int, int)>[
    ...today,
    for (final (o, c) in _periodsOn(yesterday, hours, special))
      (o - 1440, c - 1440),
  ];
  final live = candidates.where((p) => t >= p.$1 && t < p.$2).toList()
    ..sort((a, b) => b.$2.compareTo(a.$2));
  if (live.isNotEmpty) {
    final cur = live.first;
    if (cur.$1 <= 0 &&
        cur.$2 >= 1440 &&
        today.any((p) => p.$1 == 0 && p.$2 == 1440)) {
      return const OpenStatus(OpenState.open, 'Open 24 hours');
    }
    final closeMin = ((cur.$2 % 1440) + 1440) % 1440;
    return OpenStatus(
      OpenState.open,
      'Open now · closes ${timeLabel(_hhmm(closeMin))}',
    );
  }
  // Closed: find the next opening within a week.
  for (var i = 0; i < 8; i++) {
    final d = DateTime(now.year, now.month, now.day + i);
    final starts = [
      for (final (o, _) in _periodsOn(d, hours, special))
        if (i > 0 || o > t) o,
    ]..sort();
    if (starts.isNotEmpty) {
      final when = i == 0
          ? ''
          : i == 1
          ? 'tomorrow '
          : '${_short[weekDays[d.weekday - 1]]} ';
      return OpenStatus(
        OpenState.closed,
        'Closed · opens $when${timeLabel(_hhmm(starts.first % 1440))}',
      );
    }
  }
  return const OpenStatus(OpenState.closed, 'Closed');
}
