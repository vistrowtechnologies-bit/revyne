import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_profile/hours.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';

/// Fixed clock: Friday 27 Nov 2026 (checked below), so nothing depends on today's date.
DateTime at(int h, [int m = 0, int day = 27]) => DateTime(2026, 11, day, h, m);

List<DayHours> every(String open, String close, {List<String>? days}) => [for (final d in days ?? weekDays) DayHours(d, open, close)];

const weekdays = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY'];

void main() {
  test('the fixed date really is a Friday', () => expect(at(12).weekday, DateTime.friday));

  group('weekRows', () {
    test('Monday first, closed days, single period', () {
      final rows = weekRows(every('10:00', '19:00', days: weekdays));
      expect(rows.map((r) => r.short), ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']);
      expect(rows.first.text, '10 am – 7 pm');
      expect(rows.first.closed, isFalse);
      expect(rows[5].text, 'Closed');
      expect(rows[5].closed, isTrue);
      expect(rows[6].closed, isTrue);
    });

    test('all day reads "24 hours" (00:00 to 24:00 and 00:00 to 00:00)', () {
      expect(weekRows([const DayHours('MONDAY', '00:00', '24:00')]).first.text, '24 hours');
      expect(weekRows([const DayHours('MONDAY', '00:00', '00:00')]).first.text, '24 hours');
    });

    test('several periods are sorted and joined with ", "', () {
      final rows = weekRows(const [DayHours('MONDAY', '16:00', '20:00'), DayHours('MONDAY', '10:00', '13:30')]);
      expect(rows.first.text, '10 am – 1:30 pm, 4 pm – 8 pm');
    });

    test('a close past midnight is shown as the close time', () {
      expect(weekRows(const [DayHours('FRIDAY', '18:00', '02:00')])[4].text, '6 pm – 2 am');
      expect(weekRows(const [DayHours('FRIDAY', '18:00', '24:00')])[4].text, '6 pm – midnight');
    });
  });

  group('openStatus open now', () {
    final h = every('10:00', '19:00');
    test('inside the period', () {
      final s = openStatus(h, const [], at(11));
      expect(s.state, OpenState.open);
      expect(s.text, 'Open now · closes 7 pm');
    });
    test('at the open minute it is open, at the close minute it is closed', () {
      expect(openStatus(h, const [], at(10)).state, OpenState.open);
      expect(openStatus(h, const [], at(19)).state, OpenState.closed);
    });
    test('all day reads "Open 24 hours"', () {
      expect(openStatus(every('00:00', '24:00'), const [], at(3, 15)).text, 'Open 24 hours');
      expect(openStatus(every('00:00', '00:00'), const [], at(3, 15)).text, 'Open 24 hours');
      expect(openStatus(every('00:00', '24:00'), const [], at(3, 15)).state, OpenState.open);
    });
    test('past midnight: open before midnight and closes after it', () {
      final late = [const DayHours('FRIDAY', '18:00', '02:00')];
      expect(openStatus(late, const [], at(23)).text, 'Open now · closes 2 am');
    });
    test('a period that started yesterday counts as open now', () {
      final late = [const DayHours('THURSDAY', '18:00', '02:00')];
      final s = openStatus(late, const [], at(1, 0)); // Friday 01:00
      expect(s.state, OpenState.open);
      expect(s.text, 'Open now · closes 2 am');
      expect(openStatus(late, const [], at(2, 0)).state, OpenState.closed); // ends at 02:00
    });
    test('closing at midnight is labelled midnight', () {
      expect(openStatus(every('10:00', '24:00'), const [], at(12)).text, 'Open now · closes midnight');
    });
    test('several periods: open in the second one', () {
      final h2 = [...every('10:00', '13:00'), ...every('16:00', '20:00')];
      expect(openStatus(h2, const [], at(11)).text, 'Open now · closes 1 pm');
      expect(openStatus(h2, const [], at(17)).text, 'Open now · closes 8 pm');
    });
  });

  group('openStatus closed, next opening', () {
    test('later today', () {
      expect(openStatus(every('10:00', '19:00'), const [], at(8)).text, 'Closed · opens 10 am');
    });
    test('between several periods today', () {
      final h2 = [...every('10:00', '13:00'), ...every('16:00', '20:00')];
      expect(openStatus(h2, const [], at(14)).text, 'Closed · opens 4 pm');
    });
    test('tomorrow', () {
      expect(openStatus(every('10:00', '19:00'), const [], at(21)).text, 'Closed · opens tomorrow 10 am');
    });
    test('a weekday name when it is not tomorrow (Fri evening, open Mon to Thu)', () {
      final h = every('10:00', '19:00', days: ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY']);
      expect(openStatus(h, const [], at(21)).text, 'Closed · opens Mon 10 am');
    });
    test('looks up to 7 days ahead (only open Fridays, now Friday evening)', () {
      final h = every('10:00', '19:00', days: ['FRIDAY']);
      final s = openStatus(h, const [], at(21));
      expect(s.state, OpenState.closed);
      expect(s.text, 'Closed · opens Fri 10 am');
    });
    test('half past times keep their minutes', () {
      expect(openStatus(every('09:30', '17:00'), const [], at(7)).text, 'Closed · opens 9:30 am');
    });
  });

  group('holiday hours', () {
    final weekly = every('10:00', '19:00');
    test('replace the weekly hours on their date', () {
      const today = SpecialDay(date: '2026-11-27', closed: false, open: '12:00', close: '14:00');
      expect(openStatus(weekly, const [today], at(11)).text, 'Closed · opens 12 pm');
      expect(openStatus(weekly, const [today], at(13)).text, 'Open now · closes 2 pm');
      expect(openStatus(weekly, const [today], at(15)).text, 'Closed · opens tomorrow 10 am');
    });
    test('a closed holiday closes the whole day', () {
      const today = SpecialDay(date: '2026-11-27', closed: true);
      final s = openStatus(weekly, const [today], at(11));
      expect(s.state, OpenState.closed);
      expect(s.text, 'Closed · opens tomorrow 10 am');
    });
    test('a closed holiday tomorrow moves the next opening to the day after', () {
      const tomorrow = SpecialDay(date: '2026-11-28', closed: true);
      expect(openStatus(weekly, const [tomorrow], at(21)).text, 'Closed · opens Sun 10 am');
    });
    test('a holiday on another date does not change today', () {
      const other = SpecialDay(date: '2026-12-25', closed: true);
      expect(openStatus(weekly, const [other], at(11)).text, 'Open now · closes 7 pm');
    });
    test('a holiday without times counts as closed', () {
      const odd = SpecialDay(date: '2026-11-27', closed: false);
      expect(openStatus(weekly, const [odd], at(11)).state, OpenState.closed);
    });
  });

  group('no hours', () {
    test('nothing set', () {
      final s = openStatus(const [], const [], at(11));
      expect(s.state, OpenState.unknown);
      expect(s.text, 'Hours not set');
    });
    test('no weekly hours but a holiday is set: the holiday is the next opening', () {
      const holiday = SpecialDay(date: '2026-11-30', closed: false, open: '09:00', close: '17:00');
      final s = openStatus(const [], const [holiday], at(11));
      expect(s.state, OpenState.closed);
      expect(s.text, 'Closed · opens Mon 9 am');
    });
    test('no weekly hours and only a closed holiday: plain "Closed"', () {
      const holiday = SpecialDay(date: '2026-11-30', closed: true);
      expect(openStatus(const [], const [holiday], at(11)).text, 'Closed');
    });
    test('no weekly hours but open on a holiday today', () {
      const holiday = SpecialDay(date: '2026-11-27', closed: false, open: '09:00', close: '17:00');
      expect(openStatus(const [], const [holiday], at(10)).text, 'Open now · closes 5 pm');
    });
  });
}
