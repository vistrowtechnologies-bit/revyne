// Several QR codes (FEATURE_PLAN A13): each has a name ("Counter", "Table 4"), its own link and its own scan count.
// "Scans" are visits to the review page that came from that QR. Choosing one puts it on the poster above.
import { useState } from 'react';
import { useBusiness, useReviewQrs } from '../store';
import { addReviewQr, deleteReviewQr, renameReviewQr, type ReviewQr } from '../lib/api';
import { invalidate } from '../lib/query';
import { reviewQrLink } from '../lib/supabase';
import { reviewRequestMessage, shareLink } from '../lib/options';
import { Card, ConfirmDialog, EmptyState, Gap, Icon, SectionHeader, Sheet, useToast } from '../ui';
import { LoadError, Sk } from '../widgets';
import { timeAgo } from '../lib/format';

async function share(business: string, place: string, link: string, toast: (m: string) => void) {
  const r = await shareLink({ title: `Review ${business} (${place})`, text: reviewRequestMessage(business, link), url: link });
  if (r === 'copied') toast('Link copied. Paste it where you want to share it.');
  else if (r === 'failed') toast('Could not share the link.');
}

/** The whole "QR codes" section (header, list, spacing), so it can disappear cleanly before the database change exists. */
export function QrCodesCard({ selected, onSelect }: { selected: string | null; onSelect: (code: string | null) => void }) {
  return <QrCodesBody selected={selected} onSelect={onSelect} />;
}

function QrCodesBody({ selected, onSelect }: { selected: string | null; onSelect: (code: string | null) => void }) {
  const b = useBusiness();
  const toast = useToast();
  const q = useReviewQrs();
  const [editing, setEditing] = useState<ReviewQr | 'new' | null>(null);
  const [deleting, setDeleting] = useState<ReviewQr | null>(null);

  const remove = async () => {
    const d = deleting;
    setDeleting(null);
    if (!d) return;
    try {
      await deleteReviewQr(d.id);
      if (selected === d.code) onSelect(null);
      invalidate('qrs');
      toast('QR code deleted. Its past visits are kept.');
    } catch (e) {
      toast((e as Error).message);
    }
  };

  // Before the database change is applied the table does not exist yet: show nothing rather than an error.
  if (q.error && /review_qr_codes|schema cache|PGRST205|42P01/i.test(`${q.error.message} ${(q.error as { code?: string }).code ?? ''}`)) return null;
  if (q.error && !q.data) return <><SectionHeader title="QR codes" /><Gap h={8} /><LoadError title="Couldn't load your QR codes" error={q.error} onRetry={q.reload} /><Gap h={24} /></>;
  if (!q.data) return <><SectionHeader title="QR codes" /><Gap h={8} /><Card pad={16}><Sk h={16} w="50%" /><Gap h={10} /><Sk h={14} /></Card><Gap h={24} /></>;
  const rows = q.data;
  return (
    <>
      <SectionHeader title="QR codes" />
      <Gap h={8} />
      {rows.length === 0 ? (
        <Card pad={16}>
          <EmptyState icon="qr_code_2" title="One QR for each place" body={'Make a separate QR for the counter, each table or a leaflet, and see how many people scan each one.'} />
        </Card>
      ) : (
        <Card pad="4px 0">
          {rows.map((r, i) => (
            <div key={r.id} className="row qr-row" style={{ gap: 12, padding: '12px 16px', borderTop: i ? '1px solid var(--line)' : 'none' }}>
              <div className="grow" style={{ minWidth: 0 }}>
                <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }} className="clamp">{r.name}</div>
                <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>
                  {r.scans} {`scan${r.scans === 1 ? '' : 's'}`}{r.lastScan ? ` · last ${timeAgo(r.lastScan)}` : ' · no scans yet'}
                </div>
              </div>
              <button className={selected === r.code ? 'btn-card on' : 'btn-card'} aria-pressed={selected === r.code} onClick={() => onSelect(selected === r.code ? null : r.code)}>
                {selected === r.code ? <><Icon name="check" />On poster</> : 'Use on poster'}
              </button>
              <button className="ibtn" title="Share link" aria-label={`Share link for ${r.name}`} onClick={() => share(b.name, r.name, reviewQrLink(b.publicSlug, r.code), toast)}><Icon name="share" /></button>
              <button className="ibtn" title="Rename" aria-label={`Rename ${r.name}`} onClick={() => setEditing(r)}><Icon name="edit" /></button>
              <button className="ibtn" title="Delete" aria-label={`Delete ${r.name}`} onClick={() => setDeleting(r)}><Icon name="delete" color="var(--danger)" /></button>
            </div>
          ))}
        </Card>
      )}
      <Gap h={8} />
      <button className="tbtn" disabled={rows.length >= 20} onClick={() => setEditing('new')}><Icon name="add" />Add a QR code</button>
      {rows.length >= 20 && <span className="muted" style={{ fontSize: 'var(--fs-chip)', marginLeft: 8 }}>You have 20, the most allowed.</span>}
      {editing && <NameSheet current={editing === 'new' ? null : editing} onClose={() => setEditing(null)} />}
      {deleting && (
        <ConfirmDialog
          title={`Delete "${deleting.name}"?`}
          body="Printed copies of this QR will still open your review page, but visits will no longer be counted for it."
          action="Delete QR"
          danger
          onCancel={() => setDeleting(null)}
          onConfirm={remove}
        />
      )}
      <Gap h={24} />
    </>
  );
}

function NameSheet({ current, onClose }: { current: ReviewQr | null; onClose: () => void }) {
  const b = useBusiness();
  const toast = useToast();
  const [name, setName] = useState(current?.name ?? '');
  const [busy, setBusy] = useState(false);
  const ok = name.trim().length >= 1 && name.trim().length <= 40;
  const save = async () => {
    setBusy(true);
    try {
      if (current) await renameReviewQr(current.id, name);
      else await addReviewQr(b.id, name);
      invalidate('qrs');
      onClose();
    } catch (e) {
      toast((e as Error).message);
      setBusy(false);
    }
  };
  return (
    <Sheet label={current ? 'Rename QR code' : 'New QR code'} onClose={() => !busy && onClose()}>
      <h2 className="h-small">{current ? 'Rename QR code' : 'New QR code'}</h2>
      <Gap h={16} />
      <label className="field" htmlFor="qr-name">
        <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>Name, so you know where it is</span>
        <input id="qr-name" className="input" autoFocus maxLength={40} placeholder="Counter, Table 4, Leaflet" value={name} onChange={(e) => setName(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && ok && !busy && save()} />
      </label>
      <Gap h={16} />
      <div className="row" style={{ gap: 8, justifyContent: 'flex-end' }}>
        <button className="tbtn" disabled={busy} onClick={onClose}>Cancel</button>
        <button className="btn-primary" disabled={!ok || busy} onClick={save}>{current ? 'Save' : 'Add'}</button>
      </div>
    </Sheet>
  );
}
