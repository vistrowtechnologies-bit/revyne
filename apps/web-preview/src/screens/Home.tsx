// lib/features/home/home_screen.dart — plus a wider desktop dashboard: key
// numbers, reviews waiting for a reply, Google Score and recent activity.
import { useState, type ReactNode } from 'react';
import { weeklyProgress, weeklyTasks } from '../lib/weekly';
import '../styles.home.css';
import { useActivity, useBusiness, useDashboard, useFeedback, useGoogleReviews, useInsights, usePalette, usePhotos, useProfile, useScheduled, useMediaLink, useReviewRequests, useStore, useUser } from '../store';
import { activityDisplay, cancelScheduled, weekDelta, type DashboardStats } from '../lib/api';
import { clock, count, dayLabel, firstName, greeting, MONTHS, shortDate, timeAgo, whenLabel } from '../lib/format';
import { invalidate } from '../lib/query';
import { DateFilter } from '../components/kit';
import WeeklyIdea from '../components/WeeklyIdea';
import WeeklyTargetsSheet from '../components/WeeklyTargets';
import { completionSteps, progress } from '../lib/completion';
import { useTargets } from '../lib/weeklyTargets';
import { Sheet } from '../ui';
import { postTypeLabel } from '../lib/api';
import { Card, ConfirmDialog, EmptyState, Gap, GradientButton, GradientCard, Icon, IconTile, InitialsAvatar, ScoreRing, StatusPill, Stars, useToast } from '../ui';
import { HomeSkeleton, ListSkeleton, Sk } from '../widgets';
import { ChangeBadge } from '../widgets';
import CountUp from '../components/reactbits/CountUp';
import { lazy, Suspense } from 'react';
import type { Point } from '../charts';

// The chart library loads after Home has drawn; simple bars show until then.
const HeroBars = lazy(() => import('../charts').then((m) => ({ default: m.HeroBars })));
const TrendArea = lazy(() => import('../charts').then((m) => ({ default: m.TrendArea })));

function PlainBars({ data, height }: { data: Point[]; height: number }) {
  const max = Math.max(1, ...data.map((d) => d.value));
  return (
    <div className="bars" style={{ height }}>
      {data.map((x, i) => (
        <div key={i} className={`bar-col${i === data.length - 1 ? ' last' : ''}`}>
          <div className="bar" style={{ height: 6 + (54 * x.value) / max }} />
          <span>{x.label}</span>
        </div>
      ))}
    </div>
  );
}
import { ReconnectCard, isReconnect } from '../components/ReconnectGoogle';
import SpotlightCard from '../components/reactbits/SpotlightCard';

export default function HomeScreen() {
  const s = useStore();
  const b = useBusiness();
  const user = useUser();
  const stats = useDashboard();
  const gIns = useInsights({ days: 28 });
  const gRev = useGoogleReviews();
  const needsReconnect = b.isVerified && (isReconnect(gIns.error) || isReconnect(gRev.error));
  const name = firstName(user.user_metadata?.full_name as string | undefined);

  return (
    <div className="page home wide">
      <div className="row home-head">
        <div className="grow" style={{ minWidth: 0 }}>
          <h1 className="h-medium">{name ? `${greeting()}, ${name}` : greeting()}</h1>
          <div className="row" style={{ gap: 6, marginTop: 6, flexWrap: 'wrap' }}>
            {/* Icon and text stay together; a long line wraps inside its own box instead of leaving the icon alone. */}
            <span className="row" style={{ gap: 6, minWidth: 0, alignItems: 'flex-start', flex: '0 1 auto' }}>
              <Icon name="storefront" size={18} color="var(--muted)" style={{ marginTop: 2 }} />
              <span className="muted" style={{ fontSize: 'var(--fs-card-title)', minWidth: 0, lineHeight: 1.35 }}>{[b.name, b.category, b.city].filter(Boolean).join(' · ')}</span>
            </span>
            {b.isVerified ? <StatusPill label="On Google" bg="var(--success-soft)" fg="var(--success)" dot /> : <StatusPill label="Not connected" bg="var(--amber-soft)" fg="var(--amber-ink)" dot />}
          </div>
        </div>
        <div className="row show-wide-flex" style={{ gap: 8 }}>
          <button className="btn-primary" onClick={() => s.go('get-reviews')}><Icon name="qr_code_2" />Ask for reviews</button>
          <button className="obtn" style={{ width: 'auto', minHeight: 44, padding: '0 18px', fontSize: 'var(--fs-card-title)' }} onClick={() => s.go('report')}>
            <Icon name="description" />Monthly report
          </button>
        </div>
      </div>
      <Gap h={24} />
      {needsReconnect && <><ReconnectCard /><Gap h={16} /></>}

      {stats.data ? (
        <Dashboard stats={stats.data} verified={b.isVerified} />
      ) : stats.error ? (
        <div className="col" style={{ gap: 12 }}>
          <EmptyState icon="cloud_off" title="Couldn't load your numbers" body="Please try again." />
          <div style={{ textAlign: 'center' }}><button className="tbtn" onClick={stats.reload}><Icon name="refresh" />Try again</button></div>
        </div>
      ) : (
        <HomeSkeleton />
      )}
    </div>
  );
}

