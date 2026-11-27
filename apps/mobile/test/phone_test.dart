import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/get_reviews/phone.dart';

void main() {
  const india = Country('IN', 'India', '91', 10, 10);

  test('the 18 countries match the web list', () {
    expect(countries.length, 18);
    expect(countries.first.code, 'IN');
    expect(countryOf('XX').code, 'IN');
    expect(countryOf('AE').dial, '971');
  });

  test('every country accepts exactly min..max national digits', () {
    for (final c in countries) {
      expect(
        isValidNumber(c, '7' * (c.min - 1)),
        isFalse,
        reason: '${c.code} min-1',
      );
      expect(isValidNumber(c, '7' * c.min), isTrue, reason: '${c.code} min');
      expect(isValidNumber(c, '7' * c.max), isTrue, reason: '${c.code} max');
      // One over the max: digits are not the dial code, so nothing is stripped.
      expect(
        isValidNumber(c, '7' * (c.max + 1)),
        isFalse,
        reason: '${c.code} max+1',
      );
    }
  });

  test('leading 0, spaces and dashes are dropped', () {
    expect(nationalDigits(india, '098765 43210'), '9876543210');
    expect(nationalDigits(india, '98765-43210'), '9876543210');
    expect(isValidNumber(india, '09876543210'), isTrue);
  });

  test(
    'a typed country code is stripped only with + or when longer than the max',
    () {
      expect(nationalDigits(india, '+91 98765 43210'), '9876543210');
      expect(nationalDigits(india, '919876543210'), '9876543210');
      // 10 digits that happen to start with 91 are a national number, kept as is.
      expect(nationalDigits(india, '9187654321'), '9187654321');
      final gb = countryOf('GB');
      expect(nationalDigits(gb, '+44 7700 900123'), '7700900123');
      expect(nationalDigits(gb, '447700900123'), '7700900123');
      expect(nationalDigits(gb, '07700 900123'), '7700900123');
      expect(waNumber(gb, '+44 07700 900123'), '447700900123');
    },
  );

  test('wa.me number is dial code plus national digits', () {
    expect(waNumber(india, '98765 43210'), '919876543210');
    expect(waNumber(countryOf('AE'), '050-123 4567'), '971501234567');
    expect(waNumber(countryOf('US'), '(415) 555-2671'), '14155552671');
  });

  test('validation texts', () {
    expect(invalidNumberText(india), 'Enter a 10-digit India number.');
    expect(
      invalidNumberText(countryOf('AE')),
      'Enter a 8–9-digit United Arab Emirates number.',
    );
    expect(
      invalidNumberText(countryOf('NZ')),
      'Enter a 8–10-digit New Zealand number.',
    );
    expect(invalidNumberText(countryOf('QA')), 'Enter a 8-digit Qatar number.');
  });
}
