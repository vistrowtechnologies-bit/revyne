// useMedia('(min-width: 1100px)') — true while the media query matches.
import { useEffect, useState } from 'react';

export function useMedia(query: string): boolean {
  const get = () => typeof window !== 'undefined' && !!window.matchMedia?.(query).matches;
  const [match, setMatch] = useState(get);
  useEffect(() => {
    const mq = window.matchMedia?.(query);
    if (!mq) return;
    const on = () => setMatch(mq.matches);
    on();
    mq.addEventListener('change', on);
    return () => mq.removeEventListener('change', on);
  }, [query]);
  return match;
}

/** Wide enough for list + detail side by side (sidebar 264 px + two panes). */
export const SPLIT_QUERY = '(min-width: 1100px)';

/** Desktop shell: sidebar instead of the bottom bar (matches styles.css). */
export const DESKTOP_QUERY = '(min-width: 900px)';