function Dashboard({ stats: d, verified }: { stats: DashboardStats; verified: boolean }) {
  const s = useStore();
  const lastMonth = new Date(new Date().getFullYear(), new Date().getMonth() - 1, 1);
  return (
    <>
      {verified ? <GoogleKpis /> : <PageKpis d={d} />}
      <Gap h={20} />
      <WeekStrip stats={d} verified={verified} />
      <div className="home-grid">
        <div className="span-7 col" style={{ gap: 20 }}>
          {/* One-column layouts (phones, and up to 1150 px): the to-do comes first. */}
          <div className="week-early"><ThisWeek stats={d} verified={verified} /></div>
          <WeekHero stats={d} />
          {verified ? <NeedsReply /> : <ConnectCard />}
          {verified && <GooglePerformance />}
          {verified && <WeeklyIdea />}
          {verified && <NextPost />}
          <RecentActivity />
          <CompleteProfile verified={verified} />
        </div>
        <div className="span-5 col" style={{ gap: 20 }}>
          {/* Two-column layout (> 1150 px): top of the right column. */}
          <div className="week-late"><ThisWeek stats={d} verified={verified} /></div>
          {verified && <ScorePeek />}
          <Section title="Customer actions">
            <div className="row" style={{ gap: 12, alignItems: 'stretch' }}>
              <QuickAction icon="qr_code_2" label="Share QR" onClick={() => s.go('get-reviews')} />
              <QuickAction icon="send" label={'Ask on\nWhatsApp'} onClick={() => s.go('get-reviews')} />
              <QuickAction icon="forum" label="Messages" onClick={() => s.go('reviews', 'tab=private')} />
            </div>
          </Section>
          <PrivateMessages unread={d.unreadFeedback} />
          <Section title="Reports">
            <Card pad={18} onClick={() => s.go('report')}>
              <div className="row" style={{ gap: 16 }}>
                <IconTile icon="description" />
                <div className="grow">
                  <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{MONTHS[lastMonth.getMonth()]} {lastMonth.getFullYear()} report</div>
                  <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 2 }}>Views, calls, reviews and more — share as PDF</div>
                </div>
                <Icon name="chevron_right" color="var(--muted)" />
              </div>
            </Card>
          </Section>
        </div>
      </div>
    </>
  );
}

function Section({ title, action, onAction, children }: { title: string; action?: string; onAction?: () => void; children: ReactNode }) {
  return (
    <div className="col">
      <div className="section-row" style={{ minHeight: 28, marginBottom: 8 }}>
        <span className="section">{title}</span>
        {action && <button className="tbtn" style={{ padding: '4px 8px' }} onClick={onAction}>{action}<Icon name="chevron_right" /></button>}
      </div>
      {children}
    </div>
  );
}

// ── Key numbers ─────────────────────────────────────────────────────────────

function Kpi({ icon, label, value, sub, onClick, badge }: { icon: string; label: string; value: ReactNode; sub?: ReactNode; onClick?: () => void; badge?: ReactNode }) {
  return (
    <Card pad={16} onClick={onClick} className="kpi">
      <IconTile icon={icon} size={36} fill={icon === 'star'} />
      <div className="kpi-num" style={{ marginTop: 14 }}>
        <span style={{ fontSize: 30, fontWeight: 800, lineHeight: 1.1 }}>{value}</span>
        {badge}
      </div>
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', fontWeight: 600, marginTop: 4 }}>{label}</div>
      {sub && <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 2 }}>{sub}</div>}
    </Card>
  );
}

const dash = <span className="muted">–</span>;

