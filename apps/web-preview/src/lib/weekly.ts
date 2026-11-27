// "This week" checklist (D2). Pure: built only from data the Home screen
// already loads (dashboard numbers, RevYne's activity log, Google reviews), so
// it adds no Google API calls. Every task is something the owner does and
// approves; nothing here posts anything. No targets are invented: a task is
// done when its real number says so.

export type WeeklyInput = {
  now: Date;
  verified: boolean; // Google Business Profile linked
  reviewsWaiting: number | null; // Google reviews without a reply; null = not loaded
  unreadMessages: number; // private messages from the review page
  visits7d: number; // review-page visits in the last 7 days
  activity: { kind: string; at: Date }[] | null; // RevYne's activity log; null = not loaded
};

export type WeeklyTask = {
  key: 'reviews' | 'post' | 'photo' | 'messages' | 'ask' | 'connect';
  icon: string;
  title: string;
  detail: string;
  done: boolean | null; // null = still loading
  action: { label: string; route: string; query?: string };
};

const WEEK_MS = 7 * 86_400_000;

function didRecently(activity: WeeklyInput['activity'], kinds: string[], now: Date): boolean | null {
  if (!activity) return null;
  return activity.some((a) => kinds.includes(a.kind) && now.getTime() - a.at.getTime() <= WEEK_MS);
}

export function weeklyTasks(i: WeeklyInput): WeeklyTask[] {
  const tasks: WeeklyTask[] = [];
  if (i.verified) {
    const w = i.reviewsWaiting;
    tasks.push({
      key: 'reviews',
      icon: 'rate_review',
      title: 'Reply to Google reviews',
      detail: w == null ? 'Checking your reviews…' : w === 0 ? 'Every loaded review has a reply' : `${w} waiting for your reply`,
      done: w == null ? null : w === 0,
      action: { label: 'Reply', route: 'reviews', query: 'tab=google' },
    });
    const posted = didRecently(i.activity, ['post_created', 'post_scheduled'], i.now);
    tasks.push({
      key: 'post',
      icon: 'campaign',
      title: 'Post on Google',
      detail: posted ? 'Posted or scheduled in the last 7 days' : 'No post in the last 7 days',
      done: posted,
      action: { label: 'Create', route: 'new-post' },
    });
    const photo = didRecently(i.activity, ['photo_added'], i.now);
    tasks.push({
      key: 'photo',
      icon: 'add_a_photo',
      title: 'Add a photo',
      detail: photo ? 'Added in the last 7 days' : 'No new photo in the last 7 days',
      done: photo,
      action: { label: 'Add', route: 'google' },
    });
  } else {
    tasks.push({
      key: 'connect',
      icon: 'link',
      title: 'Connect your Google profile',
      detail: 'Needed to read reviews, post and add photos',
      done: false,
      action: { label: 'Connect', route: 'google' },
    });
  }
  tasks.push({
    key: 'messages',
    icon: 'forum',
    title: 'Answer private messages',
    detail: i.unreadMessages === 0 ? 'No unread messages' : `${i.unreadMessages} unread`,
    done: i.unreadMessages === 0,
    action: { label: 'Open', route: 'reviews', query: 'tab=private' },
  });
  tasks.push({
    key: 'ask',
    icon: 'qr_code_2',
    title: 'Ask customers for reviews',
    detail: i.visits7d > 0 ? `${i.visits7d} review-page visit${i.visits7d === 1 ? '' : 's'} in the last 7 days` : 'No review-page visits in the last 7 days',
    done: i.visits7d > 0,
    action: { label: 'Share', route: 'get-reviews' },
  });
  return tasks;
}

/** Done count over tasks whose state is known. */
export function weeklyProgress(tasks: WeeklyTask[]) {
  const known = tasks.filter((t) => t.done !== null);
  return { done: known.filter((t) => t.done).length, total: tasks.length, loading: known.length < tasks.length };
}
