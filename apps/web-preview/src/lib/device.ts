/** True on a real phone (not a narrow desktop window). Phones get the "use the app" page; the web app is desktop only. */
export function isPhoneDevice(): boolean {
  if (typeof navigator === 'undefined') return false;
  const ua = navigator.userAgent || '';
  // Phone browsers say so: Android + Mobile, iPhone, iPod, Windows Phone. Android tablets omit "Mobile"; iPads say Macintosh.
  if (/Android.*Mobile|iPhone|iPod|Windows Phone/i.test(ua)) return true;
  // A touch-only device with a small screen that hides its user agent (e.g. "desktop site" turned off in odd browsers).
  const small = typeof screen !== 'undefined' && Math.min(screen.width, screen.height) < 600;
  return navigator.maxTouchPoints > 0 && window.matchMedia('(pointer: coarse)').matches && small;
}
