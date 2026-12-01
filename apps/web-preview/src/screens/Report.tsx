// Reports (SCREEN_BRIEF "Drawer pages: Reports"): a month summary as a row of KPI cards, Growth and Performance tabs,
// bar charts and a daily line chart with a filter, and Download PDF in the header. Opens on last month.
// Every number is what Google or RevYne reported for that month; nothing is estimated.
import { lazy, Suspense, useState, type ReactNode } from 'react';
import { useInsights, useReport } from '../store';
import type { MonthlyReport } from '../lib/api';
import { isoDate } from '../lib/api';
import { monthName, monthLabel, shortDate } from '../lib/format';
import { downloadReport } from '../lib/pdf';
import { barShare } from '../lib/reportBars';
import { DateFilter, FilterChips, PageHead } from '../components/kit';
import { Card, EmptyState, Gap, Icon, useToast } from '../ui';
import { ChangeBadge, LoadError, Sk, StatsSkeleton } from '../widgets';
import '../components/kit/kit.css';
import { t, tn, useLang } from '../i18n';

const TrendArea = lazy(() => import('../charts').then((m) => ({ default: m.TrendArea })));

type Tab = 'growth' | 'performance';
type Metric = 'views' | 'actions';

export default function ReportScreen() {
  const toast = useToast();
  useLang();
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
      toast(t('report.toast.pdfFailed'));
    } finally {
      setSharing(false);
    }
  };

  return (
    <div className="page report-page">
      <PageHead
        title={t('nav.reports')}
        subtitle={<div className="muted" style={{ fontSize: 'var(--fs-card-title)', marginTop: 6 }}>{t('report.subtitle')}</div>}
        action={
          <button className="btn-primary" disabled={!q.data || sharing} onClick={download}>
            {sharing ? <span className="spinner" style={{ width: 18, height: 18, borderWidth: 2 }} /> : <Icon name="download" />}{t('report.download')}
          </button>
        }
      />
      <Gap h={16} />
      <Card pad={4}>
        <div className="row">
          <button className="ibtn" title={t('report.prevMonth')} disabled={month <= oldest} onClick={() => shift(-1)}><Icon name="chevron_left" /></button>
          <div className="grow" style={{ textAlign: 'center' }}>
            <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{monthLabel(month)}</div>
            {isThis && <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{t('report.soFar')}</div>}
          </div>
          <button className="ibtn" title={t('report.nextMonth')} disabled={month >= thisMonth} onClick={() => shift(1)}><Icon name="chevron_right" /></button>
        </div>
      </Card>
      <Gap h={16} />
      {q.data ? (
        <Content r={q.data} tab={tab} setTab={setTab} />
      ) : q.error ? (
        <LoadError title={t('report.loadError')} error={q.error} onRetry={q.reload} />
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
  useLang();
  const g = r.google;
  const pg = r.previousGoogle;
  const nothing = !g && !r.reviews && r.pageVisits == null && r.postsPublished == null;

  // Month summary: the figures people ask about first. Only cards with real data are shown.
  const kpis: ReactNode[] = [];
  if (g) {
    kpis.push(<Kpi key="v" label={t('home.kpi.profileViews')} value={g.views.toLocaleString('en-IN')} now={g.views} before={pg?.views} />);
    kpis.push(<Kpi key="c" label={t('report.kpi.calls')} value={`${g.calls}`} now={g.calls} before={pg?.calls} />);
    kpis.push(<Kpi key="d" label={t('report.kpi.directions')} value={`${g.directions}`} now={g.directions} before={pg?.directions} />);
    kpis.push(<Kpi key="w" label={t('report.kpi.websiteClicks')} value={`${g.websiteClicks}`} now={g.websiteClicks} before={pg?.websiteClicks} />);
  }
  if (r.reviews) {
    kpis.push(<Kpi key="r" label={t('report.kpi.newReviews')} value={`${r.reviews.received}`} />);
    kpis.push(<Kpi key="rr" label={t('report.kpi.replied')} value={t('report.kpi.repliedOf', { replied: r.reviews.replied, received: r.reviews.received })} />);
  }
  if (r.postsPublished != null) kpis.push(<Kpi key="p" label={t('report.kpi.posts')} value={`${r.postsPublished}`} />);
  if (r.pageVisits != null) kpis.push(<Kpi key="pv" label={t('report.kpi.pageOpened')} value={`${r.pageVisits}`} />);

  return (
    <>
      {kpis.length > 0 && <div className="report-kpis" aria-label={t('report.summaryAria')}>{kpis}</div>}
      {nothing ? (
        <EmptyState icon="insert_chart" title={t('report.nothing.title')} body={t('report.nothing.body')} />
      ) : (
        <>
          <Gap h={16} />
          <FilterChips label={t('report.partLabel')} options={[{ value: 'growth', label: t('report.tab.growth') }, { value: 'performance', label: t('report.tab.performance') }]} value={tab} onChange={setTab} />
          <Gap h={16} />
          {tab === 'growth' ? <Growth r={r} /> : <Performance r={r} />}
        </>
      )}
      <Gap h={12} />
      <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>
        {r.statsThrough
          ? `${t('report.statsThrough', { day: r.statsThrough.getDate(), month: monthName(r.statsThrough.getMonth()) })}${r.complete ? '' : ` ${t('report.statsAfter')}`}`
          : t('report.statsNone')}
      </div>
    </>
  );
}

/** Growth: what customers did around reviews, posts and your review page. */
function Growth({ r }: { r: MonthlyReport }) {
  useLang();
  const cards: ReactNode[] = [];
  if (r.reviews) {
    cards.push(
      <Bars
        key="rev"
        title={t('report.growth.reviews')}
        icon="star"
        rows={[{ label: t('report.growth.newReviews'), value: r.reviews.received }, { label: t('report.kpi.replied'), value: r.reviews.replied }]}
        note={[r.reviews.averageRating != null ? t('report.growth.avgMonth', { avg: r.reviews.averageRating }) : '', r.ratingAverage != null ? t('report.growth.overall', { avg: Number(r.ratingAverage).toFixed(1), total: r.ratingTotal ?? '' }) : ''].filter(Boolean).join(' · ') || undefined}
      />,
    );
  }
  if (r.pageVisits != null) {
    cards.push(
      <Bars
        key="page"
        title={t('report.growth.page')}
        icon="qr_code_2"
        rows={[{ label: t('report.growth.openedLink'), value: r.pageVisits }, { label: t('report.growth.wentOn'), value: r.wentToGoogle ?? 0 }, { label: t('report.growth.private'), value: r.privateMessages ?? 0 }]}
      />,
    );
  }
  if (r.postsPublished != null) {
    cards.push(<Bars key="posts" title={t('report.growth.posts')} icon="campaign" rows={[{ label: t('report.growth.published'), value: r.postsPublished }, { label: t('report.growth.offers'), value: r.offers }, { label: t('report.growth.events'), value: r.events }]} />);
  }
  if (cards.length === 0) return <EmptyState icon="insert_chart" title={t('report.growth.none.title')} body={t('report.growth.none.body')} />;
  return <div className="wide-2" style={{ rowGap: 12 }}>{cards}</div>;
}

/** Performance: how people found you on Google, a daily line for the month (with a filter), and top searches. */
function Performance({ r }: { r: MonthlyReport }) {
  useLang();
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
    lines: [metric === 'views' ? tn('report.perf.viewLine', d.views) : tn('report.perf.actionLine', d.actions)],
  }));
  if (!g) return <EmptyState icon="insert_chart" title={t('report.perf.none.title')} body={t('report.perf.none.body')} />;
  return (
    <div className="wide-2" style={{ rowGap: 12 }}>
      <Card pad={16} className="rline">
        <div className="row" style={{ gap: 8 }}>
          <div className="grow" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{metric === 'views' ? t('report.perf.viewsPerDay') : t('report.perf.actionsPerDay')}</div>
          <DateFilter<Metric> title={t('report.perf.show')} icon="insights" options={[{ value: 'views', label: t('home.kpi.profileViews') }, { value: 'actions', label: t('report.perf.actions') }]} value={metric} onChange={setMetric} />
        </div>
        {ins.error && !ins.data ? (
          <div className="muted" style={{ fontSize: 'var(--fs-body)', padding: '12px 0' }}>{t('report.perf.dailyError')} <button className="tbtn" onClick={ins.reload}>{t('common.tryAgain')}</button></div>
        ) : !ins.data ? (
          <Sk h={180} r={12} style={{ marginTop: 12 }} />
        ) : points.length === 0 ? (
          <div className="muted" style={{ fontSize: 'var(--fs-body)', padding: '12px 0' }}>{t('report.perf.dailyNone', { month: monthLabel(r.month) })}</div>
        ) : (
          <Suspense fallback={<Sk h={180} r={12} style={{ marginTop: 12 }} />}>
            <div style={{ marginTop: 8 }}><TrendArea data={points} height={180} ariaLabel={t('report.perf.chartLabel', { what: metric === 'views' ? t('home.kpi.profileViews') : t('report.perf.actions'), month: monthLabel(r.month), from: isoDate(start), to: isoDate(end) })} /></div>
          </Suspense>
        )}
      </Card>
      <Bars title={t('report.perf.found')} icon="travel_explore" rows={[{ label: t('report.perf.search'), value: g.searchViews }, { label: t('report.perf.maps'), value: g.mapsViews }]} />
      <Bars title={t('report.perf.did')} icon="call" rows={[{ label: t('report.kpi.calls'), value: g.calls }, { label: t('report.kpi.directions'), value: g.directions }, { label: t('report.kpi.websiteClicks'), value: g.websiteClicks }, { label: t('report.perf.chats'), value: g.chats }]} />
      {r.searches.length > 0 && (
        <Card pad="14px 16px 10px">
          <div className="row" style={{ gap: 8 }}>
            <Icon name="search" size={20} color="var(--violet)" />
            <span style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{t('report.perf.top')}</span>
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
