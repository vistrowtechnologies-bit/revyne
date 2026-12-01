// "Complete your profile" (FEATURE_PLAN A18; Dhanda's 07_complete_profile, RevYne's own steps).
// Pure, so it can be tested. Every step is read from real data; nothing is invented.
export type StepFix = { route: string; query?: string; editor?: 'description' | 'hours' | 'phone' | 'website' };
export type ProfileStep = { key: string; label: string; done: boolean; fix: StepFix };

export type ProfileStepsInput = {
  linked: boolean;
  profile?: { description: string; phone: string; website: string; hours: unknown[] } | null;
  /** Photos on the Google profile, or undefined while unknown (counted as done, so no false nudge). */
  photos?: number;
  /** Posts published on Google plus posts scheduled, or undefined while unknown. */
  posts?: number;
};

/** The first tier the Google Score rewards (3 photos); see backend _shared/google_score.ts. */
export const MIN_PHOTOS = 3;

export function profileSteps(i: ProfileStepsInput) {
  const p = i.linked ? i.profile : null;
  const link: StepFix = { route: 'google' };
  const steps: ProfileStep[] = [
    { key: 'description', label: 'Add a description', done: !!p && p.description.trim().length > 0, fix: i.linked ? { route: 'google', editor: 'description' } : link },
    { key: 'hours', label: 'Add opening hours', done: !!p && p.hours.length > 0, fix: i.linked ? { route: 'google', editor: 'hours' } : link },
    { key: 'photos', label: `Add ${MIN_PHOTOS} photos`, done: i.linked && (i.photos === undefined || i.photos >= MIN_PHOTOS), fix: i.linked ? { route: 'photos' } : link },
    { key: 'phone', label: 'Add your phone number', done: !!p && p.phone.trim().length > 0, fix: i.linked ? { route: 'google', editor: 'phone' } : link },
    { key: 'website', label: 'Add your website', done: !!p && p.website.trim().length > 0, fix: i.linked ? { route: 'google', editor: 'website' } : link },
    { key: 'post', label: 'Make your first post', done: i.linked && (i.posts === undefined || i.posts >= 1), fix: i.linked ? { route: 'posts' } : link },
  ];
  const done = steps.filter((s) => s.done).length;
  return { steps, done, total: steps.length, next: steps.find((s) => !s.done) ?? null };
}
