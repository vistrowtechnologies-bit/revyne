// Per-rating AI reply settings (build order step 3). Opened from Reviews. Changes only how
// AI drafts are written; the owner still edits and confirms every reply before it is posted.
import { useState } from 'react';
import { useBusiness } from '../store';
import { invalidate } from '../lib/query';
import { updateReplySettings } from '../lib/api';
import { GROUP_OPTIONS, LANGUAGE_OPTIONS, LENGTH_OPTIONS, sampleReply, type ReplyGroup, type ReplySettings } from '../lib/replySettings';
import { FilterChips } from './kit';
import { Gap, GradientButton, Sheet, useToast } from '../ui';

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
  const cur = s[group];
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
      <div className="rs-sample" aria-live="polite">{sampleReply(group, cur, b.name)}</div>
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 4 }}>
        Fixed example text. Real drafts answer what each review says{cur.language === 'same' ? ', in the language of the review' : ''}.
      </div>
      <Gap h={16} />
      <div className="rs-label">Reply length</div>
      <FilterChips label="Reply length" options={LENGTH_OPTIONS} value={cur.length} onChange={(length) => set({ length })} />
      <Gap h={16} />
      <div className="rs-label">Reply language</div>
      <FilterChips label="Reply language" options={LANGUAGE_OPTIONS} value={cur.language} onChange={(language) => set({ language })} />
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