function GoogleKpis() {
  const s = useStore();
  const gr = useGoogleReviews();
  const ins = useInsights({ days: 28 });
  const fb = useFeedback();
  const waiting = gr.data?.reviews.filter((r) => r.needsReply).length;
  const unread = fb.data?.filter((f) => f.unread).length ?? 0;
  const t = ins.data?.totals;
  const p = ins.data?.previous;
  return (
    <div className="kpis">
      <Kpi
        icon="star"
        label="Google rating"
        value={gr.data?.averageRating != null ? <>{gr.data.averageRating.toFixed(1)} <span style={{ fontSize: 'var(--fs-section)', color: 'var(--star)' }}>★</span></> : dash}
        sub={gr.data ? `${gr.data.totalCount} review${gr.data.totalCount === 1 ? '' : 's'}` : gr.error ? 'Not available' : ' '}
        onClick={() => s.go('reviews', 'tab=google')}
      />
      <Kpi
        icon="rate_review"
        label="Waiting for a reply"
        value={waiting ?? dash}
        sub={unread > 0 ? `+ ${unread} private message${unread === 1 ? '' : 's'}` : 'Google reviews'}
        onClick={() => s.go('reviews', 'tab=google')}
      />
      <Kpi
        icon="visibility"
        label="Profile views"
        value={t ? <CountUp to={t.views} separator="," duration={1} trigger="load" /> : dash}
        sub="Last 28 days on Google"
        badge={t && p ? <ChangeBadge now={t.views} before={p.views} /> : undefined}
        onClick={() => s.go('stats')}
      />
      <Kpi
        icon="call"
        label="Calls & directions"
        value={t ? <CountUp to={t.calls + t.directions} duration={1} trigger="load" /> : dash}
        sub={t ? `${count(t.calls, 'call')} · ${count(t.directions, 'direction')}` : 'Last 28 days'}
        badge={t && p ? <ChangeBadge now={t.calls + t.directions} before={p.calls + p.directions} /> : undefined}
        onClick={() => s.go('stats')}
      />
    </div>
  );
}

/** Before Google is linked: numbers from the RevYne review page. */
function PageKpis({ d }: { d: DashboardStats }) {
  const s = useStore();
  return (
    <div className="kpis">
      <Kpi icon="visibility" label="Review page visits" value={d.visits7d} sub="This week" onClick={() => s.go('reviews', 'tab=visits')} />
      <Kpi icon="open_in_new" label="Went to Google" value={d.google7d} sub={weekDelta(d.google7d, d.googlePrev7d)} onClick={() => s.go('reviews', 'tab=visits')} />
      <Kpi icon="star" label="Average rating" value={d.avgRating30d != null ? d.avgRating30d.toFixed(1) : dash} sub="Last 30 days" />
      <Kpi icon="forum" label="Unread messages" value={d.unreadFeedback} sub="Private, only you see these" onClick={() => s.go('reviews', 'tab=private')} />
    </div>
  );
}

// ── Sections ────────────────────────────────────────────────────────────────

function NeedsReply() {
  const s = useStore();
  const gr = useGoogleReviews();
  const waiting = gr.data?.reviews.filter((r) => r.needsReply) ?? [];
  return (
    <Section title="Needs your reply" action={waiting.length > 0 ? 'See all' : 'Reviews'} onAction={() => s.go('reviews', 'tab=google')}>
      {gr.error ? (
        <EmptyState icon="reviews" title="Reviews aren't available right now" body={gr.error.message} />
      ) : !gr.data ? (
        <ListSkeleton rows={2} />
      ) : waiting.length === 0 ? (
        <Card pad={18}>
          <div className="row" style={{ gap: 14 }}>
            <IconTile icon="task_alt" bg="var(--success-soft)" fg="var(--success)" />
            <div>
              <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>All caught up</div>
              <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>You've replied to every recent Google review.</div>
            </div>
          </div>
        </Card>
      ) : (
        <Card pad={0} className="flat">
          {waiting.slice(0, 3).map((r, i) => (
            <div key={r.id}>
              {i > 0 && <hr className="divider" style={{ marginLeft: 72 }} />}
              <button className="list-row tap" style={{ alignItems: 'flex-start' }} onClick={() => s.go('reviews', 'tab=google')}>
                <InitialsAvatar name={r.reviewer ?? undefined} size={40} />
                <div className="grow" style={{ minWidth: 0 }}>
                  {/* Name and age on one line, stars below, so a long name is not cut to a few letters on phones. */}
                  <div className="row" style={{ gap: 8 }}>
                    <span className="grow ellipsis" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{r.reviewer ?? 'Google user'}</span>
                    <span className="muted" style={{ fontSize: 'var(--fs-chip)', flexShrink: 0 }}>{timeAgo(r.createdAt)}</span>
                  </div>
                  {r.rating > 0 && <div style={{ marginTop: 2 }}><Stars rating={r.rating} size={15} /></div>}
                  <div className="muted clamp" style={{ WebkitLineClamp: 2, fontSize: 'var(--fs-body)', marginTop: 2 }}>{r.displayComment || 'Rating only — no written review.'}</div>
                </div>
                <span className="row" style={{ gap: 4, color: 'var(--violet)', fontWeight: 800, fontSize: 'var(--fs-body)', paddingTop: 2, flexShrink: 0 }}>
                  <Icon name="auto_awesome" fill size={16} />Reply
                </span>
              </button>
            </div>
          ))}
        </Card>
      )}
    </Section>
  );
}

