// Reports (SCREEN_BRIEF "Drawer pages: Reports"): a month summary as a row of KPI cards, Growth and Performance tabs,
// bar charts and a daily line chart with a filter, and Download PDF in the header. Opens on last month.
// Every number is what Google or RevYne reported for that month; nothing is estimated.
import { lazy, Suspense, useState, type ReactNode } from 'react';
import { useInsights, useReport } from '../store';
import type { MonthlyReport } from '../lib/api';
import { isoDate } from '../lib/api';
import { MONTHS, monthLabel, shortDate } from '../lib/format';
import { downloadReport } from '../lib/pdf';
import { barShare } from '../lib/reportBars';
import { DateFilter, FilterChips, PageHead } from '../components/kit';
import { Card, EmptyState, Gap, Icon, useToast } from '../ui';
import { ChangeBadge, LoadError, Sk, StatsSkeleton } from '../widgets';
import '../components/kit/kit.css';

const TrendArea = lazy(() => import('../charts').then((m) => ({ default: m.TrendArea })));

type Tab = 'growth' | 'performance';
type Metric = 'views' | 'actions';

export default function ReportScreen() {
  const toast = useToast();
  const now = new Date();
  const thisMonth = new Date(now.getFullYear(), now.getMonth(), 1);
  const oldest = new Date(now.getFullYear(), now.getMonth() - 17, 1);
  const [month, setMonth] = useState(new Date(now.getFullYear(), now.getMonth() - 1, 1));
  const [tab, setTab] = useState<Tab>('growth');
  const [sharing, setSharing] = useState(false);
  const q = useReport(month);
  const isThis = month.getTime() === thisMonth.getTime();
  const shift = (by: number) => setMonth(new Date(month.getFullYear(), month.getMonth() + by, 1));

  const download = async () => {
    if (!q.data) return;
    setSharing(true);
    try {
      await downloadReport(q.data);
    } catch {
      toast('Could not create the PDF. Please try again.');
    } finally {
      setSharing(false);
    }
  };

  return (
    <div className="page report-page">
      <PageHead
        title="Reports"
        subtitle={<div className="muted" style={{ fontSize: 'var(--fs-card-title)', marginTop: 6 }}>How your profile and reviews did, month by month.</div>}
        action={
          <button className="btn-primary" disabled={!q.data || sharing} onClick={download}>
            {sharing ? <span className="spinner" style={{ width: 18, height: 18, borderWidth: 2 }} /> : <Icon name="download" />}Download PDF
          </button>
        }
      />
      <Gap h={16} />
      <Card pad={4}>
        <div className="row">
          <button className="ibtn" title="Previous month" disabled={month <= oldest} onClick={() => shift(-1)}><Icon name="chevron_left" /></button>
          <div className="grow" style={{ textAlign: 'center' }}>
            <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{monthLabel(month)}</div>
            {isThis && <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>So far this month</div>}
          </div>
          <button className="ibtn" title="Next month" disabled={month >= thisMonth} onClick={() => shift(1)}><Icon name="chevron_right" /></button>
        </div>
      </Card>
      <Gap h={16} />
      {q.data ? (
        <Content r={q.data} tab={tab} setTab={setTab} />
      ) : q.error ? (
        <LoadError title="Couldn't load the report" error={q.error} onRetry={q.reload} />
      ) : (
        <StatsSkeleton />
      )}
    </div>
  );
}

/** One horizontal bar per row, drawn against the largest value in its group (plain CSS, so it reads without a library). */
function Bars({ title, icon, rows, note }: { title: string; icon: string; rows: { label: string; value: number }[]; note?: string }) {
  const shares = barShare(rows.map((r) => r.value));
  return (
    <Card pad="14px 16px 12px">
      <div className="row" style={{ gap: 8 }}>
        <Icon name={icon} fill={icon === 'star'} size={20} color="var(--violet)" />
        <span style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{title}</span>
      </div>
      <Gap h={8} />
      <div className="rbars">
        {rows.map((r, i) => (
          <div key={r.label} className="rbar">
            <span className="rbar-label">{r.label}</span>
            <span className="rbar-track" aria-hidden><span style={{ width: `${shares[i]}%` }} /></span>
            <b className="rbar-value">{r.value.toLocaleString('en-IN')}</b>
          </div>
        ))}
      </div>
      {note && <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 6 }}>{note}</div>}
    </Card>
  );
}

