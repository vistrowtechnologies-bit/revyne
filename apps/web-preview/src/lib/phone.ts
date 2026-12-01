// WhatsApp numbers with a country code (build order step 4). Pure, so it can be tested.
// India stays the default; the list covers countries where Indian businesses' customers
// most often have numbers. Lengths are national numbers without the leading 0.

export type Country = { code: string; name: string; dial: string; min: number; max: number };

export const COUNTRIES: Country[] = [
  { code: 'IN', name: 'India', dial: '91', min: 10, max: 10 },
  { code: 'AE', name: 'United Arab Emirates', dial: '971', min: 8, max: 9 },
  { code: 'SA', name: 'Saudi Arabia', dial: '966', min: 9, max: 9 },
  { code: 'QA', name: 'Qatar', dial: '974', min: 8, max: 8 },
  { code: 'OM', name: 'Oman', dial: '968', min: 8, max: 8 },
  { code: 'KW', name: 'Kuwait', dial: '965', min: 8, max: 8 },
  { code: 'BH', name: 'Bahrain', dial: '973', min: 8, max: 8 },
  { code: 'NP', name: 'Nepal', dial: '977', min: 10, max: 10 },
  { code: 'BD', name: 'Bangladesh', dial: '880', min: 10, max: 10 },
  { code: 'LK', name: 'Sri Lanka', dial: '94', min: 9, max: 9 },
  { code: 'SG', name: 'Singapore', dial: '65', min: 8, max: 8 },
  { code: 'MY', name: 'Malaysia', dial: '60', min: 9, max: 10 },
  { code: 'GB', name: 'United Kingdom', dial: '44', min: 10, max: 10 },
  { code: 'US', name: 'United States', dial: '1', min: 10, max: 10 },
  { code: 'CA', name: 'Canada', dial: '1', min: 10, max: 10 },
  { code: 'AU', name: 'Australia', dial: '61', min: 9, max: 9 },
  { code: 'NZ', name: 'New Zealand', dial: '64', min: 8, max: 10 },
  { code: 'DE', name: 'Germany', dial: '49', min: 10, max: 11 },
];

export const countryOf = (code: string) => COUNTRIES.find((c) => c.code === code) ?? COUNTRIES[0];

/** National digits: drops spaces, dashes, a leading 0 and the country code if it was typed too. */
export function nationalDigits(c: Country, typed: string): string {
  let d = typed.replace(/\D/g, '');
  if (typed.trim().startsWith('+') || d.length > c.max) {
    if (d.startsWith(c.dial)) d = d.slice(c.dial.length);
  }
  if (d.startsWith('0')) d = d.replace(/^0+/, '');
  return d;
}

export function isValidNumber(c: Country, typed: string): boolean {
  const d = nationalDigits(c, typed);
  return d.length >= c.min && d.length <= c.max;
}

/** Full international number for wa.me (digits only, with country code). */
export function waNumber(c: Country, typed: string): string {
  return `${c.dial}${nationalDigits(c, typed)}`;
}

/** Shown first in the country picker (SCREEN_BRIEF Get Reviews 3): where RevYne's customers most often are. */
export const PINNED = ['IN', 'US', 'GB', 'AE', 'AU'];

/** Picker order: the pinned five as listed, then every other country A to Z. */
export function pickerOrder(): Country[] {
  const pinned = PINNED.map((code) => COUNTRIES.find((c) => c.code === code)).filter((c): c is Country => !!c);
  const rest = COUNTRIES.filter((c) => !PINNED.includes(c.code)).sort((a, b) => a.name.localeCompare(b.name));
  return [...pinned, ...rest];
}
