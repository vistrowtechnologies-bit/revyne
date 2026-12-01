// Account page logic (build order step 6). Pure, so it can be tested.
// Plan: read from RevYne's own subscriptions table row (client read-only; written only by the
// billing backend, which does not exist yet). Nothing here invents prices or refund terms.
// Fill counters: what the owner has set, counted from real data only.

import { t } from '../i18n';
import { fullDate } from './format';

export type SubStatus = 'active' | 'pending' | 'past_due' | 'cancelled' | 'expired';
export type Subscription = { plan: string; status: SubStatus; periodEnd: Date | null; provider: 'google_play' | 'razorpay' | null };
export type PlanView = { name: string; pill: string; tone: 'ok' | 'warn' | 'bad' | 'neutral'; lines: string[]; manageUrl?: string };

export const PLAY_SUBSCRIPTIONS = 'https://play.google.com/store/account/subscriptions'; // not-an-icon

const dateLabel = fullDate;
const titleCase = (s: string) => s.replace(/[_-]+/g, ' ').replace(/\b\w/g, (c) => c.toUpperCase());

export function planView(sub: Subscription | null, now: Date): PlanView {
  if (!sub || sub.plan === 'free') {
    return { name: t('plan.free.name'), pill: t('plan.free.pill'), tone: 'neutral', lines: [t('plan.free.line')] };
  }
  const name = t('plan.name', { name: titleCase(sub.plan) });
  const end = sub.periodEnd;
  const manageUrl = sub.provider === 'google_play' ? PLAY_SUBSCRIPTIONS : undefined;
  const manage = sub.provider === 'google_play' ? t('plan.manage.play') : t('plan.manage.support');
  switch (sub.status) {
    case 'active':
      return { name, pill: t('plan.active.pill'), tone: 'ok', lines: [end ? t('plan.active.next', { date: dateLabel(end) }) : t('plan.active.line'), manage], manageUrl };
    case 'pending':
      return { name, pill: t('plan.pending.pill'), tone: 'warn', lines: [t('plan.pending.line')], manageUrl };
    case 'past_due':
      return { name, pill: t('plan.pastDue.pill'), tone: 'bad', lines: [t('plan.pastDue.line'), manage], manageUrl };
    case 'cancelled':
      return end && end > now
        ? { name, pill: t('plan.cancelled.pill'), tone: 'warn', lines: [t('plan.cancelled.until', { date: dateLabel(end) })], manageUrl }
        : { name, pill: t('plan.cancelled.pill'), tone: 'neutral', lines: [t('plan.cancelled.line')], manageUrl };
    case 'expired':
      return { name, pill: t('plan.expired.pill'), tone: 'neutral', lines: [end ? t('plan.expired.on', { date: dateLabel(end) }) : t('plan.expired.line')] };
  }
}

export type FillItem = { key: string; label: string; value: string; filled: boolean };
export const filledCount = (items: FillItem[]) => items.filter((i) => i.filled).length;

/** Review page: products, review languages, reply tone. */
export function reviewPageItems(b: { products: string[]; reviewLanguages: string[]; replyTone: string }, toneLabel: (v: string) => string, langLabel: (c: string) => string): FillItem[] {
  return [
    { key: 'products', label: t('account.fill.products'), value: b.products.join(', '), filled: b.products.length > 0 },
    { key: 'languages', label: t('account.fill.languages'), value: b.reviewLanguages.map(langLabel).join(', '), filled: b.reviewLanguages.length > 0 },
    { key: 'tone', label: t('account.replyTone'), value: b.replyTone ? toneLabel(b.replyTone) : '', filled: !!b.replyTone },
  ];
}

/** Google profile basics: the fields Google shows first and RevYne can edit. */
export function googleItems(p: { description: string; phone: string; website: string; hours: unknown[]; primaryCategory?: string | null }): FillItem[] {
  return [
    { key: 'description', label: t('account.fill.description'), value: p.description, filled: p.description.trim().length > 0 },
    { key: 'phone', label: t('google.contact.phone'), value: p.phone, filled: p.phone.trim().length > 0 },
    { key: 'website', label: t('google.contact.website'), value: p.website, filled: p.website.trim().length > 0 },
    { key: 'hours', label: t('google.hours.title'), value: p.hours.length ? t('account.fill.set') : '', filled: p.hours.length > 0 },
    { key: 'category', label: t('google.contact.category'), value: p.primaryCategory ?? '', filled: !!p.primaryCategory },
  ];
}

export const PLAY_PAYMENTS = 'https://play.google.com/store/account/orderhistory'; // not-an-icon

/** The "Billing history" card (SCREEN_BRIEF My plan): RevYne has no payment list of its own yet, so it says where the
 *  payments really are and never shows made-up amounts. */
export function billingHistory(sub: Subscription | null): { lines: string[]; url?: string; linkLabel?: string } {
  if (!sub || sub.plan === 'free') return { lines: [t('plan.bill.none')] };
  if (sub.provider === 'google_play') return { lines: [t('plan.bill.play')], url: PLAY_PAYMENTS, linkLabel: t('plan.bill.playLink') };
  return { lines: [t('plan.bill.support')] };
}