// ── This week's post idea (AI draft; nothing is posted until the owner confirms) ──

type PerfRange = '7' | '28' | '90';
const PERF_RANGES: { value: PerfRange; label: string }[] = [
  { value: '7', label: 'Last 7 days' },
  { value: '28', label: 'Last 28 days' },
  { value: '90', label: 'Last 90 days' },
];

/** Build order step 2: Google's performance with a date filter. 28 days reuses the KPI data;
 *  7 and 90 are fetched from Google only when the owner picks them. */
function GooglePerformance() {
  const s = useStore();
  const [range, setRange] = useState<PerfRange>('28');
  const q = useInsights({ days: Number(range) });
  const v = q.data;
  const points: Point[] = (v?.daily ?? []).map((d) => ({ label: shortDate(d.date), title: shortDate(d.date), value: d.views, lines: [`${d.views} view${d.views === 1 ? '' : 's'} on Google`] }));
  return (
    <Section title="Google performance" action="Full stats" onAction={() => s.go('stats')}>
      <Card pad={18}>
        <div className="row" style={{ gap: 8, alignItems: 'flex-start' }}>
          <div className="grow">
            <div className="muted" style={{ fontSize: 'var(--fs-chip)', fontWeight: 600 }}>Profile views</div>
            <div className="row" style={{ gap: 8, alignItems: 'baseline' }}>
              <span style={{ fontSize: 28, fontWeight: 800 }}>{v ? v.totals.views.toLocaleString('en-IN') : '–'}</span>
              {v && <ChangeBadge now={v.totals.views} before={v.previous.views} />}
            </div>
          </div>
          <DateFilter title="Date filter" options={PERF_RANGES} value={range} onChange={setRange} />
        </div>
        {q.error && !v ? (
          <div className="muted" style={{ fontSize: 'var(--fs-body)', padding: '12px 0' }}>{q.error.message || "Couldn't load Google stats."} <button className="tbtn" onClick={q.reload}>Try again</button></div>
        ) : !v ? (
          <Sk h={160} r={12} style={{ marginTop: 12 }} />
        ) : (
          <>
            <Suspense fallback={<Sk h={160} r={12} style={{ marginTop: 12 }} />}>
              <div style={{ marginTop: 8 }}><TrendArea data={points} height={160} ariaLabel={`Profile views per day, ${PERF_RANGES.find((r) => r.value === range)?.label.toLowerCase()}`} /></div>
            </Suspense>
            <div className="perf-totals">
              <span><b>{v.totals.calls}</b> call{v.totals.calls === 1 ? '' : 's'}</span>
              <span><b>{v.totals.directions}</b> direction{v.totals.directions === 1 ? '' : 's'}</span>
              <span><b>{v.totals.websiteClicks}</b> website click{v.totals.websiteClicks === 1 ? '' : 's'}</span>
            </div>
            <div className="trust">From your Google profile. Numbers run 2 to 3 days behind.</div>
          </>
        )}
      </Card>
    </Section>
  );
}

/** Build order step 2: the next scheduled post. Approve-first: a post is only scheduled after the
 *  owner confirmed it, so this shows when it goes out, never an auto-post countdown. */
