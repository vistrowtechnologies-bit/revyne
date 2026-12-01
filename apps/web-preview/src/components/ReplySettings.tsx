// Per-rating AI reply settings (build order step 3). Opened from Reviews. Changes only how
// AI drafts are written; the owner still edits and confirms every reply before it is posted.
import { useState } from 'react';
import { useBusiness } from '../store';
import { invalidate } from '../lib/query';
import { updateReplySettings } from '../lib/api';
import { GROUP_OPTIONS, LANGUAGE_OPTIONS, MORE_LANGUAGES, MORE_LANGUAGES_LIVE, SLIDER_STOPS, sampleReply, type ReplyGroup, type ReplyLength, type ReplySettings } from '../lib/replySettings';
import { FilterChips, SearchPicker } from './kit';
import { Gap, GradientButton, Icon, Sheet, useToast } from '../ui';

const GROUP_NOTE: Record<ReplyGroup, string> = {
  high: 'For 3, 4 and 5 star reviews (and reviews without a rating).',
  low: 'For 1 and 2 star reviews. Drafts always apologise, never argue, never offer refunds or freebies, and invite the customer to talk to you.',
};

export default function ReplySettingsSheet({ onClose }: { onClose: () => void }) {
  const b = useBusiness();
  const toast = useToast();
  const [s, setS] = useState<ReplySettings>(b.replySettings);
  const [group, setGroup] = useState<ReplyGroup>('high');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [more, setMore] = useState(false);
  const cur = s[group];
  const extra = MORE_LANGUAGES.find((l) => l.value === cur.language);
  const langLabel = extra?.label ?? LANGUAGE_OPTIONS.find((l) => l.value === cur.language)?.label ?? 'the review language';
  const languageChips = extra ? [...LANGUAGE_OPTIONS, { value: extra.value, label: extra.label }] : LANGUAGE_OPTIONS;
  const sample = sampleReply(group, cur, b.name, b.category);
  const set = (p: Partial<ReplySettings[ReplyGroup]>) => setS((x) => ({ ...x, [group]: { ...x[group], ...p } }));

  const save = async () => {
    setBusy(true);
    setError(null);
    try {
      await updateReplySettings(b.id, s);
      invalidate('business');
      toast('Reply settings saved.');
      onClose();
    } catch {
      setError('Could not save. Check your connection and try again.');
      setBusy(false);
    }
  };

  return (
    <Sheet label="Reply settings" onClose={() => !busy && onClose()}>
      <h2 className="h-small">Reply settings</h2>
      <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>How AI drafts your replies. You still check and edit every reply before it is posted.</div>
      <Gap h={16} />
      <FilterChips label="Review group" options={GROUP_OPTIONS} value={group} onChange={setGroup} />
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 8 }}>{GROUP_NOTE[group]}</div>
      <Gap h={16} />
      <div className="rs-label">Example of the style</div>
      <div className="rs-sample" aria-live="polite">{sample ?? `No example text in ${langLabel}. Drafts are written in ${langLabel}, and you check every one before it is posted.`}</div>
      {sample && <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 4 }}>
        Fixed example text{b.category ? `, worded for a ${b.category.toLowerCase()}` : ''}. Real drafts answer what each review says{cur.language === 'same' ? ', in the language of the review' : ''}.
      </div>}
      <Gap h={16} />
      <div className="rs-label">Reply length</div>
      <LengthControl value={cur.length} onChange={(length) => set({ length })} />
      <Gap h={16} />
      <div className="rs-label">Reply language</div>
      <FilterChips label="Reply language" options={languageChips} value={cur.language} onChange={(language) => set({ language })} />
      {MORE_LANGUAGES_LIVE && <button className="tbtn" style={{ marginTop: 6 }} onClick={() => setMore(true)}><Icon name="language" />More languages</button>}
      {more && (
        <SearchPicker
          title="More languages"
          searchLabel="Search languages"
          options={MORE_LANGUAGES.map((l) => ({ value: l.value, label: l.label, hint: l.native }))}
          value={cur.language}
          onPick={(v) => { set({ language: v as ReplySettings[ReplyGroup]['language'] }); setMore(false); }}
          onClose={() => setMore(false)}
        />
      )}
      <Gap h={20} />
      {error && <div role="alert" style={{ color: 'var(--danger)', fontSize: 'var(--fs-body)', marginBottom: 8 }}>{error}</div>}
      <div className="sticky-actions">
        <GradientButton label="Save settings" icon="check" busy={busy} onClick={save} />
        <div style={{ textAlign: 'center', marginTop: 8 }}>
          <button className="tbtn" onClick={onClose} disabled={busy}>Cancel</button>
        </div>
      </div>
    </Sheet>
  );
}

/** Length: a switch for Automatic, then a four-stop slider (Ultra short, Short, Medium, Long). */
function LengthControl({ value, onChange }: { value: ReplyLength; onChange: (v: ReplyLength) => void }) {
  const auto = value === 'auto';
  const idx = Math.max(0, SLIDER_STOPS.findIndex((x) => x.value === value));
  return (
    <div>
      <FilterChips
        label="Length mode"
        options={[{ value: 'auto', label: 'Automatic' }, { value: 'manual', label: 'Choose a length' }]}
        value={auto ? 'auto' : 'manual'}
        onChange={(m) => onChange(m === 'auto' ? 'auto' : auto ? 'short' : value)}
      />
      <input
        type="range"
        className="rs-slider"
        min={0}
        max={SLIDER_STOPS.length - 1}
        step={1}
        value={idx}
        disabled={auto}
        aria-label="Reply length"
        aria-valuetext={SLIDER_STOPS[idx].label}
        onChange={(e) => onChange(SLIDER_STOPS[Number(e.target.value)].value)}
      />
      <div className="rs-ticks" aria-hidden>
        {SLIDER_STOPS.map((x, i) => <span key={x.value} className={!auto && i === idx ? 'on' : ''}>{x.label}</span>)}
      </div>
    </div>
  );
}
