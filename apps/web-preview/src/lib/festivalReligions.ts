// Which religions' festivals the owner wants greeting drafts for. All off until the owner picks.
// Stored on the account (businesses.festival_religions); this browser keeps a copy as the fallback
// until the database change is applied, like weeklyTargets.
import { useEffect, useState } from 'react';
import { useBusiness } from '../store';
import { invalidate } from './query';
import { updateFestivalReligions } from './api';

export const RELIGIONS: [string, string][] = [
  ['hindu', 'Hindu'], ['muslim', 'Muslim'], ['christian', 'Christian'], ['sikh', 'Sikh'], ['jain', 'Jain'], ['buddhist', 'Buddhist'],
];
const KEYS = RELIGIONS.map(([k]) => k);
const KEY = 'revyne.festivalReligions';
const EVENT = 'revyne-festival-religions';

export function normalizeReligions(v: unknown): string[] {
  return Array.isArray(v) ? KEYS.filter((k) => v.includes(k)) : [];
}

function load(): string[] {
  try {
    return normalizeReligions(JSON.parse(localStorage.getItem(KEY) ?? 'null'));
  } catch {
    return [];
  }
}

export function useFestivalReligions(): [string[], (r: string[]) => void] {
  const b = useBusiness();
  const [local, setLocal] = useState<string[]>(load);
  // The account wins once the column exists and has a choice; otherwise this browser's copy.
  const t = b.festivalReligions?.length > 0 ? b.festivalReligions : local;
  useEffect(() => {
    const on = () => setLocal(load());
    window.addEventListener(EVENT, on);
    return () => window.removeEventListener(EVENT, on);
  }, []);
  const save = (next: string[]) => {
    const clean = normalizeReligions(next);
    try { localStorage.setItem(KEY, JSON.stringify(clean)); } catch { /* the choice just lasts for this visit */ }
    setLocal(clean);
    window.dispatchEvent(new Event(EVENT));
    updateFestivalReligions(b.id, clean).then(() => invalidate('business')).catch(() => { /* kept in this browser */ });
  };
  return [t, save];
}
