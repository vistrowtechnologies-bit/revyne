// Weekly to-do (SCREEN_BRIEF Home item 3): the brief's four rows, each with a progress bar and a target the owner can
// change: reply to reviews, ask for reviews, add a photo, approve this week's post. Pure, so it can be tested.
// Built only from data Home already loads (RevYne's activity log, its review request log, Google reviews), so it adds
// no Google calls. Every task is something the owner does and approves; nothing here posts anything.

import { t, tn } from '../i18n';

export type Targets = { reply: number; ask: number; photo: number; post: number };
/** Starting targets (a small, calm number each); the owner changes them in the sheet. */
export const DEFAULT_TARGETS: Targets = { reply: 3, ask: 5, photo: 1, post: 1 };
export const TARGET_MIN = 1;
export const TARGET_MAX = 50;

/** Reads stored targets safely: anything missing or odd falls back to the default, numbers are clamped. */
export function normalizeTargets(raw: unknown): Targets {
  const r = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  const one = (k: keyof Targets) => {
    const n = Math.round(Number(r[k]));
    return Number.isFinite(n) ? Math.min(TARGET_MAX, Math.max(TARGET_MIN, n)) : DEFAULT_TARGETS[k];
  };
  return { reply: one('reply'), ask: one('ask'), photo: one('photo'), post: one('post') };
}

export type WeeklyInput = {
  now: Date;
  verified: boolean; // Google Business Profile linked
  reviewsWaiting: number | null; // Google reviews without a reply; null = not loaded
  requests: Date[] | null; // when review requests were sent (RevYne's log); null = not loaded
  activity: { kind: string; at: Date; detail?: string | null }[] | null; // RevYne's activity log; null = not loaded
  targets: Targets;
};

export type WeeklyTask = {
  key: 'reply' | 'ask' | 'photo' | 'post' | 'connect';
  icon: string;
  title: string;
  detail: string;
  count: number | null; // done this week; null = still loading
  target: number;
  done: boolean | null; // null = still loading
  action: { label: string; route: string; query?: string };
};

/** Monday 00:00 (local time) of the week that contains `now`. The week runs Monday to Sunday. */
export function weekStartLocal(now: Date): Date {
  const d = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  d.setDate(d.getDate() - ((d.getDay() + 6) % 7));
  return d;
}
/** Done this week = from Monday 00:00 local time up to now (a minute of clock slack for just-created items). */
export const within = (d: Date, now: Date) => d.getTime() >= weekStartLocal(now).getTime() && d.getTime() <= now.getTime() + 60_000;
const countKinds = (activity: WeeklyInput['activity'], kinds: string[], now: Date): number | null =>
  activity ? activity.filter((a) => kinds.includes(a.kind) && within(a.at, now)).length : null;


/**
 * Posts approved this week, from the activity log (one rule, shared with Android):
 *   post_created without a "scheduled ..." detail   a post published straight away
 * + post_scheduled with a detail                      a post scheduled this week (the detail is its type)
 * - post_schedule_cancelled                           a scheduled post the owner cancelled
 * Not counted: post_created with detail "scheduled <type>" (the scheduler publishing a post that was already
 * counted when it was scheduled) and post_scheduled without a detail (a failed post being retried).
 * Never below 0. A post scheduled in an earlier week and cancelled this week can lower this week's count; rare.
 */
export function postsApproved(activity: WeeklyInput['activity'], now: Date): number | null {
  if (!activity) return null;
  const inWeek = activity.filter((a) => within(a.at, now));
  const published = inWeek.filter((a) => a.kind === 'post_created' && !(a.detail ?? '').startsWith('scheduled')).length;
  const scheduled = inWeek.filter((a) => a.kind === 'post_scheduled' && !!a.detail).length;
  const cancelled = inWeek.filter((a) => a.kind === 'post_schedule_cancelled').length;
  return Math.max(0, published + scheduled - cancelled);
}

export function weeklyTasks(i: WeeklyInput): WeeklyTask[] {
  const tasks: WeeklyTask[] = [];
  if (i.verified) {
    const w = i.reviewsWaiting;
    const replies = countKinds(i.activity, ['reply_posted'], i.now);
    const tg = i.targets.reply;
    tasks.push({
      key: 'reply',
      icon: 'rate_review',
      title: t('week.reply.title'),
      detail:
        replies == null || w == null
          ? t('week.reply.checking')
          : w === 0
            ? t('week.reply.none')
            : tn('week.reply.progress', tg, { done: replies, target: tg, waiting: w }),
      count: replies,
      target: tg,
      // Nothing waiting counts as done: there is nobody left to answer.
      done: replies == null || w == null ? null : w === 0 || replies >= tg,
      action: { label: t('week.reply.action'), route: 'reviews', query: 'tab=google' },
    });
  } else {
    tasks.push({
      key: 'connect',
      icon: 'link',
      title: t('week.connect.title'),
      detail: t('week.connect.detail'),
      count: 0,
      target: 1,
      done: false,
      action: { label: t('week.connect.action'), route: 'google' },
    });
  }
  const asked = i.requests ? i.requests.filter((d) => within(d, i.now)).length : null;
  tasks.push({
    key: 'ask',
    icon: 'qr_code_2',
    title: t('week.ask.title'),
    detail: asked == null ? t('week.ask.checking') : tn('week.ask.progress', i.targets.ask, { done: asked, target: i.targets.ask }),
    count: asked,
    target: i.targets.ask,
    done: asked == null ? null : asked >= i.targets.ask,
    action: { label: t('week.ask.action'), route: 'get-reviews' },
  });
  if (i.verified) {
    const photos = countKinds(i.activity, ['photo_added'], i.now);
    tasks.push({
      key: 'photo',
      icon: 'add_a_photo',
      title: t('week.photo.title'),
      detail: photos == null ? t('common.checking') : tn('week.photo.progress', i.targets.photo, { done: photos, target: i.targets.photo }),
      count: photos,
      target: i.targets.photo,
      done: photos == null ? null : photos >= i.targets.photo,
      action: { label: t('week.photo.action'), route: 'photos' },
    });
    const posts = postsApproved(i.activity, i.now);
    tasks.push({
      key: 'post',
      icon: 'campaign',
      title: t('week.post.title'),
      detail: posts == null ? t('common.checking') : tn('week.post.progress', i.targets.post, { done: posts, target: i.targets.post }),
      count: posts,
      target: i.targets.post,
      done: posts == null ? null : posts >= i.targets.post,
      action: { label: t('week.post.action'), route: 'posts' },
    });
  }
  return tasks;
}

/** Done count over tasks whose state is known. */
export function weeklyProgress(tasks: WeeklyTask[]) {
  const known = tasks.filter((t) => t.done !== null);
  return { done: known.filter((t) => t.done).length, total: tasks.length, loading: known.length < tasks.length };
}
