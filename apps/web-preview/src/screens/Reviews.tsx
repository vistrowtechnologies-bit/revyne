// lib/features/reviews/reviews_screen.dart + google_reviews/* + templates chips
import { lazy, Suspense, useCallback, useEffect, useRef, useState } from 'react';
import { DateFilter, FilterChips, PageHead } from '../components/kit';
import { reviewsPerWeek } from '../lib/reviewTrend';
const ReplySettingsSheet = lazy(() => import('../components/ReplySettings'));
import { shortDate } from '../lib/format';

const HeroBars = lazy(() => import('../charts').then((m) => ({ default: m.HeroBars })));

type ReplyFilter = 'all' | 'needs' | 'replied';
type StarFilter = 'all' | '5' | '4' | '3' | '2' | '1';
const STAR_OPTIONS: { value: StarFilter; label: string }[] = [
  { value: 'all', label: 'All ratings' },
  { value: '5', label: '5 stars' },
  { value: '4', label: '4 stars' },
  { value: '3', label: '3 stars' },
  { value: '2', label: '2 stars' },
  { value: '1', label: '1 star' },
];
import { useBusiness, useFeedback, useGoogleReviews, useStore, useTemplates, useVisits } from '../store';
import { invalidate } from '../lib/query';
import * as api from '../lib/api';
import { timeAgo } from '../lib/format';
import { openWhatsApp } from '../lib/options';
import { Card, ConfirmDialog, EmptyState, Gap, GradientButton, GradientCard, Icon, InitialsAvatar, SectionHeader, Sheet, Stars, StatusPill, useToast } from '../ui';
import { HeroSkeleton, ListSkeleton, LoadError } from '../widgets';
import { TemplateEditor } from './Templates';
import { SPLIT_QUERY, useMedia } from '../lib/useMedia';
import '../styles.reviews.css';
import { Tab, TabList, TabPanel, Tabs } from 'react-aria-components';

type ReviewTab = 'google' | 'private' | 'visits';

export default function ReviewsScreen() {
  const s = useStore();
  const b = useBusiness();
  const fb = useFeedback();
  const gr = useGoogleReviews();
  const linked = b.isVerified;
  const [picked, setPicked] = useState<ReviewTab | null>(null);
  const qTab = s.query.get('tab') as ReviewTab | null;
  useEffect(() => {
    if (qTab === 'private' || qTab === 'google' || qTab === 'visits') setPicked(qTab);
  }, [qTab]);
  const tab: ReviewTab = picked ?? (linked ? 'google' : 'private');
  const unread = fb.data?.filter((f) => f.unread).length ?? 0;
  const waiting = linked ? gr.data?.reviews.filter((r) => r.needsReply).length : undefined;

  const seg = (t: ReviewTab, icon: string, label: string, badge?: number) => (
    <Tab id={t} className={({ isSelected }) => `seg${isSelected ? ' on' : ''}`}>
      <Icon name={icon} fill={t === 'google' && linked} />
      {label}
      {!!badge && <span className="badge" aria-label={`${badge} new`}>{badge}</span>}
    </Tab>
  );

  // Desktop (>= 1100 px): Google reviews show as a list with the reply panel beside it.
  const wide = useMedia(SPLIT_QUERY);
  const split = wide && tab === 'google' && linked;

  return (
    <div className={`page narrow reviews-page${split ? ' split' : ''}`}>
      <PageHead title="Reviews" action={<button className="btn-primary" onClick={() => s.go('get-reviews')}><Icon name="qr_code_2" />Ask for reviews</button>} />
      <div className="float-pill hide-wide"><button className="btn-primary" onClick={() => s.go('get-reviews')}><Icon name="qr_code_2" />Ask for reviews</button></div>
      <Gap h={16} />
      {/* React Aria tabs: arrow keys move between them, screen readers hear "tab, 1 of 3". */}
      <Tabs selectedKey={tab} onSelectionChange={(k) => setPicked(k as ReviewTab)}>
        <TabList aria-label="Review type" className="segmented">
          {seg('google', linked ? 'star' : 'lock', 'Google', waiting)}
          {seg('private', 'forum', 'Private', unread)}
          {seg('visits', 'visibility', 'Visits')}
        </TabList>
        <Gap h={16} />
        <TabPanel id="google" className="tab-panel"><GoogleInbox split={split} /></TabPanel>
        <TabPanel id="private" className="tab-panel"><FeedbackList /></TabPanel>
        <TabPanel id="visits" className="tab-panel"><VisitList /></TabPanel>
      </Tabs>
    </div>
  );
}

