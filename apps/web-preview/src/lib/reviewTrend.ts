// Reviews per week (build order step 3). Pure: counts the Google reviews the app has
// already loaded. Google returns reviews newest first, 50 per page, so when more pages
// exist the oldest loaded review marks how far back the count is complete; weeks before
// that are left out rather than shown as zero.

export type WeekCount = { start: Date; count: number };

/** Monday 00:00 (local time) of the week containing d. */
export function weekStartOf(d: Date): Date {
  const x = new Date(d.getFullYear(), d.getMonth(), d.getDate());
  const offset = (x.getDay() + 6) % 7; // Monday = 0
  x.setDate(x.getDate() - offset);
  return x;
}

export function reviewsPerWeek(createdAt: Date[], now: Date, weeks = 8, morePages = false): WeekCount[] {
  const thisWeek = weekStartOf(now);
  let first = new Date(thisWeek);
  first.setDate(first.getDate() - 7 * (weeks - 1));
  if (morePages && createdAt.length) {
    // Only weeks fully inside the loaded range are complete.
    const oldest = new Date(Math.min(...createdAt.map((d) => d.getTime())));
    const firstFull = weekStartOf(oldest);
    if (firstFull.getTime() !== oldest.getTime()) firstFull.setDate(firstFull.getDate() + 7);
    if (firstFull > first) first = firstFull;
  }
  const out: WeekCount[] = [];
  for (let w = new Date(first); w <= thisWeek; w.setDate(w.getDate() + 7)) out.push({ start: new Date(w), count: 0 });
  for (const d of createdAt) {
    const ws = weekStartOf(d).getTime();
    const slot = out.find((x) => x.start.getTime() === ws);
    if (slot) slot.count++;
  }
  return out;
}