function NextPost() {
  const s = useStore();
  const toast = useToast();
  const q = useScheduled();
  const [confirm, setConfirm] = useState(false);
  const [busy, setBusy] = useState(false);
  const next = q.data?.find((x) => x.status === 'pending' || x.status === 'publishing');
  const photo = useMediaLink(next?.mediaPath);
  if (!q.data) return null;
  const failed = q.data.filter((x) => x.status === 'failed').length;
  const cancel = async () => {
    if (!next) return;
    setBusy(true);
    try {
      await cancelScheduled(next.id);
      invalidate('scheduled', 'profile', 'activity');
      toast('Scheduled post cancelled.');
    } catch (e) {
      toast((e as Error).message || 'Could not cancel right now. Please try again.');
    } finally {
      setBusy(false);
      setConfirm(false);
    }
  };
  return (
    <Section title="Next post" action="All posts" onAction={() => s.go('posts')}>
      <Card pad={18}>
        {next ? (
          <>
            <div className="row" style={{ gap: 14, alignItems: 'flex-start' }}>
              {photo.data ? <div className="post-thumb"><img src={photo.data} alt="" /></div> : <IconTile icon="event_available" />}
              <div className="grow" style={{ minWidth: 0 }}>
                <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
                  <StatusPill label={next.status === 'publishing' ? 'Posting now' : 'Scheduled'} bg="var(--violet50)" fg="var(--violet700)" dot />
                  <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{postTypeLabel(next.type)}</span>
                </div>
                <div style={{ fontWeight: 700, fontSize: 'var(--fs-body)', color: 'var(--amber-ink)', marginTop: 6 }}>Scheduled for {whenLabel(next.publishAt)}</div>
                {next.title && <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)', marginTop: 4 }}>{next.title}</div>}
                <div className="clamp" style={{ WebkitLineClamp: 2, fontSize: 'var(--fs-body)', marginTop: 4 }}>{next.summary}</div>
              </div>
            </div>
            <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 10 }}>You approved this post when you scheduled it. Cancel it any time before it goes out.</div>
            {next.status === 'pending' && (
              <div className="row" style={{ gap: 8, marginTop: 12 }}>
                <button className="btn-card" onClick={() => s.go('new-post', `edit=${next.id}`)}><Icon name="edit" />Edit</button>
                <button className="btn-card danger" disabled={busy} onClick={() => setConfirm(true)}>Cancel</button>
              </div>
            )}
          </>
        ) : (
          <div className="row" style={{ gap: 14 }}>
            <IconTile icon="edit_note" />
            <div className="grow">
              <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>Nothing scheduled</div>
              <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>A weekly post keeps your profile fresh on Google.</div>
            </div>
            <button className="tbtn" onClick={() => s.go('new-post')}>Create</button>
          </div>
        )}
        {failed > 0 && (
          <button className="row next-failed" onClick={() => s.go('posts', 'tab=not_posted')}>
            <Icon name="info" size={18} color="var(--danger)" />
            <span className="grow">{failed} post{failed === 1 ? '' : 's'} couldn't be published in the last 7 days</span>
            <Icon name="chevron_right" size={18} color="var(--muted)" />
          </button>
        )}
      </Card>
      {confirm && (
        <ConfirmDialog title="Cancel this scheduled post?" body="It won't be posted on Google." action="Cancel post" danger onCancel={() => setConfirm(false)} onConfirm={cancel} />
      )}
    </Section>
  );
}

/** D2 "This week": a short checklist from data Home already loads (no extra Google calls). */
/** This week's to-do tasks and progress, from data Home already loads (shared by the card and the strip). */
function useWeek(_d: DashboardStats, verified: boolean) {
  const gr = useGoogleReviews();
  const act = useActivity();
  const req = useReviewRequests();
  const [targets, saveTargets] = useTargets();
  const tasks = weeklyTasks({
    now: new Date(),
    verified,
    reviewsWaiting: verified ? (gr.data ? gr.data.reviews.filter((r) => r.needsReply).length : gr.error ? 0 : null) : null,
    requests: req.data ? req.data.map((r) => r.createdAt) : req.error ? [] : null,
    activity: act.data ? act.data.map((a) => ({ kind: a.kind, at: a.at })) : act.error ? [] : null,
    targets,
  });
  return { tasks, p: weeklyProgress(tasks), targets, saveTargets };
}

/** Calm progress strip above the tab bar (phones, SCREEN_BRIEF Blinkit and Zepto 6): "3 of 5 done this week".
 *  Tapping scrolls to the to-do; the cross hides it for the rest of the week. No pressure, no countdown. */
