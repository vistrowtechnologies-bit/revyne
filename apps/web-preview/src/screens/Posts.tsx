// Posts page (navigation change and "Build Posts and Photos", 27 Nov): ideas, scheduled posts, posts on
// Google and posts that did not go out. Creating a post opens Create Post, where the owner edits and
// confirms every post. Nothing here posts by itself and there is no countdown.
import { useState } from 'react';
import '../components/kit/kit.css';
import '../styles.google.css';
import { DateFilter, FilterChips, PageHead } from '../components/kit';
import WeeklyIdea from '../components/WeeklyIdea';
import { useBusiness, usePosts, useScheduled, useStore, useSuggestion } from '../store';
import { invalidate, useQuery } from '../lib/query';
import * as api from '../lib/api';
import { count, shortDate, whenLabel } from '../lib/format';
import { googleStatus, IDEA_CHIPS, inRange, RANGES, scheduledStatus, type IdeaStatus, type Range, type Tone } from '../lib/postsFilter';
import { Card, ConfirmDialog, EmptyState, Gap, GradientButton, Icon, IconTile, Sheet, StatusPill, useToast } from '../ui';
import { CardLoading } from '../widgets';

type Tab = 'ideas' | 'scheduled' | 'posted' | 'not_posted';
const TONE: Record<Tone, string> = { amber: 'var(--amber-ink)', green: 'var(--success)', red: 'var(--danger)' };

/** One post in a list: thumbnail left, caption right, a coloured status line under it. */
function PostRow({ thumb, title, text, status, line, onOpen }: { thumb?: string | null; title?: string | null; text: string; status: Tone; line: string; onOpen: () => void }) {
  const [ok, setOk] = useState(true);
  return (
    <Card pad={12} className="post-row" onClick={onOpen}>
      <div className="post-thumb">
        {thumb && ok ? <img src={thumb} alt="" onError={() => setOk(false)} /> : <IconTile icon="campaign" size={44} />}
      </div>
      <div className="post-body">
        {title && <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{title}</div>}
        <div className="clamp" style={{ WebkitLineClamp: 3, fontSize: 'var(--fs-body)', lineHeight: 1.45 }}>{text}</div>
        <div className="post-status" style={{ color: TONE[status] }}>{line}</div>
      </div>
    </Card>
  );
}

type Item =
  | { kind: 'google'; post: api.GbpPost }
  | { kind: 'scheduled'; post: api.ScheduledPost };

