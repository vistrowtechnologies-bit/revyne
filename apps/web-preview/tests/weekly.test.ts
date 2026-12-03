// Run: node --experimental-strip-types --test tests/weekly.test.ts   (from apps/web-preview)
// The weekly to-do counts Monday 00:00 to Sunday, in local time (owner decision, 1 Dec 2026).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { DEFAULT_TARGETS, weekStartLocal, within, weeklyTasks } from '../src/lib/weekly.ts';

const L = (y: number, mo: number, d: number, h = 0, mi = 0) => new Date(y, mo - 1, d, h, mi); // local time
// 2026-11-30 is a Monday, 2026-12-06 is the Sunday after it.

test('the week starts on Monday 00:00 local time', () => {
  assert.deepEqual(weekStartLocal(L(2026, 12, 6, 23, 30)), L(2026, 11, 30)); // Sunday night
  assert.deepEqual(weekStartLocal(L(2026, 11, 30, 0, 0)), L(2026, 11, 30)); // Monday 00:00 exactly
  assert.deepEqual(weekStartLocal(L(2026, 11, 30, 0, 1)), L(2026, 11, 30)); // Monday 00:01
  assert.deepEqual(weekStartLocal(L(2026, 12, 3, 12)), L(2026, 11, 30)); // midweek
  assert.deepEqual(weekStartLocal(L(2026, 12, 7, 0, 0)), L(2026, 12, 7)); // the next Monday starts a new week
});

test('Sunday night: everything since Monday still counts', () => {
  const now = L(2026, 12, 6, 23, 50);
  assert.equal(within(L(2026, 11, 30, 0, 5), now), true); // almost 7 days ago, still this week
  assert.equal(within(L(2026, 11, 29, 23, 59), now), false); // last Sunday: last week
});

test('Monday morning: last week no longer counts (a rolling 7 days would still count it)', () => {
  const now = L(2026, 12, 7, 0, 10);
  assert.equal(within(L(2026, 12, 6, 23, 59), now), false); // 11 minutes ago, but Sunday = last week
  assert.equal(within(L(2026, 12, 7, 0, 0), now), true); // Monday 00:00 counts
  assert.equal(within(L(2026, 12, 7, 0, 9), now), true);
});

test('items slightly in the future (clock drift) count, far future does not', () => {
  const now = L(2026, 12, 2, 10, 0);
  assert.equal(within(L(2026, 12, 2, 10, 0, ), new Date(now.getTime() - 30_000)), true);
  assert.equal(within(L(2026, 12, 2, 11, 0), now), false);
});

const input = (now: Date, activity: { kind: string; at: Date }[]) => ({
  now, verified: true, reviewsWaiting: 0, requests: [] as Date[], activity, targets: DEFAULT_TARGETS,
});

test('the reply row counts replies from Monday only', () => {
  const sundayNight = L(2026, 12, 6, 23, 30);
  const monday = L(2026, 12, 7, 8, 0);
  const acts = [{ kind: 'reply_posted', at: sundayNight }, { kind: 'reply_posted', at: L(2026, 12, 4, 10) }];
  const onSunday = weeklyTasks(input(L(2026, 12, 6, 23, 45), acts)).find((x) => x.key === 'reply')!;
  assert.equal(onSunday.count, 2); // both are in the Monday to Sunday week
  const onMonday = weeklyTasks(input(monday, acts)).find((x) => x.key === 'reply')!;
  assert.equal(onMonday.count, 0); // new week: starts again at zero
});

test('review requests also follow the calendar week', () => {
  const reqs = [L(2026, 12, 6, 22, 0), L(2026, 12, 7, 0, 30)];
  const mondayMorning = weeklyTasks({ ...input(L(2026, 12, 7, 9, 0), []), requests: reqs }).find((x) => x.key === 'ask')!;
  assert.equal(mondayMorning.count, 1); // only the one sent after Monday 00:00
});

// ── Posts approved this week ───────────────────────────────────────────────────────────────────────────────────
import { postsApproved } from '../src/lib/weekly.ts';
const A = (kind: string, at: Date, detail: string | null = null) => ({ kind, at, detail });
const wed = L(2026, 12, 2, 12);

test('a post published straight away counts once', () => {
  assert.equal(postsApproved([A('post_created', L(2026, 12, 1, 9), 'STANDARD')], wed), 1);
});

test('a scheduled post counts once, even after the scheduler publishes it (no double count)', () => {
  const acts = [A('post_scheduled', L(2026, 12, 1, 9), 'STANDARD'), A('post_created', L(2026, 12, 2, 10), 'scheduled STANDARD')];
  assert.equal(postsApproved(acts, wed), 1);
});

test('a cancelled scheduled post does not count', () => {
  const acts = [A('post_scheduled', L(2026, 12, 1, 18), 'STANDARD'), A('post_schedule_cancelled', L(2026, 12, 1, 18, 5))];
  assert.equal(postsApproved(acts, wed), 0);
});

test('retrying a failed post does not count again, and the count never goes below 0', () => {
  const retry = [A('post_scheduled', L(2026, 12, 1, 9), 'STANDARD'), A('post_scheduled', L(2026, 12, 2, 9), null)];
  assert.equal(postsApproved(retry, wed), 1);
  assert.equal(postsApproved([A('post_schedule_cancelled', L(2026, 12, 2, 9))], wed), 0);
});

test('posts follow the calendar week and a loading log gives null', () => {
  assert.equal(postsApproved([A('post_created', L(2026, 11, 29, 20), 'STANDARD')], wed), 0); // last Sunday
  assert.equal(postsApproved(null, wed), null);
});

test('the post row in the to-do uses the rule', () => {
  const acts = [A('post_scheduled', L(2026, 12, 1, 18), 'STANDARD'), A('post_schedule_cancelled', L(2026, 12, 1, 18, 5))];
  const row = weeklyTasks({ ...input(wed, []), activity: acts }).find((x) => x.key === 'post')!;
  assert.equal(row.count, 0);
  assert.equal(row.done, false);
});
