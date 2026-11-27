// WhatsApp numbers with a country code (build order step 4). Pure, so it can be
// tested. Mirrors apps/web-preview/src/lib/phone.ts: same countries, same rules.
// Lengths are national numbers without the leading 0.

class Country {
  const Country(this.code, this.name, this.dial, this.min, this.max);

  final String code;
  final String name;

  /// Dial code without the plus sign.
  final String dial;
  final int min;
  final int max;
}

const countries = <Country>[
  Country('IN', 'India', '91', 10, 10),
  Country('AE', 'United Arab Emirates', '971', 8, 9),
  Country('SA', 'Saudi Arabia', '966', 9, 9),
  Country('QA', 'Qatar', '974', 8, 8),
  Country('OM', 'Oman', '968', 8, 8),
  Country('KW', 'Kuwait', '965', 8, 8),
  Country('BH', 'Bahrain', '973', 8, 8),
  Country('NP', 'Nepal', '977', 10, 10),
  Country('BD', 'Bangladesh', '880', 10, 10),
  Country('LK', 'Sri Lanka', '94', 9, 9),
  Country('SG', 'Singapore', '65', 8, 8),
  Country('MY', 'Malaysia', '60', 9, 10),
  Country('GB', 'United Kingdom', '44', 10, 10),
  Country('US', 'United States', '1', 10, 10),
  Country('CA', 'Canada', '1', 10, 10),
  Country('AU', 'Australia', '61', 9, 9),
  Country('NZ', 'New Zealand', '64', 8, 10),
  Country('DE', 'Germany', '49', 10, 11),
];

/// The country for [code], or India when unknown.
Country countryOf(String code) =>
    countries.firstWhere((c) => c.code == code, orElse: () => countries.first);

/// National digits: drops spaces, dashes, a leading 0 and the country code if it
/// was typed too (only when the input starts with + or is longer than the
/// national maximum).
String nationalDigits(Country c, String typed) {
  var d = typed.replaceAll(RegExp(r'\D'), '');
  if (typed.trim().startsWith('+') || d.length > c.max) {
    if (d.startsWith(c.dial)) d = d.substring(c.dial.length);
  }
  if (d.startsWith('0')) d = d.replaceFirst(RegExp(r'^0+'), '');
  return d;
}

bool isValidNumber(Country c, String typed) {
  final n = nationalDigits(c, typed).length;
  return n >= c.min && n <= c.max;
}

/// Full international number for wa.me (digits only, with the dial code).
String waNumber(Country c, String typed) =>
    '${c.dial}${nationalDigits(c, typed)}';

/// Validation text, as on the web: "Enter a 10-digit India number." or "8–9-digit".
String invalidNumberText(Country c) =>
    'Enter a ${c.min == c.max ? '${c.min}' : '${c.min}–${c.max}'}-digit ${c.name} number.';