export default function PostsScreen() {
  const s = useStore();
  const b = useBusiness();
  const posts = usePosts();
  const sched = useScheduled();
  const idea = useSuggestion();
  const asked = s.query.get('tab');
  const [tab, setTab] = useState<Tab>(asked === 'scheduled' || asked === 'posted' || asked === 'not_posted' ? asked : 'ideas');
  const [ideaChip, setIdeaChip] = useState<IdeaStatus>('new');
  const [range, setRange] = useState<Range>('all');
  const [open, setOpen] = useState<Item | null>(null);
  const now = new Date();

  const scheduled = (sched.data ?? []).filter((x) => scheduledStatus(x.status).bucket === 'scheduled');
  const failed = (sched.data ?? []).filter((x) => scheduledStatus(x.status).bucket === 'not_posted');
  const posted = (posts.data ?? []).filter((p) => googleStatus(p.state).bucket === 'posted');
  const rejected = (posts.data ?? []).filter((p) => googleStatus(p.state).bucket === 'not_posted');
  const postedShown = posted.filter((p) => inRange(p.createdAt, range, now));
  const notPostedCount = failed.length + rejected.length;

  const create = <button className="btn-primary" onClick={() => s.go('new-post')}><Icon name="edit_note" />Create post</button>;
  const tabs: { value: Tab; label: string }[] = [
    { value: 'ideas', label: 'Ideas' },
    { value: 'scheduled', label: scheduled.length ? `Scheduled ${scheduled.length}` : 'Scheduled' },
    { value: 'posted', label: 'Posted' },
    { value: 'not_posted', label: notPostedCount ? `Not posted ${notPostedCount}` : 'Not posted' },
  ];

  return (
    <div className="page posts-page">
      <PageHead
        title="Posts"
        subtitle={<div className="muted" style={{ fontSize: 'var(--fs-card-title)', marginTop: 6 }}>Updates on your Google profile. Nothing is posted until you confirm it.</div>}
        action={b.isVerified ? create : undefined}
      />
      <Gap h={20} />
      {!b.isVerified ? (
        <>
          <EmptyState icon="campaign" title="Link your Google profile to post" body="Posts appear on your Google Business Profile, so RevYne needs it linked first." />
          <Gap h={12} />
          <GradientButton label="Link Google profile" icon="link" onClick={() => s.go('google')} />
        </>
      ) : (
        <>
          <div className="post-chips"><FilterChips label="Posts" options={tabs} value={tab} onChange={setTab} /></div>
          <Gap h={16} />

          {tab === 'ideas' && (
            <>
              <div className="post-chips"><FilterChips label="Idea status" options={IDEA_CHIPS.map((c) => (c.value === 'new' && idea.data ? { ...c, label: 'Pending 1' } : c))} value={ideaChip} onChange={setIdeaChip} /></div>
              <Gap h={16} />
              {ideaChip === 'new' ? (
                idea.data === null ? (
                  <EmptyState icon="auto_awesome" title="No idea waiting" body="A new post idea arrives each week. Or write your own with Create post." />
                ) : (
                  <WeeklyIdea />
                )
              ) : (
                <IdeaHistory status={ideaChip} />
              )}
            </>
          )}

          {tab === 'scheduled' && (
            <List loading={sched.loading && !sched.data} error={sched.error?.message} empty={scheduled.length === 0} emptyIcon="schedule_send" emptyTitle="Nothing scheduled" emptyBody="Posts you schedule show here until they go out.">
              {scheduled.map((x) => {
                const st = scheduledStatus(x.status);
                return <PostRow key={x.id} title={x.title} text={x.summary} status={st.tone} line={x.status === 'publishing' ? 'Posting now' : `Scheduled for ${whenLabel(x.publishAt)}`} onOpen={() => setOpen({ kind: 'scheduled', post: x })} />;
              })}
            </List>
          )}

          {tab === 'posted' && (
            <>
              <div className="row" style={{ gap: 8 }}>
                <span className="post-count">{count(postedShown.length, 'post')}</span>
                <span className="grow" />
                <DateFilter title="Posted" options={RANGES} value={range} onChange={setRange} />
              </div>
              <Gap h={12} />
              <List loading={posts.loading && !posts.data} error={posts.error?.message} empty={postedShown.length === 0} emptyIcon="campaign" emptyTitle={range === 'all' ? 'No posts yet' : 'No posts in this time'} emptyBody={range === 'all' ? 'A weekly update or festival offer keeps your profile fresh on Google.' : 'Try a longer time.'}>
                {postedShown.map((p) => {
                  const st = googleStatus(p.state);
                  return <PostRow key={p.name} title={p.title} text={p.summary} thumb={p.photoUrl} status={st.tone} line={st.tone === 'green' ? `Posted ${shortDate(p.createdAt)}` : `${st.label} · ${shortDate(p.createdAt)}`} onOpen={() => setOpen({ kind: 'google', post: p })} />;
                })}
              </List>
            </>
          )}

          {tab === 'not_posted' && (
            <List loading={(sched.loading && !sched.data) || (posts.loading && !posts.data)} empty={notPostedCount === 0} emptyIcon="task_alt" emptyTitle="Nothing missed" emptyBody="Posts that fail or that Google rejects show here, so you can fix them.">
              {failed.map((x) => <PostRow key={x.id} title={x.title} text={x.summary} status="red" line={`Failed · ${whenLabel(x.publishAt)}`} onOpen={() => setOpen({ kind: 'scheduled', post: x })} />)}
              {rejected.map((p) => <PostRow key={p.name} title={p.title} text={p.summary} thumb={p.photoUrl} status="red" line={`Rejected by Google · ${shortDate(p.createdAt)}`} onOpen={() => setOpen({ kind: 'google', post: p })} />)}
            </List>
          )}
        </>
      )}
      {b.isVerified && <div className="float-pill hide-wide">{create}</div>}
      {open && <PostDetail item={open} onClose={() => setOpen(null)} />}
    </div>
  );
}

function List({ loading, error, empty, emptyIcon, emptyTitle, emptyBody, children }: { loading?: boolean; error?: string; empty: boolean; emptyIcon: string; emptyTitle: string; emptyBody: string; children: React.ReactNode }) {
  if (error) return <div className="muted">{error}</div>;
  if (loading) return <CardLoading />;
  if (empty) return <EmptyState icon={emptyIcon} title={emptyTitle} body={emptyBody} />;
  return <div className="col post-list" style={{ gap: 12 }}>{children}</div>;
}

/** Approved (used for a post) and Rejected (dismissed) ideas, from the last 20. */
function IdeaHistory({ status }: { status: IdeaStatus }) {
  const h = useQuery('suggestion-history', api.suggestionHistory);
  if (h.error) return <div className="muted">Your idea history isn't available right now. {h.error.message}</div>;
  if (!h.data) return <CardLoading />;
  const rows = h.data.filter((x) => x.status === status);
  if (rows.length === 0) {
    return <EmptyState icon="auto_awesome" title={status === 'used' ? 'No approved ideas yet' : 'No rejected ideas'} body={status === 'used' ? 'Ideas you turn into a post show here.' : 'Ideas you choose "Not this one" for show here.'} />;
  }
  return (
    <div className="col post-list" style={{ gap: 12 }}>
      {rows.map((x) => (
        <Card key={x.id} pad="12px 16px" className="flat">
          <div className="row" style={{ gap: 8 }}>
            {x.festival && <StatusPill label={x.festival} bg="var(--amber-soft)" fg="var(--amber-ink)" />}
            <span className="grow muted" style={{ fontSize: 'var(--fs-chip)' }}>Week of {shortDate(new Date(`${x.weekStart}T00:00:00`))}</span>
            <StatusPill label={status === 'used' ? 'Approved' : 'Rejected'} bg={status === 'used' ? 'var(--success-soft)' : 'var(--violet50)'} fg={status === 'used' ? 'var(--success)' : 'var(--violet700)'} />
          </div>
          <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)', marginTop: 6 }}>{x.topic}</div>
          <div className="muted clamp" style={{ WebkitLineClamp: 3, fontSize: 'var(--fs-body)', lineHeight: 1.45, marginTop: 2 }}>{x.summary}</div>
        </Card>
      ))}
    </div>
  );
}

