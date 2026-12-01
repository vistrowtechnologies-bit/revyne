// lib/features/reviews/reviews_screen.dart + google_reviews/* + templates chips
import { lazy, Suspense, useCallback, useEffect, useRef, useState } from 'react';
import { DateFilter, FilterChips, PageHead } from '../components/kit';
import { reviewsPerWeek } from '../lib/reviewTrend';
const ReplySettingsSheet = lazy(() => import('../components/ReplySettings'));
import { shortDate } from '../lib/format';
import { t, tn, useLang } from '../i18n';

const HeroBars = lazy(() => import('../charts').then((m) => ({ default: m.HeroBars })));

type ReplyFilter = 'all' | 'needs' | 'replied';
type StarFilter = 'all' | '5' | '4' | '3' | '2' | '1';
const starOptions = (): { value: StarFilter; label: string }[] => [
  { value: 'all', label: t('reviews.star.all') },
  ...(['5', '4', '3', '2', '1'] as const).map((v) => ({ value: v, label: tn('reviews.star', Number(v)) })),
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
  useLang();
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

  const seg = (id: ReviewTab, icon: string, label: string, badge?: number) => (
    <Tab id={id} className={({ isSelected }) => `seg${isSelected ? ' on' : ''}`}>
      <Icon name={icon} fill={id === 'google' && linked} />
      {label}
      {!!badge && <span className="badge" aria-label={t('nav.newBadge', { n: badge })}>{badge}</span>}
    </Tab>
  );

  // Desktop (>= 1100 px): Google reviews show as a list with the reply panel beside it.
  const wide = useMedia(SPLIT_QUERY);
  const split = wide && tab === 'google' && linked;

  return (
    <div className={`page narrow reviews-page${split ? ' split' : ''}`}>
      <PageHead title={t('nav.reviews')} action={<button className="btn-primary" onClick={() => s.go('get-reviews')}><Icon name="qr_code_2" />{t('home.askForReviews')}</button>} />
      <div className="float-pill hide-wide"><button className="btn-primary" onClick={() => s.go('get-reviews')}><Icon name="qr_code_2" />{t('home.askForReviews')}</button></div>
      <Gap h={16} />
      {/* React Aria tabs: arrow keys move between them, screen readers hear "tab, 1 of 3". */}
      <Tabs selectedKey={tab} onSelectionChange={(k) => setPicked(k as ReviewTab)}>
        <TabList aria-label={t('reviews.typeLabel')} className="segmented">
          {seg('google', linked ? 'star' : 'lock', t('reviews.tab.google'), waiting)}
          {seg('private', 'forum', t('reviews.tab.private'), unread)}
          {seg('visits', 'visibility', t('reviews.tab.visits'))}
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
  useLang();
  const box = useRef<HTMLDivElement>(null);
  const [page, setPage] = useState(0);
  const go = (i: number) => box.current?.scrollTo({ left: i * (box.current.clientWidth + 12), behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
  return (
    <div className="hero-wrap">
      <div className="hero-carousel" ref={box} onScroll={(e) => setPage(Math.round(e.currentTarget.scrollLeft / (e.currentTarget.clientWidth + 12)))} aria-label={t('reviews.hero.aria')}>
        <GradientCard pad={20}>
          <div className="row" style={{ gap: 16 }}>
            <span style={{ fontSize: 44, fontWeight: 800, lineHeight: 1 }}>{rating == null ? '–' : rating.toFixed(1)}</span>
            <div className="grow">
              <Stars rating={rating == null ? 0 : Math.round(rating)} size={20} />
              <div style={{ fontWeight: 700, fontSize: 'var(--fs-card-title)', marginTop: 4 }}>{tn('reviews.hero.basedOn', total)}</div>
            </div>
            {waiting > 0 && (
              <div style={{ padding: '8px 12px', background: 'rgba(255,255,255,.18)', borderRadius: 14, textAlign: 'center' }}>
                <div style={{ fontSize: 'var(--fs-page)', fontWeight: 800 }}>{waiting}</div>
                <div style={{ fontSize: 'var(--fs-chip)', fontWeight: 600 }}>{t('reviews.hero.toReply')}</div>
              </div>
            )}
          </div>
          <div className="trust on-dark">{t('reviews.hero.live')}</div>
        </GradientCard>
        <GradientCard pad={20}>
          <div style={{ fontSize: 'var(--fs-card-title)', fontWeight: 800 }}>{t('reviews.hero.perWeek')}</div>
          <div style={{ fontSize: 'var(--fs-chip)', fontWeight: 600, opacity: 0.9 }}>{weeks < 8 ? t('reviews.hero.weeksLoaded', { n: weeks }) : t('reviews.hero.last8')}</div>
          {weeks >= 2 ? (
            <Suspense fallback={<div style={{ height: 110 }} />}>
              <HeroBars data={weekPoints} height={110} ariaLabel={t('reviews.hero.chartLabel', { list: ariaWeeks })} />
            </Suspense>
          ) : (
            <div style={{ marginTop: 14, fontSize: 'var(--fs-body)' }}>{t('reviews.hero.needTwoWeeks')}</div>
          )}
        </GradientCard>
      </div>
      <div className="hero-dots" aria-label={t('reviews.hero.dots')}>
        {[0, 1].map((i) => <button key={i} className={page === i ? 'on' : ''} aria-label={t('reviews.hero.showCard', { i: i + 1 })} aria-current={page === i ? 'true' : undefined} onClick={() => go(i)} />)}
      </div>
    </div>
  );
}

function GoogleInbox({ split }: { split: boolean }) {
  const s = useStore();
  useLang();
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
        ? ['lock', t('reviews.err.notLinked.title'), t('reviews.err.notLinked.body')]
        : e.block === 'reconnect'
          ? ['link_off', t('reviews.err.reconnect.title'), t('reviews.err.reconnect.body')]
          : e.block === 'api_not_approved'
            ? ['hourglass_top', t('reviews.err.onTheWay.title'), t('reviews.err.onTheWay.body', { message: e.message })]
            : ['cloud_off', t('reviews.err.generic.title'), e.message || t('common.pleaseTryAgain')];
    const connect = e.block === 'not_linked' || e.block === 'reconnect';
    return (
      <div className="col" style={{ gap: 16 }}>
        <EmptyState icon={icon} title={title} body={body} />
        {connect ? (
          <GradientButton label={t('home.connect.button')} icon="link" onClick={() => s.go('google')} />
        ) : (
          <div style={{ textAlign: 'center' }}><button className="tbtn" onClick={first.reload}><Icon name="refresh" />{t('common.tryAgain')}</button></div>
        )}
      </div>
    );
  }
  if (!first.data) return (
    <div className="col" style={{ gap: 16 }}>
      <HeroSkeleton height={96} />
      <ListSkeleton rows={3} label={t('reviews.loading')} />
    </div>
  );

  const page = first.data;
  const all = [...page.reviews, ...more];
  const waiting = all.filter((r) => r.needsReply).length;
  const replied = all.length - waiting;
  const shown = all.filter((r) => (filter === 'all' || (filter === 'needs') === r.needsReply) && (stars === 'all' || r.rating === Number(stars)));
  const filtered = filter !== 'all' || stars !== 'all';
  const weeks = reviewsPerWeek(all.map((r) => r.createdAt), new Date(), 8, !!token);
  const weekPoints = weeks.map((w) => ({ label: `${w.start.getDate()}/${w.start.getMonth() + 1}`, title: t('reviews.hero.weekOf', { date: shortDate(w.start) }), value: w.count, lines: [tn('common.review', w.count)] }));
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
              label={t('reviews.filter.label')}
              value={filter}
              onChange={setFilter}
              options={[
                { value: 'all', label: t('reviews.filter.all', { n: all.length }) },
                { value: 'needs', label: t('reviews.filter.needs', { n: waiting }) },
                { value: 'replied', label: t('reviews.filter.replied', { n: replied }) },
              ]}
            />
            <div className="grow" />
            <DateFilter title={t('common.rating')} icon="star" options={starOptions()} value={stars} onChange={setStars} />
            <button className="tbtn" onClick={() => setSettingsOpen(true)} title={t('reviews.replySettings.tip')}><Icon name="tune" />{t('reviews.replySettings')}</button>
            <button className="ibtn" title={t('common.refresh')} onClick={() => { setMore([]); first.reload(); }}><Icon name="refresh" color="var(--muted)" /></button>
          </div>
          <Gap h={12} />
        </>
      )}
      {shown.length === 0 && (
        <EmptyState
          icon={filter === 'needs' && stars === 'all' ? 'task_alt' : 'reviews'}
          title={!filtered ? t('reviews.empty.none.title') : filter === 'needs' && stars === 'all' ? t('home.caughtUp.title') : t('reviews.empty.nomatch.title')}
          body={
            !filtered
              ? t('reviews.empty.none.body')
              : filter === 'needs' && stars === 'all'
                ? t('reviews.empty.caughtUp.body')
                : t('reviews.empty.nomatch.body')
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
                <div className="ellipsis" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{r.reviewer ?? t('common.googleUser')}</div>
                <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{timeAgo(r.createdAt)}</div>
              </div>
              {r.rating > 0 && <Stars rating={r.rating} size={17} />}
            </div>
            {r.displayComment && <div className="clamp" style={{ WebkitLineClamp: 5, marginTop: 12, fontSize: 'var(--fs-card-title)', lineHeight: 1.5 }}>{r.displayComment}</div>}
            <Gap h={12} />
            {r.needsReply ? (
              <div className="row">
                <StatusPill label={t('reviews.needsReply')} bg="var(--violet50)" fg="var(--violet700)" dot />
                <div className="grow" />
                <span className="btn-card" aria-hidden><Icon name="auto_awesome" fill />{t('common.reply')}</span>
              </div>
            ) : (
              <div style={{ padding: 12, background: 'var(--violet50)', borderRadius: 14 }}>
                <div style={{ color: 'var(--violet700)', fontSize: 'var(--fs-caption)', fontWeight: 800, letterSpacing: 0.6 }}>{t('reviews.yourReplyCaps')}</div>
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
          <button className="obtn" onClick={loadMore} disabled={loadingMore}>{loadingMore ? t('common.loading') : t('reviews.loadOlder')}</button>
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
        <aside className="review-pane" aria-label={t('reviews.replyToReview')}>
          {selected ? (
            <ReplyPane key={selected.id} review={selected} onDirty={setDirty} onClose={() => select(null)} onDone={onReplyClosed} />
          ) : (
            <div className="review-pane-empty">
              <EmptyState icon="rate_review" title={t('reviews.pick.title')} body={t('reviews.pick.body')} />
            </div>
          )}
        </aside>
      </div>
      {pendingSel !== undefined && (
        <ConfirmDialog
          title={t('reviews.discard.title')}
          body={t('reviews.discard.body')}
          action={t('reviews.discard.action')}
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
  useLang();
  return (
    <div className="review-pane-card">
      <div className="row review-pane-head">
        <div className="grow muted" style={{ fontSize: 'var(--fs-chip)', fontWeight: 700 }}>{t('reviews.replyToReview')}</div>
        <button className="ibtn" title={t('common.closeEsc')} onClick={onClose}><Icon name="close" color="var(--muted)" /></button>
      </div>
      <ReplyBody review={review} onDirty={onDirty} onClose={(changed) => { onDirty(false); onDone(changed); }} />
    </div>
  );
}

/** reply_sheet.dart — AI only drafts; the owner edits, then confirms before posting. */
function ReplySheet({ review, onClose }: { review: api.GoogleReview; onClose: (changed: boolean) => void }) {
  const [posting, setPosting] = useState(false);
  useLang();
  return (
    <Sheet label={t('reviews.replyToReview')} onClose={() => !posting && onClose(false)}>
      <ReplyBody review={review} onClose={onClose} onBusy={setPosting} />
    </Sheet>
  );
}

/** The reply form shared by the phone sheet and the desktop panel. */
function ReplyBody({ review: r, onClose, onBusy, onDirty }: { review: api.GoogleReview; onClose: (changed: boolean) => void; onBusy?: (b: boolean) => void; onDirty?: (d: boolean) => void }) {
  const toast = useToast();
  useLang();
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
      toast((e as Error).message || t('reviews.toast.draftFailed'));
    } finally {
      setDrafting(false);
    }
  };

  const post = async () => {
    setConfirm(null);
    setPosting(true);
    try {
      await api.postReply(r.id, text.trim());
      toast(t('reviews.toast.posted'));
      onClose(true);
    } catch (e) {
      toast((e as Error).message || t('reviews.toast.postFailed'));
      setPosting(false);
    }
  };

  const del = async () => {
    setConfirm(null);
    setPosting(true);
    try {
      await api.deleteReply(r.id);
      toast(t('reviews.toast.deleted'));
      onClose(true);
    } catch (e) {
      toast((e as Error).message || t('common.toast.deleteFailed'));
      setPosting(false);
    }
  };

  return (
    <>
      <div className="row" style={{ gap: 12 }}>
        <InitialsAvatar name={r.reviewer ?? undefined} />
        <div className="grow">
          <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{r.reviewer ?? t('common.googleUser')}</div>
          <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{timeAgo(r.createdAt)}</div>
        </div>
        {r.rating > 0 && <Stars rating={r.rating} />}
      </div>
      <div style={{ marginTop: 12, fontSize: 'var(--fs-card-title)', lineHeight: 1.5, color: r.comment.trim() ? 'var(--ink)' : 'var(--muted)', whiteSpace: 'pre-wrap' }}>
        {!r.comment.trim() ? t('common.ratingOnly') : showOriginal ? r.comment.trim() : r.displayComment}
      </div>
      {translated && <button className="tbtn" style={{ marginLeft: -12 }} onClick={() => setShowOriginal(!showOriginal)}>{showOriginal ? t('reviews.showTranslation') : t('reviews.showOriginal')}</button>}
      <Gap h={16} />
      <div className="row">
        <div className="grow"><SectionHeader title={t('reviews.yourReply')} /></div>
        <button className="tbtn" onClick={draft} disabled={busy}>
          {drafting ? <span className="spinner" style={{ width: 16, height: 16, borderWidth: 2 }} /> : <Icon name="auto_awesome" fill />}
          {text ? t('reviews.newDraft') : t('reviews.draftWithAi')}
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
          {text.trim() ? t('reviews.saveTemplate') : t('reviews.newTemplate')}
        </button>
      </div>
      <Gap h={8} />
      <textarea id="reply-text" aria-label={t('reviews.yourReply')} className="input" rows={5} maxLength={1500} disabled={posting} value={text} onChange={(e) => setText(e.target.value)} placeholder={t('reviews.placeholder')} />
      <div className="counter">{text.length}/1500</div>
      <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{t('reviews.checkDraft')}</div>
      <Gap h={16} />
      <GradientButton label={r.needsReply ? t('reviews.postReply') : t('reviews.updateReply')} icon="send" busy={posting} onClick={() => setConfirm('post')} disabled={busy || !text.trim()} />
      {!r.needsReply && (
        <div style={{ textAlign: 'center', marginTop: 8 }}>
          <button className="tbtn danger" disabled={busy} onClick={() => setConfirm('delete')}>{t('reviews.deleteReply')}</button>
        </div>
      )}
      {confirm === 'post' && (
        <ConfirmDialog
          title={t('reviews.confirmPost.title')}
          body={t('reviews.confirmPost.body')}
          action={t('reviews.confirmPost.action')}
          onCancel={() => setConfirm(null)}
          onConfirm={post}
        />
      )}
      {confirm === 'delete' && <ConfirmDialog title={t('reviews.confirmDelete.title')} body={t('reviews.confirmDelete.body')} action={t('common.delete')} danger onCancel={() => setConfirm(null)} onConfirm={del} />}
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
  useLang();
  const fb = useFeedback();
  const [del, setDel] = useState<string | null>(null);

  if (fb.error) return <LoadError error={fb.error} onRetry={fb.reload} />;
  if (!fb.data) return <ListSkeleton rows={3} label={t('reviews.private.loading')} />;

  const markRead = async (f: api.Feedback) => {
    if (!f.unread) return;
    await api.markFeedbackRead(f.id).catch(() => {});
    invalidate('feedback', 'dashboard');
  };

  return (
    <>
      <div className="muted" style={{ fontSize: 'var(--fs-body)', padding: '4px 4px 12px' }}>{t('reviews.private.intro')}</div>
      {fb.data.length === 0 && <EmptyState icon="mark_email_unread" title={t('reviews.private.empty.title')} body={t('reviews.private.empty.body')} />}
      <div className="col" style={{ gap: 12 }}>
        {fb.data.map((f) => {
          const phone = (f.contact ?? '').replace(/[^\d+]/g, '');
          const isPhone = phone.replace('+', '').length >= 10;
          return (
            <Card key={f.id} pad={18} border={f.unread ? 'var(--violet200)' : undefined} onClick={() => markRead(f)}>
              <div className="row" style={{ gap: 12 }}>
                <InitialsAvatar name={f.contactName ?? undefined} />
                <div className="grow">
                  <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{f.contactName ?? t('common.customer')}</div>
                  <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{timeAgo(f.createdAt)}</div>
                </div>
                {f.rating ? <Stars rating={f.rating} size={17} /> : null}
                {f.unread && <span style={{ width: 9, height: 9, borderRadius: '50%', background: 'var(--magenta)', marginLeft: 8 }} />}
                <button className="ibtn" style={{ width: 36, height: 36 }} title={t('reviews.private.deleteTip')} onClick={(e) => { e.stopPropagation(); setDel(f.id); }}>
                  <Icon name="delete" size={20} color="var(--muted)" />
                </button>
              </div>
              <div style={{ marginTop: 12, fontSize: 'var(--fs-card-title)', lineHeight: 1.5 }}>"{f.message}"</div>
              {isPhone ? (
                <div className="row" style={{ gap: 8, marginTop: 16 }} onClick={(e) => e.stopPropagation()}>
                  <PillAction icon="chat" label={t('reviews.private.whatsapp')} onClick={() => openWhatsApp(`Hi${f.contactName ? ` ${f.contactName}` : ''}, thank you for your feedback.`, phone)} />
                  <PillAction icon="call" label={t('common.call')} onClick={() => window.open(`tel:${phone}`)} />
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
          title={t('reviews.private.confirmDelete.title')}
          body={t('reviews.private.confirmDelete.body')}
          action={t('common.delete')}
          danger
          onCancel={() => setDel(null)}
          onConfirm={async () => {
            const id = del;
            setDel(null);
            try {
              await api.deleteFeedback(id);
              invalidate('feedback', 'dashboard');
            } catch {
              toast(t('common.toast.deleteFailed'));
            }
          }}
        />
      )}
    </>
  );
}

function VisitList() {
  useLang();
  const v = useVisits();
  if (v.error) return <LoadError error={v.error} onRetry={v.reload} />;
  if (!v.data) return <ListSkeleton rows={3} avatar={false} label={t('reviews.visits.loading')} />;
  return (
    <div className="col" style={{ gap: 12 }}>
      {v.data.length === 0 && <EmptyState icon="qr_code_2" title={t('reviews.visits.empty.title')} body={t('reviews.visits.empty.body')} />}
      {v.data.map((x) => (
        <Card key={x.id} pad={18}>
          <div className="row">
            {x.rating ? <Stars rating={x.rating} /> : <span className="muted">{t('reviews.visits.noRating')}</span>}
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
            <StatusPill label={t('home.kpi.wentToGoogle')} bg="var(--success-soft)" fg="var(--success)" dot />
          ) : x.copied ? (
            <StatusPill label={t('reviews.visits.copied')} bg="var(--violet50)" fg="var(--violet700)" />
          ) : (
            <StatusPill label={t('reviews.visits.unfinished')} bg="var(--violet50)" fg="var(--muted)" />
          )}
        </Card>
      ))}
    </div>
  );
}
