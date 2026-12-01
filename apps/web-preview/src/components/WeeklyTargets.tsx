// "Change targets" sheet for the weekly to-do (SCREEN_BRIEF Home item 3). Targets stay in this browser.
import { useState } from 'react';
import { DEFAULT_TARGETS, TARGET_MAX, TARGET_MIN, type Targets } from '../lib/weekly';
import { Gap, Icon, Sheet } from '../ui';
import { t, useLang } from '../i18n';

const ROWS: { key: keyof Targets }[] = [{ key: 'reply' }, { key: 'ask' }, { key: 'photo' }, { key: 'post' }];

export default function WeeklyTargetsSheet({ targets, onSave, onClose }: { targets: Targets; onSave: (t: Targets) => void; onClose: () => void }) {
  useLang();
  const [tv, setT] = useState<Targets>(targets);
  const step = (k: keyof Targets, d: number) => setT((x) => ({ ...x, [k]: Math.min(TARGET_MAX, Math.max(TARGET_MIN, x[k] + d)) }));
  return (
    <Sheet label={t('targets.title')} onClose={onClose}>
      <h2 className="h-small">{t('targets.title')}</h2>
      <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>{t('targets.intro')}</div>
      <Gap h={12} />
      <div className="col">
        {ROWS.map((r) => (
          <div key={r.key} className="target-row">
            <div className="grow"><div style={{ fontWeight: 700 }}>{t(`targets.${r.key}`)}</div><div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{t('targets.perWeek')}</div></div>
            <button className="ibtn" aria-label={t('targets.fewer', { what: t(`targets.${r.key}`).toLowerCase() })} disabled={tv[r.key] <= TARGET_MIN} onClick={() => step(r.key, -1)}><span aria-hidden className="minus-bar" /></button>
            <span className="target-n" aria-live="polite">{tv[r.key]}</span>
            <button className="ibtn" aria-label={t('targets.more', { what: t(`targets.${r.key}`).toLowerCase() })} disabled={tv[r.key] >= TARGET_MAX} onClick={() => step(r.key, 1)}><Icon name="add" /></button>
          </div>
        ))}
      </div>
      <div className="sticky-actions">
        <div className="row" style={{ gap: 8 }}>
          <button className="btn-card grow" onClick={() => { onSave(tv); onClose(); }}>{t('targets.save')}</button>
          <button className="tbtn" onClick={() => setT(DEFAULT_TARGETS)}>{t('common.reset')}</button>
          <button className="tbtn" onClick={onClose}>{t('common.cancel')}</button>
        </div>
      </div>
    </Sheet>
  );
}
