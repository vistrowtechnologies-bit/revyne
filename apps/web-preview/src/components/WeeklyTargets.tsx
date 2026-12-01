// "Change targets" sheet for the weekly to-do (SCREEN_BRIEF Home item 3). Targets stay in this browser.
import { useState } from 'react';
import { DEFAULT_TARGETS, TARGET_MAX, TARGET_MIN, type Targets } from '../lib/weekly';
import { Gap, Icon, Sheet } from '../ui';

const ROWS: { key: keyof Targets; label: string; hint: string }[] = [
  { key: 'reply', label: 'Replies to reviews', hint: 'per week' },
  { key: 'ask', label: 'Review requests', hint: 'per week' },
  { key: 'photo', label: 'Photos', hint: 'per week' },
  { key: 'post', label: 'Posts approved', hint: 'per week' },
];

export default function WeeklyTargetsSheet({ targets, onSave, onClose }: { targets: Targets; onSave: (t: Targets) => void; onClose: () => void }) {
  const [t, setT] = useState<Targets>(targets);
  const step = (k: keyof Targets, d: number) => setT((x) => ({ ...x, [k]: Math.min(TARGET_MAX, Math.max(TARGET_MIN, x[k] + d)) }));
  return (
    <Sheet label="Weekly targets" onClose={onClose}>
      <h2 className="h-small">Weekly targets</h2>
      <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>Pick numbers that feel easy. They only change what the to-do counts; nothing is posted or sent for you.</div>
      <Gap h={12} />
      <div className="col">
        {ROWS.map((r) => (
          <div key={r.key} className="target-row">
            <div className="grow"><div style={{ fontWeight: 700 }}>{r.label}</div><div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{r.hint}</div></div>
            <button className="ibtn" aria-label={`Fewer ${r.label.toLowerCase()}`} disabled={t[r.key] <= TARGET_MIN} onClick={() => step(r.key, -1)}><span aria-hidden className="minus-bar" /></button>
            <span className="target-n" aria-live="polite">{t[r.key]}</span>
            <button className="ibtn" aria-label={`More ${r.label.toLowerCase()}`} disabled={t[r.key] >= TARGET_MAX} onClick={() => step(r.key, 1)}><Icon name="add" /></button>
          </div>
        ))}
      </div>
      <div className="sticky-actions">
        <div className="row" style={{ gap: 8 }}>
          <button className="btn-card grow" onClick={() => { onSave(t); onClose(); }}>Save targets</button>
          <button className="tbtn" onClick={() => setT(DEFAULT_TARGETS)}>Reset</button>
          <button className="tbtn" onClick={onClose}>Cancel</button>
        </div>
      </div>
    </Sheet>
  );
}
