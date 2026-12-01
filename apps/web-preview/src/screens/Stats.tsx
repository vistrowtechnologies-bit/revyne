// lib/features/insights/insights_screen.dart
import { useState } from 'react';
import { useInsights, useStore } from '../store';
import { invalidate } from '../lib/query';
import { type Insights } from '../lib/api';
import { ChangeBadge } from '../widgets';
import { shortDate, weekdayName } from '../lib/format';
import { t, tn, useLang } from '../i18n';
import { Card, Gap, GradientCard, Icon, SectionHeader, SelectChip, useToast } from '../ui';
import { LoadError, StatsSkeleton } from '../widgets';
import { AppBar } from './AppBar';
import RangeCalendar, { CLEARED, type Range } from './RangeCalendar';
import CountUp from '../components/reactbits/CountUp';
import { HeroBars, TrendArea, type Point } from '../charts';


const DAY = 864e5;

export default function StatsScreen() {
  const s = useStore();
  useLang();
  const toast = useToast();
  const [days, setDays] = useState(28);
  const [custom, setCustom] = useState<Range | null>(null);
  const [picking, setPicking] = useState(false);
  const q = useInsights(custom ? { days: 0, start: custom.start, end: custom.end } : { days });

  // Google's window: ~18 months back, ending 2 days ago.
  const today = new Date();
  const last = new Date(today.getFullYear(), today.getMonth(), today.getDate() - 2);
  const first = new Date(last.getTime() - 538 * DAY);

  return (
    <>
      <AppBar title={t('nav.googleStats')} action={<button className="tbtn" onClick={() => s.go('report')}><Icon name="description" size={20} />{t('nav.reports')}</button>} />
      <div className="page pushed">
        <div className="row" style={{ gap: 8, paddingTop: 8 }}>
          {[7, 28, 90].map((d) => (
            <SelectChip key={d} label={t('stats.days', { n: d })} selected={!custom && days === d} onClick={() => { setCustom(null); setDays(d); }} />
          ))}
          <button
            title={t('stats.pickDates')}
            onClick={() => setPicking(true)}
            style={{ width: 44, height: 44, borderRadius: '50%', display: 'grid', placeItems: 'center', background: custom ? 'var(--violet)' : '#fff', border: `1px solid ${custom ? 'var(--violet)' : 'var(--line)'}`, color: custom ? '#fff' : 'var(--violet)' }}
          >
            <Icon name="calendar_month" fill size={22} />
          </button>
          <div className="grow" />
          <button className="ibtn" title={t('common.refresh')} onClick={() => invalidate('insights')}><Icon name="refresh" color="var(--muted)" /></button>
        </div>
        <Gap h={16} />
        {q.data ? <Content v={q.data} /> : q.error ? <LoadError title={t('stats.loadError')} error={q.error} onRetry={q.reload} /> : <StatsSkeleton />}
      </div>
      {picking && (
        <RangeCalendar
          first={first}
          last={last}
          initial={custom}
          title={t('stats.rangeTitle')}
          onClose={(r) => {
            setPicking(false);
            if (!r) return;
            if (r === CLEARED) return setCustom(null);
            if ((r.end.getTime() - r.start.getTime()) / DAY > 365) return toast(t('stats.pickLimit'));
            setCustom(r);
          }}
        />
      )}
    </>
  );
}

