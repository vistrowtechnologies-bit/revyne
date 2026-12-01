// Preferred posting time (SCREEN_BRIEF Preferences: "posting time slot picker"). It only chooses the time that "Schedule"
// starts with in Create Post; nothing is ever posted automatically. Pure, so it can be tested.
export type Slot = 'none' | 'morning' | 'afternoon' | 'evening';
export const SLOTS: { value: Slot; label: string; hour: number | null }[] = [
  { value: 'none', label: 'No preference', hour: null },
  { value: 'morning', label: 'Morning, around 10 am', hour: 10 },
  { value: 'afternoon', label: 'Afternoon, around 1 pm', hour: 13 },
  { value: 'evening', label: 'Evening, around 6 pm', hour: 18 },
];

export const normalizeSlot = (raw: unknown): Slot => (SLOTS.some((s) => s.value === raw) ? (raw as Slot) : 'none');

/** The next time at this slot's hour that is at least 15 minutes away (today, or tomorrow when it has passed); null for "no preference". */
export function nextSlotTime(slot: Slot, now: Date): Date | null {
  const hour = SLOTS.find((s) => s.value === slot)?.hour;
  if (hour == null) return null;
  const t = new Date(now.getFullYear(), now.getMonth(), now.getDate(), hour, 0, 0, 0);
  if (t.getTime() < now.getTime() + 15 * 60_000) t.setDate(t.getDate() + 1);
  return t;
}
