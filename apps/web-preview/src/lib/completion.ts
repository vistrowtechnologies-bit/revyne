// "Complete your profile" bar on Home (SCREEN_BRIEF Home item 8; Dhanda's 6-step progress, RevYne's own steps).
// Pure, so it can be tested. Steps come only from data RevYne already has; nothing is invented.
export type Step = { key: string; label: string; done: boolean; route: string; query?: string };

export type CompletionInput = {
  linked: boolean;
  profile?: { description: string; phone: string; website: string; hours: unknown[] } | null;
  products: number;
  /** Photos on the Google profile, or undefined while it is unknown (counted as done, so no false nudge). */
  photos?: number;
};

export const MIN_PHOTOS = 3;

export function completionSteps(i: CompletionInput): Step[] {
  const p = i.linked ? i.profile : null;
  return [
    { key: 'link', label: 'Link your Google profile', done: i.linked, route: 'google' },
    { key: 'description', label: 'Add a description', done: !!p && p.description.trim().length > 0, route: 'google' },
    { key: 'hours', label: 'Set your opening hours', done: !!p && p.hours.length > 0, route: 'google' },
    { key: 'contact', label: 'Add your phone and website', done: !!p && p.phone.trim().length > 0 && p.website.trim().length > 0, route: 'google' },
    { key: 'photos', label: `Add at least ${MIN_PHOTOS} photos`, done: i.photos === undefined ? i.linked : i.photos >= MIN_PHOTOS, route: 'photos' },
    { key: 'products', label: 'Add products to your review page', done: i.products > 0, route: 'account', query: 'section=preferences' },
  ];
}

export function progress(steps: Step[]) {
  const done = steps.filter((s) => s.done).length;
  return { done, total: steps.length, next: steps.find((s) => !s.done) ?? null, complete: done === steps.length };
}