function WeekStrip({ stats, verified }: { stats: DashboardStats; verified: boolean }) {
  const { p } = useWeek(stats, verified);
  const now = new Date();
  const monday = new Date(now.getFullYear(), now.getMonth(), now.getDate() - ((now.getDay() + 6) % 7));
  const key = `${monday.getFullYear()}-${monday.getMonth() + 1}-${monday.getDate()}`;
  const [hidden, setHidden] = useState(() => {
    try { return localStorage.getItem('weekStripHidden') === key; } catch { return false; }
  });
  const [open, setOpen] = useState(false);
  if (hidden || p.loading || p.done >= p.total) return null;
  const hide = () => {
    setHidden(true);
    try { localStorage.setItem('weekStripHidden', key); } catch { /* the strip just comes back next visit */ }
  };
  const go = () => setOpen(true);
  return (
    <div className="week-strip" role="region" aria-label="This week's progress">
      <button className="ws-main" onClick={go}>
        <span className="ws-line"><b>{p.done} of {p.total} done this week</b><span className="ws-more">See what's left</span></span>
        <span className="ws-bar" aria-hidden><span style={{ width: `${(p.done / p.total) * 100}%` }} /></span>
      </button>
      <button className="ibtn" aria-label="Hide for this week" onClick={hide}><Icon name="close" size={18} /></button>
      {open && (
        <Sheet label="Weekly to-do" onClose={() => setOpen(false)}>
          <ThisWeek stats={stats} verified={verified} onNavigate={() => setOpen(false)} />
        </Sheet>
      )}
    </div>
  );
}

function ThisWeek({ stats: d, verified, onNavigate }: { stats: DashboardStats; verified: boolean; onNavigate?: () => void }) {
  const s = useStore();
  const { tasks, p, targets, saveTargets } = useWeek(d, verified);
  const [editing, setEditing] = useState(false);
  const firstOpen = tasks.find((t) => t.done === false)?.key; // one strong action per card: only the first open task
  return (
    <Section title="Weekly to-do">
      <Card pad="14px 0 6px">
        <div style={{ padding: '0 16px 10px' }}>
          <div className="row" style={{ gap: 8 }}>
            <span className="grow" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{p.loading ? 'Checking…' : `${p.done} of ${p.total} done`}</span>
            <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>Last 7 days</span>
            <button className="tbtn" style={{ padding: '4px 8px' }} onClick={() => setEditing(true)}>Targets</button>
          </div>
          <div className="week-bar" role="progressbar" aria-valuemin={0} aria-valuemax={p.total} aria-valuenow={p.done} aria-label="Weekly to-do: tasks done">
            <span style={{ width: `${(p.done / p.total) * 100}%` }} />
          </div>
        </div>
        {tasks.map((t) => (
          <div key={t.key} className={`week-row${t.done ? ' done' : ''}`}>
            <Icon name={t.done ? 'check_circle' : t.done === null ? 'pending' : 'radio_button_unchecked'} fill={!!t.done} size={22} color={t.done ? 'var(--success)' : 'var(--outline)'} />
            <div className="grow" style={{ minWidth: 0 }}>
              <div className="week-title">{t.title}</div>
              <div className="muted ellipsis" style={{ fontSize: 'var(--fs-chip)' }}>{t.detail}</div>
              {t.count != null && t.key !== 'connect' && <div className="week-mini" aria-hidden><span style={{ width: `${Math.min(100, (t.count / t.target) * 100)}%` }} /></div>}
            </div>
            {!t.done && (
              <button className={`${t.key === firstOpen ? 'btn-card' : 'tbtn'} week-go`} onClick={() => { onNavigate?.(); s.go(t.action.route, t.action.query); }}>
                {t.action.label}
              </button>
            )}
          </div>
        ))}
      </Card>
      {editing && <WeeklyTargetsSheet targets={targets} onSave={saveTargets} onClose={() => setEditing(false)} />}
    </Section>
  );
}

function ScorePeek() {
  const s = useStore();
  const p = useProfile();
  if (p.error) return null;
  const v = p.data;
  return (
    <Section title="Google Score" action="Improve" onAction={() => s.go('google')}>
      <Card pad={18} onClick={() => s.go('google')}>
        {!v ? (
          <div className="row" style={{ gap: 16 }}>
            <Sk w={64} h={64} r={32} />
            <div className="grow col" style={{ gap: 8 }}><Sk w="70%" h={15} /><Sk w="40%" h={12} /></div>
          </div>
        ) : (
          <>
            <div className="row" style={{ gap: 16 }}>
              <ScoreRing score={v.score} size={64} />
              <div className="grow">
                <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{v.score >= 80 ? 'Strong profile' : v.score >= 55 ? 'Good — a few quick wins left' : 'Room to grow'}</div>
                <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{v.tasks.length ? `${v.tasks.length} way${v.tasks.length === 1 ? '' : 's'} to improve` : 'Nothing left to fix'}</div>
              </div>
            </div>
            {v.tasks.slice(0, 2).map((t) => (
              <div key={t.key} className="row" style={{ gap: 10, marginTop: 12 }}>
                <span style={{ padding: '2px 8px', background: 'var(--success-soft)', color: 'var(--success)', fontWeight: 800, fontSize: 'var(--fs-chip)', borderRadius: 999 }}>+{t.max - t.earned}</span>
                <span className="ellipsis" style={{ fontWeight: 700, fontSize: 'var(--fs-body)' }}>{t.label}</span>
              </div>
            ))}
          </>
        )}
      </Card>
    </Section>
  );
}