function Kpi({ label, value, now, before }: { label: string; value: string; now?: number; before?: number | null }) {
  return (
    <Card pad={14} className="rkpi">
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', fontWeight: 600 }}>{label}</div>
      <div className="kpi-num" style={{ marginTop: 6 }}>
        <span style={{ fontSize: 28, fontWeight: 800, lineHeight: 1.1 }}>{value}</span>
        {now != null && before != null && <ChangeBadge now={now} before={before} />}
      </div>
    </Card>
  );
}

function Content({ r, tab, setTab }: { r: MonthlyReport; tab: Tab; setTab: (t: Tab) => void }) {
  const g = r.google;
  const pg = r.previousGoogle;
  const nothing = !g && !r.reviews && r.pageVisits == null && r.postsPublished == null;

  // Month summary: the figures people ask about first. Only cards with real data are shown.
  const kpis: ReactNode[] = [];
  if (g) {
    kpis.push(<Kpi key="v" label="Profile views" value={g.views.toLocaleString('en-IN')} now={g.views} before={pg?.views} />);
    kpis.push(<Kpi key="c" label="Calls" value={`${g.calls}`} now={g.calls} before={pg?.calls} />);
    kpis.push(<Kpi key="d" label="Directions" value={`${g.directions}`} now={g.directions} before={pg?.directions} />);
    kpis.push(<Kpi key="w" label="Website clicks" value={`${g.websiteClicks}`} now={g.websiteClicks} before={pg?.websiteClicks} />);
  }
  if (r.reviews) {
    kpis.push(<Kpi key="r" label="New Google reviews" value={`${r.reviews.received}`} />);
    kpis.push(<Kpi key="rr" label="Replied" value={`${r.reviews.replied} of ${r.reviews.received}`} />);
  }
  if (r.postsPublished != null) kpis.push(<Kpi key="p" label="Posts published" value={`${r.postsPublished}`} />);
  if (r.pageVisits != null) kpis.push(<Kpi key="pv" label="Review page opened" value={`${r.pageVisits}`} />);

  return (
    <>
      {kpis.length > 0 && <div className="report-kpis" aria-label="Month summary">{kpis}</div>}
      {nothing ? (
        <EmptyState icon="insert_chart" title="Nothing to report yet" body="Activity for this month will show here." />
      ) : (
        <>
          <Gap h={16} />
          <FilterChips label="Report part" options={[{ value: 'growth', label: 'Growth' }, { value: 'performance', label: 'Performance' }]} value={tab} onChange={setTab} />
          <Gap h={16} />
          {tab === 'growth' ? <Growth r={r} /> : <Performance r={r} />}
        </>
      )}
      <Gap h={12} />
      <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>
        {r.statsThrough
          ? `Google figures up to ${r.statsThrough.getDate()} ${MONTHS[r.statsThrough.getMonth()]}.${r.complete ? '' : ' Search terms appear once the month ends.'}`
          : "Google stats for this month aren't available yet — they run 2–3 days behind."}
      </div>
    </>
  );
}

/** Growth: what customers did around reviews, posts and your review page. */
function Growth({ r }: { r: MonthlyReport }) {
  const cards: ReactNode[] = [];
  if (r.reviews) {
    cards.push(
      <Bars
        key="rev"
        title="Reviews"
        icon="star"
        rows={[{ label: 'New reviews', value: r.reviews.received }, { label: 'Replied', value: r.reviews.replied }]}
        note={[r.reviews.averageRating != null ? `Average this month ${r.reviews.averageRating} ★` : '', r.ratingAverage != null ? `Overall now ${Number(r.ratingAverage).toFixed(1)} ★ from ${r.ratingTotal}` : ''].filter(Boolean).join(' · ') || undefined}
      />,
    );
  }
  if (r.pageVisits != null) {
    cards.push(
      <Bars
        key="page"
        title="Your RevYne review page"
        icon="qr_code_2"
        rows={[{ label: 'Opened your link', value: r.pageVisits }, { label: 'Went on to Google', value: r.wentToGoogle ?? 0 }, { label: 'Private messages', value: r.privateMessages ?? 0 }]}
      />,
    );
  }
  if (r.postsPublished != null) {
    cards.push(<Bars key="posts" title="Posts" icon="campaign" rows={[{ label: 'Published', value: r.postsPublished }, { label: 'Offers', value: r.offers }, { label: 'Events', value: r.events }]} />);
  }
  if (cards.length === 0) return <EmptyState icon="insert_chart" title="No growth numbers yet" body="Reviews, posts and review page visits show here once there is activity." />;
  return <div className="wide-2" style={{ rowGap: 12 }}>{cards}</div>;
}