/** Two swipeable cards (SCREEN_BRIEF Reviews item 1): the rating, then reviews per week. Dots show where you are.
 *  Wide pages show both side by side (no dots); the narrow list pane and phones swipe. */
function HeroCarousel({ rating, total, waiting, weeks, weekPoints, ariaWeeks }: { rating: number | null; total: number; waiting: number; weeks: number; weekPoints: { label: string; title: string; value: number; lines: string[] }[]; ariaWeeks: string }) {
  const box = useRef<HTMLDivElement>(null);
  const [page, setPage] = useState(0);
  const go = (i: number) => box.current?.scrollTo({ left: i * (box.current.clientWidth + 12), behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
  return (
    <div className="hero-wrap">
      <div className="hero-carousel" ref={box} onScroll={(e) => setPage(Math.round(e.currentTarget.scrollLeft / (e.currentTarget.clientWidth + 12)))} aria-label="Rating and reviews per week">
        <GradientCard pad={20}>
          <div className="row" style={{ gap: 16 }}>
            <span style={{ fontSize: 44, fontWeight: 800, lineHeight: 1 }}>{rating == null ? '–' : rating.toFixed(1)}</span>
            <div className="grow">
              <Stars rating={rating == null ? 0 : Math.round(rating)} size={20} />
              <div style={{ fontWeight: 700, fontSize: 'var(--fs-card-title)', marginTop: 4 }}>Based on {total} rating{total === 1 ? '' : 's'}</div>
            </div>
            {waiting > 0 && (
              <div style={{ padding: '8px 12px', background: 'rgba(255,255,255,.18)', borderRadius: 14, textAlign: 'center' }}>
                <div style={{ fontSize: 'var(--fs-page)', fontWeight: 800 }}>{waiting}</div>
                <div style={{ fontSize: 'var(--fs-chip)', fontWeight: 600 }}>to reply</div>
              </div>
            )}
          </div>
          <div className="trust on-dark">Read live from your Google profile</div>
        </GradientCard>
        <GradientCard pad={20}>
          <div style={{ fontSize: 'var(--fs-card-title)', fontWeight: 800 }}>Reviews per week</div>
          <div style={{ fontSize: 'var(--fs-chip)', fontWeight: 600, opacity: 0.9 }}>{weeks < 8 ? `Last ${weeks} weeks loaded` : 'Last 8 weeks'}</div>
          {weeks >= 2 ? (
            <Suspense fallback={<div style={{ height: 110 }} />}>
              <HeroBars data={weekPoints} height={110} ariaLabel={`Google reviews per week: ${ariaWeeks}`} />
            </Suspense>
          ) : (
            <div style={{ marginTop: 14, fontSize: 'var(--fs-body)' }}>A weekly chart shows once there are reviews from at least two weeks.</div>
          )}
        </GradientCard>
      </div>
      <div className="hero-dots" aria-label="Card pages">
        {[0, 1].map((i) => <button key={i} className={page === i ? 'on' : ''} aria-label={`Show card ${i + 1} of 2`} aria-current={page === i ? 'true' : undefined} onClick={() => go(i)} />)}
      </div>
    </div>
  );
}

function GoogleInbox({ split }: { split: boolean }) {
  const s = useStore();
  const toast = useToast();
  const first = useGoogleReviews();
  // Step 3: reply-state chips plus a star filter (kit components).
  const [filter, setFilter] = useState<ReplyFilter>('all');
  const [stars, setStars] = useState<StarFilter>('all');
  const [settingsOpen, setSettingsOpen] = useState(false);
  const [open, setOpen] = useState<api.GoogleReview | null>(null);
  // Desktop split view: the selected review, whether its reply box has unsent
  // edits, and a review waiting to replace it once the owner OKs dropping them.
  const [selId, setSelId] = useState<string | null>(null);
  const [dirty, setDirty] = useState(false);
  const [pendingSel, setPendingSel] = useState<string | null | undefined>(undefined);
  const [more, setMore] = useState<api.GoogleReview[]>([]);
  const [token, setToken] = useState<string | null | undefined>(undefined);
  const [loadingMore, setLoadingMore] = useState(false);

  // A fresh first page restarts paging from it.
  useEffect(() => {
    setMore([]);
    setToken(first.data?.nextPageToken ?? null);
  }, [first.data]);

  if (first.error) {
    const e = first.error as api.BlockedError;
    const [icon, title, body] =
      e.block === 'not_linked'
        ? ['lock', 'Connect Google to see your reviews', 'Read every Google review here and reply with AI drafts — nothing is posted until you approve it.']
        : e.block === 'reconnect'
          ? ['link_off', 'Reconnect Google', 'Google access for your profile expired. Connect again to keep replying.']
          : e.block === 'api_not_approved'
            ? ['hourglass_top', 'Reviews are on the way', `${e.message} Your profile stays linked.`]
            : ['cloud_off', "Couldn't load reviews", e.message || 'Please try again.'];
    const connect = e.block === 'not_linked' || e.block === 'reconnect';
    return (
      <div className="col" style={{ gap: 16 }}>
        <EmptyState icon={icon} title={title} body={body} />
        {connect ? (
          <GradientButton label="Connect Google Profile" icon="link" onClick={() => s.go('google')} />
        ) : (
          <div style={{ textAlign: 'center' }}><button className="tbtn" onClick={first.reload}><Icon name="refresh" />Try again</button></div>
        )}
      </div>
    );
  }
  if (!first.data) return (
    <div className="col" style={{ gap: 16 }}>
      <HeroSkeleton height={96} />
      <ListSkeleton rows={3} label="Loading Google reviews" />
    </div>
  );

  const page = first.data;
  const all = [...page.reviews, ...more];
  const waiting = all.filter((r) => r.needsReply).length;
  const replied = all.length - waiting;
  const shown = all.filter((r) => (filter === 'all' || (filter === 'needs') === r.needsReply) && (stars === 'all' || r.rating === Number(stars)));
  const filtered = filter !== 'all' || stars !== 'all';
  const weeks = reviewsPerWeek(all.map((r) => r.createdAt), new Date(), 8, !!token);
  const weekPoints = weeks.map((w) => ({ label: `${w.start.getDate()}/${w.start.getMonth() + 1}`, title: `Week of ${shortDate(w.start)}`, value: w.count, lines: [`${w.count} review${w.count === 1 ? '' : 's'}`] }));
  const selected = split ? shown.find((r) => r.id === selId) ?? null : null;

  const loadMore = async () => {
    if (!token || loadingMore) return;
    setLoadingMore(true);
    try {
      const p = await api.listReviews(token);
      setMore((m) => [...m, ...p.reviews]);
      setToken(p.nextPageToken ?? null);
    } catch (e) {
      toast((e as Error).message);
    } finally {
      setLoadingMore(false);
    }
  };

  const onReplyClosed = (changed: boolean) => {
    if (changed) {
      setMore([]);
      invalidate('greviews', 'profile', 'activity');
    }
  };

  const list = (
    <>
      {all.length > 0 && (
        <>
          <HeroCarousel
            rating={page.averageRating}
            total={page.totalCount}
            waiting={waiting}
            weeks={weeks.length}
            weekPoints={weekPoints}
            ariaWeeks={weeks.map((w) => w.count).join(', ')}
          />
          <Gap h={16} />
          <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
            <FilterChips
              label="Reply status"
              value={filter}
              onChange={setFilter}
              options={[
                { value: 'all', label: `All · ${all.length}` },
                { value: 'needs', label: `Needs reply · ${waiting}` },
                { value: 'replied', label: `Replied · ${replied}` },
              ]}
            />
            <div className="grow" />
            <DateFilter title="Rating" icon="star" options={STAR_OPTIONS} value={stars} onChange={setStars} />
            <button className="tbtn" onClick={() => setSettingsOpen(true)} title="How AI drafts your replies"><Icon name="tune" />Reply settings</button>
            <button className="ibtn" title="Refresh" onClick={() => { setMore([]); first.reload(); }}><Icon name="refresh" color="var(--muted)" /></button>
          </div>
          <Gap h={12} />
        </>
      )}
      {shown.length === 0 && (
        <EmptyState
          icon={filter === 'needs' && stars === 'all' ? 'task_alt' : 'reviews'}
          title={!filtered ? 'No Google reviews yet' : filter === 'needs' && stars === 'all' ? 'All caught up' : 'No reviews match'}
          body={
            !filtered
              ? 'Share your QR poster or WhatsApp link — new reviews will show up here.'
              : filter === 'needs' && stars === 'all'
                ? 'You have replied to every review loaded here.'
                : 'Try another filter. Only the reviews loaded here are searched.'
          }
        />
      )}
      <div className="col" style={{ gap: 12 }}>
        {shown.map((r) => (
          <Card
            key={r.id}
            pad={18}
            className={split && r.id === selId ? 'review-card selected' : 'review-card'}
            border={split && r.id === selId ? 'var(--violet)' : r.needsReply ? 'var(--violet200)' : undefined}
            onClick={() => (split ? select(r.id) : setOpen(r))}
          >
            <span data-review-id={r.id} hidden />
            <div className="row" style={{ gap: 12 }}>
              <InitialsAvatar name={r.reviewer ?? undefined} />
              <div className="grow">
                <div className="ellipsis" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{r.reviewer ?? 'Google user'}</div>
                <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{timeAgo(r.createdAt)}</div>
              </div>
              {r.rating > 0 && <Stars rating={r.rating} size={17} />}
            </div>
            {r.displayComment && <div className="clamp" style={{ WebkitLineClamp: 5, marginTop: 12, fontSize: 'var(--fs-card-title)', lineHeight: 1.5 }}>{r.displayComment}</div>}
            <Gap h={12} />
            {r.needsReply ? (
              <div className="row">
                <StatusPill label="Needs reply" bg="var(--violet50)" fg="var(--violet700)" dot />
                <div className="grow" />
                <span className="btn-card" aria-hidden><Icon name="auto_awesome" fill />Reply</span>
              </div>
            ) : (
              <div style={{ padding: 12, background: 'var(--violet50)', borderRadius: 14 }}>
                <div style={{ color: 'var(--violet700)', fontSize: 'var(--fs-caption)', fontWeight: 800, letterSpacing: 0.6 }}>YOUR REPLY</div>
                <div className="clamp" style={{ WebkitLineClamp: 3, marginTop: 4, fontSize: 'var(--fs-body)' }}>{r.reply}</div>
              </div>
            )}
          </Card>
        ))}
      </div>
      {settingsOpen && (
        <Suspense fallback={null}>
          <ReplySettingsSheet onClose={() => setSettingsOpen(false)} />
        </Suspense>
      )}
      {token && (
        <>
          <Gap h={8} />
          <button className="obtn" onClick={loadMore} disabled={loadingMore}>{loadingMore ? 'Loading…' : 'Load older reviews'}</button>
        </>
      )}
    </>
  );

  if (!split) {
    return (
      <>
        {list}
        {open && (
          <ReplySheet
            review={open}
            onClose={(changed) => {
              setOpen(null);
              onReplyClosed(changed);
            }}
          />
        )}
      </>
    );
  }

  return (
    <>
      <SplitKeys shown={shown} selId={selId} onSelect={select} onClose={() => select(null)} />
      <div className="review-split">
        <div className="review-list">{list}</div>
        <aside className="review-pane" aria-label="Reply to review">
          {selected ? (
            <ReplyPane key={selected.id} review={selected} onDirty={setDirty} onClose={() => select(null)} onDone={onReplyClosed} />
          ) : (
            <div className="review-pane-empty">
              <EmptyState icon="rate_review" title="Pick a review" body="Choose a review on the left to read it in full and write your reply. Use the up and down arrow keys to move between reviews." />
            </div>
          )}
        </aside>
      </div>
      {pendingSel !== undefined && (
        <ConfirmDialog
          title="Discard your reply?"
          body="You have changed the reply but not posted it. It will be lost."
          action="Discard"
          danger
          onCancel={() => setPendingSel(undefined)}
          onConfirm={() => {
            setDirty(false);
            setSelId(pendingSel);
            setPendingSel(undefined);
          }}
        />
      )}
    </>
  );

  function select(id: string | null) {
    if (id === selId) return;
    if (dirty) {
      setPendingSel(id);
      return;
    }
    setSelId(id);
  }
}

/** Arrow keys (or j / k) move through the list, R focuses the reply box, Esc closes the panel.
 *  Ignored while typing in a field or while a dialog is open. */
function SplitKeys({ shown, selId, onSelect, onClose }: { shown: api.GoogleReview[]; selId: string | null; onSelect: (id: string) => void; onClose: () => void }) {
  const onKey = useCallback(
    (e: KeyboardEvent) => {
      const t = e.target as HTMLElement | null;
      if (e.metaKey || e.ctrlKey || e.altKey) return;
      if (t && (t.closest('input, textarea, select, [contenteditable="true"]') || t.closest('[role="dialog"], [role="alertdialog"]'))) return;
      if (document.querySelector('[role="alertdialog"]')) return;
      const i = shown.findIndex((r) => r.id === selId);
      const go = (n: number) => {
        const r = shown[Math.max(0, Math.min(shown.length - 1, n))];
        if (!r) return;
        e.preventDefault();
        onSelect(r.id);
        document.querySelector(`[data-review-id="${r.id}"]`)?.parentElement?.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
      };
      if (e.key === 'ArrowDown' || e.key === 'j') go(i < 0 ? 0 : i + 1);
      else if (e.key === 'ArrowUp' || e.key === 'k') go(i < 0 ? 0 : i - 1);
      else if ((e.key === 'r' || e.key === 'R') && selId) {
        e.preventDefault();
        (document.getElementById('reply-text') as HTMLTextAreaElement | null)?.focus();
      } else if (e.key === 'Escape' && selId) onClose();
    },
    [shown, selId, onSelect, onClose],
  );
  useEffect(() => {
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onKey]);
  return null;
}

/** Desktop: the reply form in a panel beside the list (same rules as the sheet). */
function ReplyPane({ review, onDirty, onClose, onDone }: { review: api.GoogleReview; onDirty: (d: boolean) => void; onClose: () => void; onDone: (changed: boolean) => void }) {
  return (
    <div className="review-pane-card">
      <div className="row review-pane-head">
        <div className="grow muted" style={{ fontSize: 'var(--fs-chip)', fontWeight: 700 }}>Reply to review</div>
        <button className="ibtn" title="Close (Esc)" onClick={onClose}><Icon name="close" color="var(--muted)" /></button>
      </div>
      <ReplyBody review={review} onDirty={onDirty} onClose={(changed) => { onDirty(false); onDone(changed); }} />
    </div>
  );
}

/** reply_sheet.dart — AI only drafts; the owner edits, then confirms before posting. */
function ReplySheet({ review, onClose }: { review: api.GoogleReview; onClose: (changed: boolean) => void }) {
  const [posting, setPosting] = useState(false);
  return (
    <Sheet label="Reply to review" onClose={() => !posting && onClose(false)}>
      <ReplyBody review={review} onClose={onClose} onBusy={setPosting} />
    </Sheet>
  );
}

/** The reply form shared by the phone sheet and the desktop panel. */
function ReplyBody({ review: r, onClose, onBusy, onDirty }: { review: api.GoogleReview; onClose: (changed: boolean) => void; onBusy?: (b: boolean) => void; onDirty?: (d: boolean) => void }) {
  const toast = useToast();
  const b = useBusiness();
  const tpl = useTemplates();
  const [text, setText] = useState(r.reply ?? '');
  const [drafting, setDrafting] = useState(false);
  const [posting, setPosting] = useState(false);
  const [showOriginal, setShowOriginal] = useState(false);
  const [confirm, setConfirm] = useState<'post' | 'delete' | null>(null);
  const [saveTemplate, setSaveTemplate] = useState<string | null>(null);
  const translated = r.displayComment !== r.comment.trim();
  const busy = drafting || posting;
  useEffect(() => onBusy?.(posting), [posting, onBusy]);
  useEffect(() => onDirty?.(text.trim() !== (r.reply ?? '').trim()), [text, r.reply, onDirty]);

  const draft = async () => {
    setDrafting(true);
    try {
      setText(await api.draftReply(r.id));
    } catch (e) {
      toast((e as Error).message || 'Could not write a draft right now. You can write the reply yourself.');
    } finally {
      setDrafting(false);
    }
  };

  const post = async () => {
    setConfirm(null);
    setPosting(true);
    try {
      await api.postReply(r.id, text.trim());
      toast('Reply posted on Google.');
      onClose(true);
    } catch (e) {
      toast((e as Error).message || 'Could not post right now. Please try again.');
      setPosting(false);
    }
  };

  const del = async () => {
    setConfirm(null);
    setPosting(true);
    try {
      await api.deleteReply(r.id);
      toast('Reply deleted.');
      onClose(true);
    } catch (e) {
      toast((e as Error).message || 'Could not delete right now. Please try again.');
      setPosting(false);
    }
  };

  return (
    <>
      <div className="row" style={{ gap: 12 }}>
        <InitialsAvatar name={r.reviewer ?? undefined} />
        <div className="grow">
          <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{r.reviewer ?? 'Google user'}</div>
          <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{timeAgo(r.createdAt)}</div>
        </div>
        {r.rating > 0 && <Stars rating={r.rating} />}
      </div>
      <div style={{ marginTop: 12, fontSize: 'var(--fs-card-title)', lineHeight: 1.5, color: r.comment.trim() ? 'var(--ink)' : 'var(--muted)', whiteSpace: 'pre-wrap' }}>
        {!r.comment.trim() ? 'Rating only — no written review.' : showOriginal ? r.comment.trim() : r.displayComment}
      </div>
      {translated && <button className="tbtn" style={{ marginLeft: -12 }} onClick={() => setShowOriginal(!showOriginal)}>{showOriginal ? 'Show translation' : 'Show original'}</button>}
      <Gap h={16} />
      <div className="row">
        <div className="grow"><SectionHeader title="Your reply" /></div>
        <button className="tbtn" onClick={draft} disabled={busy}>
          {drafting ? <span className="spinner" style={{ width: 16, height: 16, borderWidth: 2 }} /> : <Icon name="auto_awesome" fill />}
          {text ? 'New AI draft' : 'Draft with AI'}
        </button>
      </div>
      <div className="chip-row">
        {(tpl.data ?? []).map((t) => (
          <button key={t.id} className="action-chip" onClick={() => setText(api.fillTemplate(t.body, r.reviewer, b.name))}>
            <Icon name="bookmark" />
            {t.title}
          </button>
        ))}
        <button className="action-chip" onClick={() => setSaveTemplate(text.trim())}>
          <Icon name={text.trim() ? 'bookmark_add' : 'add'} />
          {text.trim() ? 'Save as template' : 'New template'}
        </button>
      </div>
      <Gap h={8} />
      <textarea id="reply-text" aria-label="Your reply" className="input" rows={5} maxLength={1500} disabled={posting} value={text} onChange={(e) => setText(e.target.value)} placeholder="Thank them and respond to what they said" />
      <div className="counter">{text.length}/1500</div>
      <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>Check the draft before posting — RevYne never posts without your approval.</div>
      <Gap h={16} />
      <GradientButton label={r.needsReply ? 'Post reply on Google' : 'Update reply'} icon="send" busy={posting} onClick={() => setConfirm('post')} disabled={busy || !text.trim()} />
      {!r.needsReply && (
        <div style={{ textAlign: 'center', marginTop: 8 }}>
          <button className="tbtn danger" disabled={busy} onClick={() => setConfirm('delete')}>Delete reply</button>
        </div>
      )}
      {confirm === 'post' && (
        <ConfirmDialog
          title="Post this reply on Google?"
          body="Everyone who sees your Google profile will see it. You can edit or delete it later."
          action="Post reply"
          onCancel={() => setConfirm(null)}
          onConfirm={post}
        />
      )}
      {confirm === 'delete' && <ConfirmDialog title="Delete your reply?" body="It will be removed from your Google profile." action="Delete" danger onCancel={() => setConfirm(null)} onConfirm={del} />}
      {saveTemplate !== null && <TemplateEditor initialBody={saveTemplate || undefined} onClose={() => setSaveTemplate(null)} />}
    </>
  );
}

function PillAction({ icon, label, onClick }: { icon: string; label: string; onClick: () => void }) {
  return (
    <button onClick={onClick} className="row" style={{ gap: 6, padding: '10px 14px', background: 'var(--violet50)', borderRadius: 999, color: 'var(--violet)', fontWeight: 700 }}>
      <Icon name={icon} size={18} />
      {label}
    </button>
  );
}

function FeedbackList() {
  const toast = useToast();
  const fb = useFeedback();
  const [del, setDel] = useState<string | null>(null);

  if (fb.error) return <LoadError error={fb.error} onRetry={fb.reload} />;
  if (!fb.data) return <ListSkeleton rows={3} label="Loading private messages" />;

  const markRead = async (f: api.Feedback) => {
    if (!f.unread) return;
    await api.markFeedbackRead(f.id).catch(() => {});
    invalidate('feedback', 'dashboard');
  };

  return (
    <>
      <div className="muted" style={{ fontSize: 'var(--fs-body)', padding: '4px 4px 12px' }}>Messages customers chose to send only to you from your review page.</div>
      {fb.data.length === 0 && <EmptyState icon="mark_email_unread" title="No private messages yet" body="Every customer can message you privately from your review page. Only you see these." />}
      <div className="col" style={{ gap: 12 }}>
        {fb.data.map((f) => {
          const phone = (f.contact ?? '').replace(/[^\d+]/g, '');
          const isPhone = phone.replace('+', '').length >= 10;
          return (
            <Card key={f.id} pad={18} border={f.unread ? 'var(--violet200)' : undefined} onClick={() => markRead(f)}>
              <div className="row" style={{ gap: 12 }}>
                <InitialsAvatar name={f.contactName ?? undefined} />
                <div className="grow">
                  <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{f.contactName ?? 'Customer'}</div>
                  <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{timeAgo(f.createdAt)}</div>
                </div>
                {f.rating ? <Stars rating={f.rating} size={17} /> : null}
                {f.unread && <span style={{ width: 9, height: 9, borderRadius: '50%', background: 'var(--magenta)', marginLeft: 8 }} />}
                <button className="ibtn" style={{ width: 36, height: 36 }} title="Delete message" onClick={(e) => { e.stopPropagation(); setDel(f.id); }}>
                  <Icon name="delete" size={20} color="var(--muted)" />
                </button>
              </div>
              <div style={{ marginTop: 12, fontSize: 'var(--fs-card-title)', lineHeight: 1.5 }}>"{f.message}"</div>
              {isPhone ? (
                <div className="row" style={{ gap: 8, marginTop: 16 }} onClick={(e) => e.stopPropagation()}>
                  <PillAction icon="chat" label="Reply on WhatsApp" onClick={() => openWhatsApp(`Hi${f.contactName ? ` ${f.contactName}` : ''}, thank you for your feedback.`, phone)} />
                  <PillAction icon="call" label="Call" onClick={() => window.open(`tel:${phone}`)} />
                </div>
              ) : (
                f.contact && <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 8 }}>{f.contact}</div>
              )}
            </Card>
          );
        })}
      </div>
      {del && (
        <ConfirmDialog
          title="Delete this message?"
          body="It will be removed for good. This can't be undone."
          action="Delete"
          danger
          onCancel={() => setDel(null)}
          onConfirm={async () => {
            const id = del;
            setDel(null);
            try {
              await api.deleteFeedback(id);
              invalidate('feedback', 'dashboard');
            } catch {
              toast('Could not delete right now. Please try again.');
            }
          }}
        />
      )}
    </>
  );
}

