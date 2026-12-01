// Account page logic (build order step 6). Pure, so it can be tested.
// Plan: read from RevYne's own subscriptions table row (client read-only; written only by the
// billing backend, which does not exist yet). Nothing here invents prices or refund terms.
// Fill counters: what the owner has set, counted from real data only.

export type SubStatus = 'active' | 'pending' | 'past_due' | 'cancelled' | 'expired';
export type Subscription = { plan: string; status: SubStatus; periodEnd: Date | null; provider: 'google_play' | 'razorpay' | null };
export type PlanView = { name: string; pill: string; tone: 'ok' | 'warn' | 'bad' | 'neutral'; lines: string[]; manageUrl?: string };

export const PLAY_SUBSCRIPTIONS = 'https://play.google.com/store/account/subscriptions'; // not-an-icon

const dateLabel = (d: Date) => d.toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' });
const titleCase = (s: string) => s.replace(/[_-]+/g, ' ').replace(/\b\w/g, (c) => c.toUpperCase());

export function planView(sub: Subscription | null, now: Date): PlanView {
  if (!sub || sub.plan === 'free') {
    return { name: 'Free plan', pill: 'Free', tone: 'neutral', lines: ['No payment method is on file and nothing is charged.'] };
  }
  const name = `${titleCase(sub.plan)} plan`;
  const end = sub.periodEnd;
  const manageUrl = sub.provider === 'google_play' ? PLAY_SUBSCRIPTIONS : undefined;
  const manage = sub.provider === 'google_play' ? 'Manage or cancel it in Google Play.' : 'To cancel, contact support.';
  switch (sub.status) {
    case 'active':
      return { name, pill: 'Active', tone: 'ok', lines: [end ? `Next billing date: ${dateLabel(end)}.` : 'Your plan is active.', manage], manageUrl };
    case 'pending':
      return { name, pill: 'Confirming', tone: 'warn', lines: ['Your payment is being confirmed. This usually takes a few minutes.'], manageUrl };
    case 'past_due':
      return { name, pill: 'Payment failed', tone: 'bad', lines: ['The last payment did not go through. Update your payment method to keep your plan.', manage], manageUrl };
    case 'cancelled':
      return end && end > now
        ? { name, pill: 'Cancelled', tone: 'warn', lines: [`Cancelled. You keep your plan until ${dateLabel(end)}.`], manageUrl }
        : { name, pill: 'Cancelled', tone: 'neutral', lines: ['This plan was cancelled.'], manageUrl };
    case 'expired':
      return { name, pill: 'Ended', tone: 'neutral', lines: [end ? `Ended on ${dateLabel(end)}.` : 'This plan has ended.'] };
  }
}

export type FillItem = { key: string; label: string; value: string; filled: boolean };
export const filledCount = (items: FillItem[]) => items.filter((i) => i.filled).length;

/** Review page: products, review languages, reply tone. */
export function reviewPageItems(b: { products: string[]; reviewLanguages: string[]; replyTone: string }, toneLabel: (v: string) => string, langLabel: (c: string) => string): FillItem[] {
  return [
    { key: 'products', label: 'Products or services', value: b.products.join(', '), filled: b.products.length > 0 },
    { key: 'languages', label: 'Review languages', value: b.reviewLanguages.map(langLabel).join(', '), filled: b.reviewLanguages.length > 0 },
    { key: 'tone', label: 'Reply tone', value: b.replyTone ? toneLabel(b.replyTone) : '', filled: !!b.replyTone },
  ];
}

/** Google profile basics: the fields Google shows first and RevYne can edit. */
export function googleItems(p: { description: string; phone: string; website: string; hours: unknown[]; primaryCategory?: string | null }): FillItem[] {
  return [
    { key: 'description', label: 'Description', value: p.description, filled: p.description.trim().length > 0 },
    { key: 'phone', label: 'Phone', value: p.phone, filled: p.phone.trim().length > 0 },
    { key: 'website', label: 'Website', value: p.website, filled: p.website.trim().length > 0 },
    { key: 'hours', label: 'Opening hours', value: p.hours.length ? 'Set' : '', filled: p.hours.length > 0 },
    { key: 'category', label: 'Category', value: p.primaryCategory ?? '', filled: !!p.primaryCategory },
  ];
}

export const PLAY_PAYMENTS = 'https://play.google.com/store/account/orderhistory'; // not-an-icon

/** The "Billing history" card (SCREEN_BRIEF My plan): RevYne has no payment list of its own yet, so it says where the
 *  payments really are and never shows made-up amounts. */
export function billingHistory(sub: Subscription | null): { lines: string[]; url?: string; linkLabel?: string } {
  if (!sub || sub.plan === 'free') return { lines: ['No payments yet. Nothing has been charged.'] };
  if (sub.provider === 'google_play') return { lines: ['Your payments and receipts are in Google Play.'], url: PLAY_PAYMENTS, linkLabel: 'Open payments in Google Play' };
  return { lines: ['To see your payments or get a receipt, contact support.'] };
}
