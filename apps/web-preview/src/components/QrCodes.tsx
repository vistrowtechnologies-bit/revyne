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
import { t, tn, useLang } from '../i18n';

async function share(business: string, place: string, link: string, toast: (m: string) => void) {
  const r = await shareLink({ title: `Review ${business} (${place})`, text: reviewRequestMessage(business, link), url: link });
  if (r === 'copied') toast(t('qr.toast.shareCopied'));
  else if (r === 'failed') toast(t('qr.toast.shareFailed'));
}

/** The whole "QR codes" section (header, list, spacing), so it can disappear cleanly before the database change exists. */
export function QrCodesCard({ selected, onSelect }: { selected: string | null; onSelect: (code: string | null) => void }) {
  return <QrCodesBody selected={selected} onSelect={onSelect} />;
}

function QrCodesBody({ selected, onSelect }: { selected: string | null; onSelect: (code: string | null) => void }) {
  useLang();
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
      toast(t('qr.toast.deleted'));
    } catch (e) {
      toast((e as Error).message);
    }
  };

  // Before the database change is applied the table does not exist yet: show nothing rather than an error.
  if (q.error && /review_qr_codes|schema cache|PGRST205|42P01/i.test(`${q.error.message} ${(q.error as { code?: string }).code ?? ''}`)) return null;
  if (q.error && !q.data) return <><SectionHeader title={t('qr.title')} /><Gap h={8} /><LoadError title={t('qr.loadError')} error={q.error} onRetry={q.reload} /><Gap h={24} /></>;
  if (!q.data) return <><SectionHeader title={t('qr.title')} /><Gap h={8} /><Card pad={16}><Sk h={16} w="50%" /><Gap h={10} /><Sk h={14} /></Card><Gap h={24} /></>;
  const rows = q.data;
  return (
    <>
      <SectionHeader title={t('qr.title')} />
      <Gap h={8} />
      {rows.length === 0 ? (
        <Card pad={16}>
          <EmptyState icon="qr_code_2" title={t('qr.empty.title')} body={t('qr.empty.body')} />
        </Card>
      ) : (
        <Card pad="4px 0">
          {rows.map((r, i) => (
            <div key={r.id} className="row qr-row" style={{ gap: 12, padding: '12px 16px', borderTop: i ? '1px solid var(--line)' : 'none' }}>
              <div className="grow" style={{ minWidth: 0 }}>
                <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }} className="clamp">{r.name}</div>
                <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>
                  {tn('qr.scans', r.scans)}{r.lastScan ? ` · ${t('qr.lastScan', { when: timeAgo(r.lastScan) })}` : ` · ${t('qr.noScans')}`}
                </div>
              </div>
              <button className={selected === r.code ? 'btn-card on' : 'btn-card'} aria-pressed={selected === r.code} onClick={() => onSelect(selected === r.code ? null : r.code)}>
                {selected === r.code ? <><Icon name="check" />{t('qr.onPoster')}</> : t('qr.useOnPoster')}
              </button>
              <button className="ibtn" title={t('common.shareLink')} aria-label={t('qr.shareFor', { name: r.name })} onClick={() => share(b.name, r.name, reviewQrLink(b.publicSlug, r.code), toast)}><Icon name="share" /></button>
              <button className="ibtn" title={t('common.rename')} aria-label={t('qr.renameAria', { name: r.name })} onClick={() => setEditing(r)}><Icon name="edit" /></button>
              <button className="ibtn" title={t('common.delete')} aria-label={t('qr.deleteAria', { name: r.name })} onClick={() => setDeleting(r)}><Icon name="delete" color="var(--danger)" /></button>
            </div>
          ))}
        </Card>
      )}
      <Gap h={8} />
      <button className="tbtn" disabled={rows.length >= 20} onClick={() => setEditing('new')}><Icon name="add" />{t('qr.add')}</button>
      {rows.length >= 20 && <span className="muted" style={{ fontSize: 'var(--fs-chip)', marginLeft: 8 }}>{t('qr.max')}</span>}
      {editing && <NameSheet current={editing === 'new' ? null : editing} onClose={() => setEditing(null)} />}
      {deleting && (
        <ConfirmDialog
          title={t('qr.confirm.title', { name: deleting.name })}
          body={t('qr.confirm.body')}
          action={t('qr.confirm.action')}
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
  useLang();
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
    <Sheet label={current ? t('qr.rename.title') : t('qr.new.title')} onClose={() => !busy && onClose()}>
      <h2 className="h-small">{current ? t('qr.rename.title') : t('qr.new.title')}</h2>
      <Gap h={16} />
      <label className="field" htmlFor="qr-name">
        <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{t('qr.nameLabel')}</span>
        <input id="qr-name" className="input" autoFocus maxLength={40} placeholder={t('qr.namePlaceholder')} value={name} onChange={(e) => setName(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && ok && !busy && save()} />
      </label>
      <Gap h={16} />
      <div className="row" style={{ gap: 8, justifyContent: 'flex-end' }}>
        <button className="tbtn" disabled={busy} onClick={onClose}>{t('common.cancel')}</button>
        <button className="btn-primary" disabled={!ok || busy} onClick={save}>{current ? t('common.save') : t('common.add')}</button>
      </div>
    </Sheet>
  );
}
