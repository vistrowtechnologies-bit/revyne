// The owner's posting-time slot. Stored on the account; this browser keeps a copy as the fallback.
import { useEffect, useState } from 'react';
import { useBusiness } from '../store';
import { invalidate } from './query';
import { updateRhythm } from './api';
import { normalizeSlot, type Slot } from './postingTime';

const KEY = 'revyne.postingTime';
const EVENT = 'revyne-posting-time';
const load = (): Slot => {
  try { return normalizeSlot(localStorage.getItem(KEY)); } catch { return 'none'; }
};

export function usePostingTime(): [Slot, (s: Slot) => void] {
  const b = useBusiness();
  const [local, setSlot] = useState<Slot>(load);
  const slot = b.postingTime ? normalizeSlot(b.postingTime) : local;
  useEffect(() => {
    const on = () => setSlot(load());
    window.addEventListener(EVENT, on);
    return () => window.removeEventListener(EVENT, on);
  }, []);
  const save = (next: Slot) => {
    try { localStorage.setItem(KEY, next); } catch { /* lasts for this visit only */ }
    setSlot(next);
    window.dispatchEvent(new Event(EVENT));
    updateRhythm(b.id, { postingTime: next }).then(() => invalidate('business')).catch(() => { /* kept in this browser */ });
  };
  return [slot, save];
}