function VisitList() {
  const v = useVisits();
  if (v.error) return <LoadError error={v.error} onRetry={v.reload} />;
  if (!v.data) return <ListSkeleton rows={3} avatar={false} label="Loading visits" />;
  return (
    <div className="col" style={{ gap: 12 }}>
      {v.data.length === 0 && <EmptyState icon="qr_code_2" title="No visits yet" body="When customers open your review link or scan your QR code, their visits show up here." />}
      {v.data.map((x) => (
        <Card key={x.id} pad={18}>
          <div className="row">
            {x.rating ? <Stars rating={x.rating} /> : <span className="muted">No rating</span>}
            <div className="grow" />
            <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{timeAgo(x.createdAt)}</span>
          </div>
          {x.highlights.length > 0 && (
            <div className="row" style={{ gap: 6, flexWrap: 'wrap', marginTop: 8 }}>
              {x.highlights.map((h) => (
                <span key={h} style={{ padding: '4px 10px', background: 'var(--violet50)', borderRadius: 999, color: 'var(--violet700)', fontSize: 'var(--fs-chip)', fontWeight: 700 }}>{h}</span>
              ))}
            </div>
          )}
          {x.text && <div className="clamp" style={{ WebkitLineClamp: 4, marginTop: 12, fontSize: 'var(--fs-card-title)', lineHeight: 1.5 }}>"{x.text}"</div>}
          <Gap h={12} />
          {x.openedGoogle ? (
            <StatusPill label="Went to Google" bg="var(--success-soft)" fg="var(--success)" dot />
          ) : x.copied ? (
            <StatusPill label="Copied the review" bg="var(--violet50)" fg="var(--violet700)" />
          ) : (
            <StatusPill label="Did not finish" bg="var(--violet50)" fg="var(--muted)" />
          )}
        </Card>
      ))}
    </div>
  );
}
