// Posts page rules (build order: Posts and Photos, 27 Nov). Pure, so it can be tested.
import { t } from '../i18n';

export type Range = 'week' | 'month' | 'quarter' | 'all';
export const RANGES: { value: Range; label: string }[] = [
  { value: 'week', label: 'This week' },
  { value: 'month', label: 'This month' },
  { value: 'quarter', label: 'Last 3 months' },
  { value: 'all', label: 'All time' },
];

/** Start of the range, or null for all time. Weeks start on Monday (India). */
export function rangeStart(range: Range, now: Date): Date | null {
  const day0 = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  if (range === 'all') return null;
  if (range === 'week') {
    day0.setDate(day0.getDate() - ((day0.getDay() + 6) % 7));
    return day0;
  }
  if (range === 'month') return new Date(now.getFullYear(), now.getMonth(), 1);
  const q = new Date(day0);
  q.setDate(q.getDate() - 90);
  return q;
}

export function inRange(d: Date, range: Range, now: Date) {
  const s = rangeStart(range, now);
  return s === null || d.getTime() >= s.getTime();
}

export type IdeaStatus = 'new' | 'used' | 'dismissed';
/** Ideas sub-chips: Pending = new, Approved = used for a post, Rejected = dismissed. */
export const IDEA_CHIPS: { value: IdeaStatus; label: string }[] = [
  { value: 'new', label: 'Pending' },
  { value: 'used', label: 'Approved' },
  { value: 'dismissed', label: 'Rejected' },
];

export type Tone = 'amber' | 'green' | 'red';
/** Status line for a Google post. LIVE = posted, REJECTED = not posted, anything else = Google is checking. */
export function googleStatus(state: string): { label: string; tone: Tone; bucket: 'posted' | 'not_posted' } {
  if (state === 'LIVE') return { label: t('posts.status.posted'), tone: 'green', bucket: 'posted' };
  if (state === 'REJECTED') return { label: t('posts.status.rejected'), tone: 'red', bucket: 'not_posted' };
  return { label: t('posts.status.checking'), tone: 'amber', bucket: 'posted' };
}

/** Status line for a scheduled post (never a countdown: "Scheduled for <date>"). */
export function scheduledStatus(status: string): { label: string; tone: Tone; bucket: 'scheduled' | 'not_posted' } {
  if (status === 'failed') return { label: t('posts.status.failed'), tone: 'red', bucket: 'not_posted' };
  return { label: status === 'publishing' ? t('common.postingNow') : t('common.scheduled'), tone: 'amber', bucket: 'scheduled' };
}
