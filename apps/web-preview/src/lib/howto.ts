// How-to videos per screen (A26). Keyed by route name. EMPTY on purpose: no video exists yet.
// Adding an entry makes the floating "How to use this page" button appear on that screen.
export type HowTo = { url: string; title: string };

export const HOWTO_VIDEOS: Record<string, HowTo> = {};

export const HOWTO_STORE = 'revyne.howto.dismissed';

/** The video for a route, or null when there is none or the owner chose "Don't show again" for it. */
export function howtoFor(route: string, config: Record<string, HowTo>, dismissed: readonly string[]): HowTo | null {
  if (!Object.prototype.hasOwnProperty.call(config, route)) return null;
  const v = config[route];
  if (!v || typeof v.url !== 'string' || v.url.trim() === '') return null;
  if (dismissed.includes(route)) return null;
  return v;
}

export function readDismissed(): string[] {
  try {
    const v = JSON.parse(localStorage.getItem(HOWTO_STORE) ?? '[]');
    return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
  } catch { return []; }
}

export function writeDismissed(list: string[]) {
  try { localStorage.setItem(HOWTO_STORE, JSON.stringify(list)); } catch { /* private mode: hides for this visit only */ }
}