/** Performance: how people found you on Google, a daily line for the month (with a filter), and top searches. */
function Performance({ r }: { r: MonthlyReport }) {
  const g = r.google;
  const [metric, setMetric] = useState<Metric>('views');
  const start = new Date(r.month.getFullYear(), r.month.getMonth(), 1);
  const lastDay = new Date(r.month.getFullYear(), r.month.getMonth() + 1, 0);
  const end = r.statsThrough && r.statsThrough < lastDay ? r.statsThrough : lastDay;
  const days = Math.max(1, Math.round((end.getTime() - start.getTime()) / 86_400_000) + 1);
  const ins = useInsights({ days, start, end });
  const points = (ins.data?.daily ?? []).map((d) => ({
    label: shortDate(d.date),
    title: shortDate(d.date),
    value: metric === 'views' ? d.views : d.actions,
    lines: [metric === 'views' ? `${d.views} profile view${d.views === 1 ? '' : 's'}` : `${d.actions} action${d.actions === 1 ? '' : 's'} on Google`],
  }));
  if (!g) return <EmptyState icon="insert_chart" title="No Google numbers yet" body="Google reports views, calls and directions a few days after they happen." />;
  return (
    <div className="wide-2" style={{ rowGap: 12 }}>
      <Card pad={16} className="rline">
        <div className="row" style={{ gap: 8 }}>
          <div className="grow" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{metric === 'views' ? 'Profile views per day' : 'Actions per day'}</div>
          <DateFilter<Metric> title="Show" icon="insights" options={[{ value: 'views', label: 'Profile views' }, { value: 'actions', label: 'Actions' }]} value={metric} onChange={setMetric} />
        </div>
        {ins.error && !ins.data ? (
          <div className="muted" style={{ fontSize: 'var(--fs-body)', padding: '12px 0' }}>Couldn't load the daily numbers. <button className="tbtn" onClick={ins.reload}>Try again</button></div>
        ) : !ins.data ? (
          <Sk h={180} r={12} style={{ marginTop: 12 }} />
        ) : points.length === 0 ? (
          <div className="muted" style={{ fontSize: 'var(--fs-body)', padding: '12px 0' }}>No daily numbers for {monthLabel(r.month)} yet.</div>
        ) : (
          <Suspense fallback={<Sk h={180} r={12} style={{ marginTop: 12 }} />}>
            <div style={{ marginTop: 8 }}><TrendArea data={points} height={180} ariaLabel={`${metric === 'views' ? 'Profile views' : 'Actions'} per day, ${monthLabel(r.month)}, ${isoDate(start)} to ${isoDate(end)}`} /></div>
          </Suspense>
        )}
      </Card>
      <Bars title="Where they found you" icon="travel_explore" rows={[{ label: 'Google Search', value: g.searchViews }, { label: 'Google Maps', value: g.mapsViews }]} />
      <Bars title="What they did" icon="call" rows={[{ label: 'Calls', value: g.calls }, { label: 'Directions', value: g.directions }, { label: 'Website clicks', value: g.websiteClicks }, { label: 'Chats', value: g.chats }]} />
      {r.searches.length > 0 && (
        <Card pad="14px 16px 10px">
          <div className="row" style={{ gap: 8 }}>
            <Icon name="search" size={20} color="var(--violet)" />
            <span style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>Top searches</span>
          </div>
          <Gap h={6} />
          {r.searches.map((k) => (
            <div key={k.keyword} className="row" style={{ padding: '6px 0', gap: 8 }}>
              <span className="grow muted" style={{ fontSize: 'var(--fs-body)', fontWeight: 600 }}>{k.keyword}</span>
              <span style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{k.label}</span>
            </div>
          ))}
        </Card>
      )}
    </div>
  );
}
