// Weekly to-do (SCREEN_BRIEF Home item 3): the brief's four rows, each with a progress bar and a target the owner can
// change: reply to reviews, ask for reviews, add a photo, approve this week's post. Pure, so it can be tested.
// Built only from data Home already loads (RevYne's activity log, its review request log, Google reviews), so it adds
// no Google calls. Every task is something the owner does and approves; nothing here posts anything.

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
  activity: { kind: string; at: Date }[] | null; // RevYne's activity log; null = not loaded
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

const WEEK_MS = 7 * 86_400_000;
const within = (d: Date, now: Date) => now.getTime() - d.getTime() <= WEEK_MS && d.getTime() <= now.getTime() + 60_000;
const countKinds = (activity: WeeklyInput['activity'], kinds: string[], now: Date): number | null =>
  activity ? activity.filter((a) => kinds.includes(a.kind) && within(a.at, now)).length : null;
const plural = (n: number, one: string, many: string) => (n === 1 ? one : many);

export function weeklyTasks(i: WeeklyInput): WeeklyTask[] {
  const tasks: WeeklyTask[] = [];
  if (i.verified) {
    const w = i.reviewsWaiting;
    const replies = countKinds(i.activity, ['reply_posted'], i.now);
    const t = i.targets.reply;
    tasks.push({
      key: 'reply',
      icon: 'rate_review',
      title: 'Reply to reviews',
      detail:
        replies == null || w == null
          ? 'Checking your reviews…'
          : w === 0
            ? 'No reviews are waiting for a reply'
            : `${replies} of ${t} ${plural(t, 'reply', 'replies')} · ${w} waiting`,
      count: replies,
      target: t,
      // Nothing waiting counts as done: there is nobody left to answer.
      done: replies == null || w == null ? null : w === 0 || replies >= t,
      action: { label: 'Reply', route: 'reviews', query: 'tab=google' },
    });
  } else {
    tasks.push({
      key: 'connect',
      icon: 'link',
      title: 'Connect your Google profile',
      detail: 'Needed to read reviews, post and add photos',
      count: 0,
      target: 1,
      done: false,
      action: { label: 'Connect', route: 'google' },
    });
  }
  const asked = i.requests ? i.requests.filter((d) => within(d, i.now)).length : null;
  tasks.push({
    key: 'ask',
    icon: 'qr_code_2',
    title: 'Ask customers for reviews',
    detail: asked == null ? 'Checking your requests…' : `${asked} of ${i.targets.ask} ${plural(i.targets.ask, 'request', 'requests')} sent this week`,
    count: asked,
    target: i.targets.ask,
    done: asked == null ? null : asked >= i.targets.ask,
    action: { label: 'Ask', route: 'get-reviews' },
  });
  if (i.verified) {
    const photos = countKinds(i.activity, ['photo_added'], i.now);
    tasks.push({
      key: 'photo',
      icon: 'add_a_photo',
      title: 'Add a photo',
      detail: photos == null ? 'Checking…' : `${photos} of ${i.targets.photo} ${plural(i.targets.photo, 'photo', 'photos')} added this week`,
      count: photos,
      target: i.targets.photo,
      done: photos == null ? null : photos >= i.targets.photo,
      action: { label: 'Add', route: 'photos' },
    });
    const posts = countKinds(i.activity, ['post_created', 'post_scheduled'], i.now);
    tasks.push({
      key: 'post',
      icon: 'campaign',
      title: "Approve this week's post",
      detail: posts == null ? 'Checking…' : `${posts} of ${i.targets.post} ${plural(i.targets.post, 'post', 'posts')} approved this week`,
      count: posts,
      target: i.targets.post,
      done: posts == null ? null : posts >= i.targets.post,
      action: { label: 'Review', route: 'posts' },
    });
  }
  return tasks;
}

/** Done count over tasks whose state is known. */
export function weeklyProgress(tasks: WeeklyTask[]) {
  const known = tasks.filter((t) => t.done !== null);
  return { done: known.filter((t) => t.done).length, total: tasks.length, loading: known.length < tasks.length };
}
