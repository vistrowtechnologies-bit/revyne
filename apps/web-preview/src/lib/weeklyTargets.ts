// The owner's weekly targets. Stored on the account (so phone and web match); this browser keeps a copy as the fallback
// while offline, before the account loads, or until the database change is applied. Shared by the to-do card, the strip and the sheet.
import { useEffect, useState } from 'react';
import { useBusiness } from '../store';
import { invalidate } from './query';
import { updateRhythm } from './api';
import { DEFAULT_TARGETS, normalizeTargets, type Targets } from './weekly';

const KEY = 'revyne.weeklyTargets';
const EVENT = 'revyne-weekly-targets';

function load(): Targets {
  try {
    return normalizeTargets(JSON.parse(localStorage.getItem(KEY) ?? 'null'));
  } catch {
    return DEFAULT_TARGETS;
  }
}

export function useTargets(): [Targets, (t: Targets) => void] {
  const b = useBusiness();
  const [local, setT] = useState<Targets>(load);
  const stored = b.weeklyTargets && Object.keys(b.weeklyTargets).length > 0 ? normalizeTargets(b.weeklyTargets) : null;
  const t = stored ?? local;
  useEffect(() => {
    const on = () => setT(load());
    window.addEventListener(EVENT, on);
    return () => window.removeEventListener(EVENT, on);
  }, []);
  const save = (next: Targets) => {
    const clean = normalizeTargets(next);
    try { localStorage.setItem(KEY, JSON.stringify(clean)); } catch { /* targets just last for this visit */ }
    setT(clean);
    window.dispatchEvent(new Event(EVENT));
    updateRhythm(b.id, { weeklyTargets: clean }).then(() => invalidate('business')).catch(() => { /* kept in this browser */ });
  };
  return [t, save];
}