/** Full text, image and what can be done with one post. Changing the text means a new post (Google does
 *  not let apps edit a live post, and a scheduled post is cancelled and created again). */
function PostDetail({ item, onClose }: { item: Item; onClose: () => void }) {
  const toast = useToast();
  const s = useStore();
  const [confirm, setConfirm] = useState<'delete' | 'cancelPost' | 'retry' | null>(null);
  const [busy, setBusy] = useState(false);
  const [big, setBig] = useState(false);
  const isG = item.kind === 'google';
  const st = isG ? googleStatus(item.post.state) : scheduledStatus(item.post.status);
  const photo = isG ? item.post.photoUrl : null;
  const title = item.post.title;
  const text = item.post.summary;
  const type = api.postTypeLabel(item.post.type);
  const when = isG ? `Created ${whenLabel(item.post.createdAt)}` : `${item.post.status === 'failed' ? 'Was due' : 'Scheduled for'} ${whenLabel(item.post.publishAt)}`;

  const run = async (fn: () => Promise<unknown>, done: string, keys: string[]) => {
    setBusy(true);
    try {
      await fn();
      invalidate(...keys);
      toast(done);
      onClose();
    } catch (e) {
      toast((e as Error).message || 'Could not do that right now. Please try again.');
    } finally {
      setBusy(false);
      setConfirm(null);
    }
  };

  return (
    <Sheet label="Post" onClose={() => !busy && onClose()}>
      <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
        <StatusPill label={st.label} bg="var(--violet50)" fg={TONE[st.tone]} dot />
        <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{type} · {when}</span>
      </div>
      {photo && (
        <button className="post-photo" aria-label={big ? 'Show smaller' : 'Show full size'} onClick={() => setBig(!big)}>
          <img src={photo} alt="" style={{ maxHeight: big ? 520 : 200 }} />
        </button>
      )}
      <Gap h={12} />
      {title && <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{title}</div>}
      <div style={{ fontSize: 'var(--fs-card-title)', lineHeight: 1.5, whiteSpace: 'pre-wrap', marginTop: 4 }}>{text}</div>
      {!isG && item.post.status === 'failed' && item.post.error && <div style={{ color: 'var(--danger)', fontSize: 'var(--fs-body)', marginTop: 8 }}>{item.post.error}</div>}
      <Gap h={16} />
      <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
        {!isG && item.post.status === 'failed' && (
          <button className="btn-primary" disabled={busy} onClick={() => setConfirm('retry')}>
            <Icon name="refresh" />Retry
          </button>
        )}
        {!isG && item.post.status === 'pending' && <button className="tbtn" style={{ color: 'var(--danger)' }} onClick={() => setConfirm('cancelPost')}><Icon name="close" />Cancel scheduled post</button>}
        {isG && item.post.searchUrl && <a className="tbtn" href={item.post.searchUrl} target="_blank" rel="noopener noreferrer"><Icon name="open_in_new" />View on Google</a>}
        {isG && <button className="tbtn" style={{ color: 'var(--danger)' }} onClick={() => setConfirm('delete')}><Icon name="delete" />Delete</button>}
        {item.kind === 'scheduled' && item.post.status === 'failed' && <button className="tbtn" onClick={() => { onClose(); s.go('new-post'); }}><Icon name="edit_note" />Write a new post</button>}
      </div>
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 12 }}>To change the text, create a new post. You always confirm before it goes to Google.</div>
      {confirm && (
        <ConfirmDialog
          title={confirm === 'delete' ? 'Delete this post?' : confirm === 'retry' ? 'Post this on Google now?' : 'Cancel this scheduled post?'}
          body={confirm === 'delete' ? 'It will be removed from your Google profile.' : confirm === 'retry' ? 'RevYne will try again within about 5 minutes. The post goes on your Google profile once it works.' : "It won't be posted on Google."}
          action={confirm === 'delete' ? 'Delete' : confirm === 'retry' ? 'Post it' : 'Cancel post'}
          danger={confirm !== 'retry'}
          onCancel={() => setConfirm(null)}
          onConfirm={() =>
            confirm === 'delete'
              ? run(() => api.deletePost((item.post as api.GbpPost).name), 'Post deleted.', ['posts', 'profile', 'activity'])
              : confirm === 'retry'
                ? run(() => api.retryScheduled((item.post as api.ScheduledPost).id), 'Trying again. It should be posted within about 5 minutes.', ['scheduled', 'activity'])
                : run(() => api.cancelScheduled((item.post as api.ScheduledPost).id), 'Scheduled post cancelled.', ['scheduled', 'profile', 'activity'])
          }
        />
      )}
    </Sheet>
  );
}
