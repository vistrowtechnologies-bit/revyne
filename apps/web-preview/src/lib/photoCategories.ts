// Photos page categories (build order: Posts and Photos, 27 Nov). Pure, so it can be tested.
// The list is what the backend accepts for uploads (_shared/post_edit.ts PHOTO_CATEGORIES); Google's
// food and drink, common areas and rooms categories are not offered (the backend rejects them and
// Google only allows some of them for some business types). "Other" shows anything else Google returns.
export type PhotoCategory = { api: string; label: string; target: number };

/** The target is Google's own tip for outside, inside, products, at work and team (at least 3, support.google.com/business/answer/6123536); cover and logo are 1 each (one photo each, RevYne's choice). */
export const CATEGORIES: PhotoCategory[] = [
  { api: 'COVER', label: 'Cover', target: 1 },
  { api: 'LOGO', label: 'Logo', target: 1 },
  { api: 'EXTERIOR', label: 'Outside', target: 3 },
  { api: 'INTERIOR', label: 'Inside', target: 3 },
  { api: 'PRODUCT', label: 'Products', target: 3 },
  { api: 'AT_WORK', label: 'At work', target: 3 },
  { api: 'TEAMS', label: 'Team', target: 3 },
];
export const OTHER = 'OTHER';
const KNOWN = new Set(CATEGORIES.map((c) => c.api));

/** Which chip a photo belongs under: its category, or Other (ADDITIONAL, none, unknown). Google returns an owner's
 *  real logo as PROFILE (seen on a real account by the Android session), so PROFILE counts as Logo. */
export const categoryOf = (category?: string | null) => {
  if (category === 'PROFILE') return 'LOGO';
  return category && KNOWN.has(category) ? category : OTHER;
};

export function groupByCategory<T extends { category?: string | null }>(photos: T[]): Record<string, T[]> {
  const out: Record<string, T[]> = { [OTHER]: [] };
  for (const c of CATEGORIES) out[c.api] = [];
  for (const p of photos) out[categoryOf(p.category)].push(p);
  return out;
}

/** Always "x of N"; the chip adds a tick once the target is met (same rule as Android). */
export const progressLabel = (count: number, target: number) => `${count} of ${target}`;
export const targetMet = (count: number, target: number) => count >= target;