function ConnectCard() {
  const s = useStore();
  return (
    <Card>
      <div className="row" style={{ gap: 12 }}>
        <IconTile icon="lock" />
        <span style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>Google reviews & insights</span>
      </div>
      <div className="muted" style={{ fontSize: 'var(--fs-card-title)', margin: '12px 0 16px' }}>
        Unlock your Google reviews, AI replies you approve, and calls, directions and search insights by connecting your Google Business Profile.
      </div>
      <GradientButton label="Connect Google Profile" icon="link" onClick={() => s.go('google')} />
    </Card>
  );
}

function PrivateMessages({ unread }: { unread: number }) {
  const s = useStore();
  const fb = useFeedback();
  const items = (fb.data ?? []).slice(0, 2);
  if (!fb.data || items.length === 0) return null;
  return (
    <Section title={unread > 0 ? `Private messages · ${unread} new` : 'Private messages'} action="All" onAction={() => s.go('reviews', 'tab=private')}>
      <Card pad={0} className="flat">
        {items.map((f, i) => (
          <div key={f.id}>
            {i > 0 && <hr className="divider" style={{ marginLeft: 72 }} />}
            <button className="list-row tap" style={{ alignItems: 'flex-start' }} onClick={() => s.go('reviews', 'tab=private')}>
              <InitialsAvatar name={f.contactName ?? undefined} size={40} />
              <div className="grow" style={{ minWidth: 0 }}>
                <div className="row" style={{ gap: 8 }}>
                  <span className="ellipsis" style={{ fontWeight: f.unread ? 800 : 700, fontSize: 'var(--fs-card-title)' }}>{f.contactName ?? 'Customer'}</span>
                  <span className="grow" />
                  <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{timeAgo(f.createdAt)}</span>
                  {f.unread && <span style={{ width: 8, height: 8, borderRadius: '50%', background: 'var(--magenta)' }} />}
                </div>
                <div className="muted clamp" style={{ WebkitLineClamp: 2, fontSize: 'var(--fs-body)', marginTop: 2 }}>"{f.message}"</div>
              </div>
            </button>
          </div>
        ))}
      </Card>
    </Section>
  );
}

function RecentActivity() {
  const s = useStore();
  const q = useActivity();
  const items = (q.data ?? []).slice(0, 4);
  if (!q.data) return null;
  return (
    <Section title="Recent activity" action={items.length ? 'Activity log' : undefined} onAction={() => s.go('activity')}>
      {items.length === 0 ? (
        <Card pad={18}>
          <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>Replies, profile edits, posts and photos you make through RevYne will show up here.</div>
        </Card>
      ) : (
        <Card pad="6px 0">
          {items.map((e, i) => {
            const [icon, text] = activityDisplay(e.kind, e.detail);
            return (
              <div key={i} className="row" style={{ gap: 12, padding: '10px 16px' }}>
                <IconTile icon={icon} size={34} />
                {/* Title may wrap and the date sits under it, so a long title is not cut on phones. */}
                <div className="grow" style={{ minWidth: 0 }}>
                  <div style={{ fontWeight: 700, fontSize: 'var(--fs-body)', lineHeight: 1.35 }}>{text}</div>
                  <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{dayLabel(e.at)} · {clock(e.at)}</div>
                </div>
              </div>
            );
          })}
        </Card>
      )}
    </Section>
  );
}

// ── Hero + quick actions (unchanged from the app) ───────────────────────────