function Content({ v }: { v: Insights }) {
  const s = useStore();
  useLang();
  const tot = v.totals;
  const p = v.previous;
  const tiles: [string, string, number, number][] = [
    ['call', t('report.kpi.calls'), tot.calls, p.calls],
    ['directions', t('report.kpi.directions'), tot.directions, p.directions],
    ['language', t('report.kpi.websiteClicks'), tot.websiteClicks, p.websiteClicks],
    ['chat_bubble', t('report.perf.chats'), tot.chats, p.chats],
  ];
  const views: Point[] = v.daily.map((d) => ({
    label: shortDate(d.date),
    title: `${weekdayName(d.date.getDay())} ${shortDate(d.date)}`,
    value: d.views,
    lines: [tn('report.perf.viewLine', d.views), tn('google.stats.action', d.actions)],
  }));
  const actions: Point[] = v.daily.map((d) => ({ label: shortDate(d.date), title: `${weekdayName(d.date.getDay())} ${shortDate(d.date)}`, value: d.actions, lines: [tn('report.perf.actionLine', d.actions)] }));
  return (
    <div className="stats-cols">
      <div className="sc-hero">
      <GradientCard>
        <div style={{ color: '#fff', fontWeight: 600 }}>{shortDate(v.start)} – {shortDate(v.end)}</div>
        <Gap h={6} />
        <div className="row" style={{ alignItems: 'flex-end', gap: 8 }}>
          <span style={{ fontSize: 40, fontWeight: 800, lineHeight: 1 }}><CountUp key={`${v.start.getTime()}-${v.end.getTime()}`} to={tot.views} separator="," duration={1} trigger="load" /></span>
          <span style={{ fontWeight: 700, fontSize: 'var(--fs-card-title)', paddingBottom: 4 }}>{t('stats.peopleSaw')}</span>
        </div>
        <Gap h={4} />
        <ChangeBadge now={tot.views} before={p.views} onDark />
        <Gap h={16} />
        <HeroBars data={views} height={120} highlightLast={false} ariaLabel={t('stats.chartLabel', { from: shortDate(v.start), to: shortDate(v.end) })} />
        <Gap h={16} />
        <div className="row">
          {([[t('report.perf.search'), tot.searchViews], [t('report.perf.maps'), tot.mapsViews]] as [string, number][]).map(([l, n]) => (
            <div key={l} className="grow">
              <div style={{ fontSize: 'var(--fs-page)', fontWeight: 800 }}>{n.toLocaleString('en-IN')}</div>
              <div style={{ color: '#fff', fontSize: 'var(--fs-chip)' }}>{l}</div>
            </div>
          ))}
        </div>
      </GradientCard>
      </div>
      <div className="sc-did">
      <Gap h={24} />
      <SectionHeader title={t('stats.whatTheyDid', { n: tot.actions })} />
      <Gap h={8} />
      <div className="stat-grid four">
        {tiles.map(([icon, label, n, b]) => (
          <Card key={label} pad={14} style={{ minHeight: 104, display: 'flex', flexDirection: 'column', justifyContent: 'space-between' }}>
            <div className="row"><Icon name={icon} size={20} color="var(--violet)" /><div className="grow" /><ChangeBadge now={n} before={b} /></div>
            <div style={{ fontSize: 26, fontWeight: 800, lineHeight: 1 }}>{n}</div>
            <div className="muted" style={{ fontSize: 'var(--fs-chip)', fontWeight: 600 }}>{label}</div>
          </Card>
        ))}
      </div>
      <Gap h={12} />
      <Card pad="16px 12px 8px 12px">
        <div style={{ padding: '0 6px 10px' }}>
          <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{t('report.perf.actionsPerDay')}</div>
          <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{t('stats.actionsSub')}</div>
        </div>
        <TrendArea data={actions} ariaLabel={t('stats.actionsAria')} />
      </Card>
      </div>
      <div className="sc-kw">
      <Gap h={24} />
      <SectionHeader title={t('kwa.title')} />
      <Gap h={8} />
      <Card pad="6px 0">
        {v.keywords.length === 0 ? (
          <div className="muted" style={{ padding: 16 }}>{t('stats.noSearches')}</div>
        ) : (
          v.keywords.map((k, i) => (
            <div key={k.keyword + i}>
              {i > 0 && <hr className="divider" style={{ margin: '0 16px' }} />}
              <div className="row" style={{ gap: 16, padding: '12px 16px' }}>
                <Icon name="search" size={20} color="var(--muted)" />
                <span className="grow" style={{ fontWeight: 700, fontSize: 'var(--fs-card-title)' }}>{k.keyword}</span>
                <span style={{ fontWeight: 800, color: 'var(--violet700)' }}>{k.label}</span>
              </div>
            </div>
          ))
        )}
      </Card>
      <Gap h={8} />
      <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{t('stats.footer')}</div>
      <Gap h={12} />
      <Card pad="12px 16px" onClick={() => s.go('keywords')}>
        <div className="row" style={{ gap: 12 }}>
          <Icon name="search" color="var(--violet)" />
          <div className="grow"><div style={{ fontWeight: 700 }}>{t('stats.keywordAdvice')}</div><div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{t('stats.keywordAdviceSub')}</div></div>
          <Icon name="chevron_right" color="var(--muted)" />
        </div>
      </Card>
      </div>
    </div>
  );
}
