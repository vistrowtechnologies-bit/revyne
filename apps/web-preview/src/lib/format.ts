// lib/core/format.dart + small date helpers.
// English keeps the hand-written formats below (byte-identical). Hindi switches to Intl ('hi' locale).
import { getLang, t } from '../i18n';

const H = 3600e3;
const D = 24 * H;

export const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
export const SHORT = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
export const WEEK = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

const hi = () => getLang() === 'hi';
const dtf = (o: Intl.DateTimeFormatOptions) => (d: Date) => new Intl.DateTimeFormat('hi', o).format(d);
const hiDay = dtf({ day: 'numeric', month: 'short' });
const hiMonthLong = dtf({ month: 'long' });
const hiWeekdayShort = dtf({ weekday: 'short' });
const hiWeekdayNarrow = dtf({ weekday: 'narrow' });
const hiWeekdayLong = dtf({ weekday: 'long' });
const hiClock = dtf({ hour: 'numeric', minute: '2-digit', hour12: true });
const hiFull = dtf({ day: 'numeric', month: 'short', year: 'numeric' });
const hiFullWd = dtf({ weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' });
// 2026-11-29 is a Sunday: index 0..6 = Sun..Sat, so weekday names can be looked up by getDay().
const sunday = (i: number) => new Date(2026, 10, 29 + i);

/** Month name by index 0-11 in the app language. */
export const monthName = (i: number) => (hi() ? hiMonthLong(new Date(2026, i, 1)) : MONTHS[i]);
/** Weekday by getDay() (0 = Sunday): 'short' (Mon), 'narrow' (M) or 'long' (Monday). */
export function weekdayName(i: number, style: 'short' | 'narrow' | 'long' = 'short') {
  if (hi()) return (style === 'narrow' ? hiWeekdayNarrow : style === 'long' ? hiWeekdayLong : hiWeekdayShort)(sunday(i));
  return style === 'narrow' ? 'SMTWTFS'[i] : style === 'long' ? ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'][i] : WEEK[i];
}

export function timeAgo(t0: Date) {
  const diff = Date.now() - t0.getTime();
  if (hi()) {
    if (diff < 60e3) return t('time.justNow');
    const rtf = new Intl.RelativeTimeFormat('hi', { numeric: 'always', style: 'short' });
    if (diff < H) return rtf.format(-Math.floor(diff / 60e3), 'minute');
    if (diff < D) return rtf.format(-Math.floor(diff / H), 'hour');
    if (diff < 7 * D) return rtf.format(-Math.floor(diff / D), 'day');
    return hiDay(t0);
  }
  if (diff < 60e3) return 'just now';
  if (diff < H) return `${Math.floor(diff / 60e3)}m ago`;
  if (diff < D) return `${Math.floor(diff / H)}h ago`;
  if (diff < 7 * D) return `${Math.floor(diff / D)}d ago`;
  return `${t0.getDate()} ${SHORT[t0.getMonth()]}`;
}
export function greeting(d = new Date()) {
  const h = d.getHours();
  return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
}
export const shortDate = (d: Date) => (hi() ? hiDay(d) : `${d.getDate()} ${SHORT[d.getMonth()]}`);
export const monthLabel = (d: Date) => `${monthName(d.getMonth())} ${d.getFullYear()}`;
/** "1 Dec 2026" (en-IN style) in English, Hindi month in Hindi. */
export const fullDate = (d: Date) => (hi() ? hiFull(d) : d.toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' }));
/** "Tue, 1 Dec 2026". */
export const fullDateWeekday = (d: Date) => (hi() ? hiFullWd(d) : d.toLocaleDateString('en-IN', { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' }));
export function clock(d: Date) {
  if (hi()) return hiClock(d);
  const h = d.getHours() % 12 === 0 ? 12 : d.getHours() % 12;
  return `${h}:${String(d.getMinutes()).padStart(2, '0')} ${d.getHours() < 12 ? 'am' : 'pm'}`;
}
export function whenLabel(d: Date) {
  if (hi()) return `${hiWeekdayShort(d)} ${hiDay(d)}, ${clock(d)}`;
  return `${WEEK[d.getDay()]} ${d.getDate()} ${SHORT[d.getMonth()]}, ${clock(d)}`;
}
export function dayLabel(d: Date) {
  const day = new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
  const n = new Date();
  const today = new Date(n.getFullYear(), n.getMonth(), n.getDate()).getTime();
  const diff = Math.round((today - day) / D);
  if (diff === 0) return t('time.today');
  if (diff === 1) return t('time.yesterday');
  if (hi()) return `${hiWeekdayShort(d)} ${hiDay(d)}`;
  return `${WEEK[d.getDay()]} ${d.getDate()} ${SHORT[d.getMonth()]}`;
}

export function firstName(full?: string | null) {
  const p = (full ?? '').trim().split(/\s+/)[0];
  return p ? p : null;
}

/** "09:30" → "9:30 am"; "24:00" → "midnight" (profile_editors.dart). */
export function timeLabel(s: string) {
  if (s === '24:00' || s === '00:00') return t('time.midnight');
  const [hh, mm] = s.split(':').map(Number);
  if (hi()) return hiClock(new Date(2026, 0, 1, hh, mm));
  const h = hh % 12 === 0 ? 12 : hh % 12;
  return `${h}${mm === 0 ? '' : `:${String(mm).padStart(2, '0')}`} ${hh < 12 ? 'am' : 'pm'}`;
}

/** "1 call", "2 calls" (English plural by adding s). */
export const count = (n: number, word: string) => `${n.toLocaleString('en-IN')} ${word}${n === 1 ? '' : 's'}`;