function WeekHero({ stats: d }: { stats: DashboardStats }) {
  const s = useStore();
  const wd = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
  const up = d.google7d >= d.googlePrev7d;
  return (
    <GradientCard onClick={() => s.go('reviews', 'tab=visits')}>
      <div className="row">
        <span style={{ color: '#fff', fontWeight: 800, fontSize: 'var(--fs-chip)', letterSpacing: 1 }}>THIS WEEK</span>
        <div className="grow" />
        {(d.google7d > 0 || d.googlePrev7d > 0) && (
          <span className="row" style={{ gap: 4, padding: '5px 10px', background: 'rgba(255,255,255,.18)', borderRadius: 999, fontWeight: 700, fontSize: 'var(--fs-chip)' }}>
            <Icon name={up ? 'trending_up' : 'trending_down'} size={16} />
            {weekDelta(d.google7d, d.googlePrev7d)}
          </span>
        )}
      </div>
      <Gap h={8} />
      <div className="row" style={{ alignItems: 'flex-end', gap: 10 }}>
        <span style={{ fontSize: 52, fontWeight: 800, lineHeight: 1 }}><CountUp to={d.google7d} duration={1.2} trigger="load" /></span>
        <span style={{ fontSize: 'var(--fs-section)', fontWeight: 700, paddingBottom: 6 }}>went to Google</span>
      </div>
      <Gap h={24} />
      {(() => {
        const week: Point[] = d.daily.map((x) => ({
          label: wd[x.day.getDay()],
          title: `${['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][x.day.getDay()]} ${x.day.getDate()} ${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][x.day.getMonth()]}`,
          value: x.visits,
          lines: [`${x.visits} review page visit${x.visits === 1 ? '' : 's'}`, `${x.google} went to Google`],
        }));
        return (
          <Suspense fallback={<PlainBars data={week} height={96} />}>
            <HeroBars height={96} ariaLabel="Review page visits per day this week" data={week} />
          </Suspense>
        );
      })()}
      <Gap h={16} />
      <div style={{ height: 1, background: 'rgba(255,255,255,.22)' }} />
      <Gap h={12} />
      <div className="row" style={{ gap: 8, fontWeight: 700 }}>
        <Icon name="visibility" size={18} />
        <span className="grow"><CountUp to={d.visits7d} duration={1.2} trigger="load" /> review page visits</span>
        {d.avgRating30d != null && (
          <>
            <Icon name="star" fill size={18} color="var(--star)" />
            <span style={{ fontWeight: 800 }}>{d.avgRating30d.toFixed(1)}</span>
          </>
        )}
      </div>
      {d.visitsTotal === 0 && <div style={{ color: '#fff', marginTop: 8 }}>Share your QR code to start getting visits.</div>}
    </GradientCard>
  );
}

function QuickAction({ icon, label, onClick }: { icon: string; label: string; onClick: () => void }) {
  const p = usePalette();
  return (
    <SpotlightCard
      theme="light"
      spotlightColor={p.primary}
      intensity={0.12}
      spotlightSize={180}
      flare={false}
      className="card tap qa-spot"
      role="button"
      tabIndex={0}
      onClick={onClick}
      onKeyDown={(e) => e.key === 'Enter' && onClick()}
    >
      <div style={{ display: 'flex', justifyContent: 'center' }}><IconTile icon={icon} size={48} /></div>
      <div style={{ marginTop: 10, fontWeight: 700, fontSize: 'var(--fs-body)', lineHeight: 1.25, whiteSpace: 'pre-line' }}>{label}</div>
    </SpotlightCard>
  );
}

/** "Complete your profile": 6 segments, "x of 6 steps, Next: ...", hidden once everything is done. */
function CompleteProfile({ verified }: { verified: boolean }) {
  const s = useStore();
  const b = useBusiness();
  const profile = useProfile();
  const photos = usePhotos();
  // Wait for the data so the bar does not flash steps that turn out to be done.
  if (verified && (!profile.data || !photos.data)) return null;
  const steps = completionSteps({
    linked: verified,
    profile: profile.data?.profile ?? null,
    products: b.products.length,
    photos: photos.data?.total,
  });
  const p = progress(steps);
  if (p.complete || !p.next) return null;
  const next = p.next;
  return (
    <Card pad={18}>
      <div className="row" style={{ gap: 12 }}>
        <div className="grow" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>Complete your profile</div>
        <span className="post-count">{p.done} of {p.total}</span>
      </div>
      <div className="complete-bar" role="progressbar" aria-valuemin={0} aria-valuemax={p.total} aria-valuenow={p.done} aria-label="Profile steps done">
        {steps.map((st) => <span key={st.key} className={st.done ? 'on' : ''} />)}
      </div>
      <div className="row" style={{ gap: 12, marginTop: 10 }}>
        <div className="grow muted" style={{ fontSize: 'var(--fs-body)' }}>Next: {next.label}</div>
        <button className="btn-card" onClick={() => s.go(next.route, next.query)}>Do it</button>
      </div>
    </Card>
  );
}
