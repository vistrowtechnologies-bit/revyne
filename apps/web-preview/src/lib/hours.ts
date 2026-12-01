// Opening hours for the Google profile page (build order step 5). Pure, so it can be tested.
// Hours come from the Business Profile as { day: 'MONDAY', open: 'HH:MM', close: 'HH:MM' },
// possibly several periods per day; a close at or before the open runs past midnight;
// 00:00 to 24:00 is open all day. Times are read in the viewer's local time (owners in India).
import { timeLabel } from './format';
import { t } from '../i18n';

export type Period = { day: string; open: string; close: string };
export type Special = { date: string; closed: boolean; open?: string; close?: string };

export const WEEK = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY'];
const SHORT: Record<string, string> = { MONDAY: 'Mon', TUESDAY: 'Tue', WEDNESDAY: 'Wed', THURSDAY: 'Thu', FRIDAY: 'Fri', SATURDAY: 'Sat', SUNDAY: 'Sun' };
const JS_DAY = ['SUNDAY', 'MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY'];

const mins = (t: string) => {
  const [h, m] = t.split(':').map(Number);
  return h * 60 + (m || 0);
};
const allDay = (p: { open: string; close: string }) => p.open === '00:00' && (p.close === '24:00' || p.close === '00:00');
const range = (p: { open: string; close: string }) => (allDay(p) ? t('hours.allDay') : `${timeLabel(p.open)} – ${timeLabel(p.close)}`);
const isoDay = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;

/** One row per weekday, Monday first: "10 am – 7 pm", "Closed", "24 hours", or several periods. */
export function weekRows(hours: Period[]): { day: string; short: string; text: string; closed: boolean }[] {
  return WEEK.map((day) => {
    const ps = hours.filter((p) => p.day === day).sort((a, b) => mins(a.open) - mins(b.open));
    return { day, short: SHORT[day], text: ps.length ? ps.map(range).join(', ') : t('hours.closed'), closed: ps.length === 0 };
  });
}

/** Periods for one calendar date as [start, end) minutes from that midnight; holiday hours win. */
function periodsOn(date: Date, hours: Period[], special: Special[]): [number, number][] {
  const sp = special.find((s) => s.date === isoDay(date));
  const list = sp ? (sp.closed || !sp.open || !sp.close ? [] : [{ open: sp.open, close: sp.close }]) : hours.filter((p) => p.day === JS_DAY[date.getDay()]);
  return list.map((p) => {
    if (allDay(p)) return [0, 1440];
    const o = mins(p.open);
    let c = p.close === '24:00' ? 1440 : mins(p.close);
    if (c <= o) c += 1440; // past midnight
    return [o, c];
  });
}

export type OpenStatus = { state: 'open' | 'closed' | 'unknown'; text: string };

export function openStatus(hours: Period[], special: Special[], now: Date): OpenStatus {
  if (!hours.length && !special.length) return { state: 'unknown', text: t('hours.notSet') };
  const day0 = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const nowMin = now.getHours() * 60 + now.getMinutes();
  // Open now: today's periods, or yesterday's that run past midnight.
  const yesterday = new Date(day0);
  yesterday.setDate(yesterday.getDate() - 1);
  const candidates: [number, number][] = [...periodsOn(day0, hours, special), ...periodsOn(yesterday, hours, special).map(([o, c]) => [o - 1440, c - 1440] as [number, number])];
  const current = candidates.filter(([o, c]) => nowMin >= o && nowMin < c).sort((a, b) => b[1] - a[1])[0];
  if (current) {
    if (current[0] <= 0 && current[1] >= 1440 && periodsOn(day0, hours, special).some(([o, c]) => o === 0 && c === 1440)) return { state: 'open', text: t('hours.open24') };
    const closeMin = ((current[1] % 1440) + 1440) % 1440;
    const hh = String(Math.floor(closeMin / 60)).padStart(2, '0');
    const mm = String(closeMin % 60).padStart(2, '0');
    return { state: 'open', text: t('hours.openNow', { time: timeLabel(`${hh}:${mm}`) }) };
  }
  // Closed: find the next opening within a week.
  for (let i = 0; i < 8; i++) {
    const d = new Date(day0);
    d.setDate(d.getDate() + i);
    const next = periodsOn(d, hours, special).map(([o]) => o).filter((o) => i > 0 || o > nowMin).sort((a, b) => a - b)[0];
    if (next !== undefined) {
      const hh = String(Math.floor(next / 60) % 24).padStart(2, '0');
      const mm = String(next % 60).padStart(2, '0');
      const when = i === 0 ? '' : i === 1 ? `${t('hours.tomorrow')} ` : `${SHORT[JS_DAY[d.getDay()]]} `;
      return { state: 'closed', text: t('hours.closedOpens', { when, time: timeLabel(`${hh}:${mm}`) }) };
    }
  }
  return { state: 'closed', text: t('hours.closed') };
}
