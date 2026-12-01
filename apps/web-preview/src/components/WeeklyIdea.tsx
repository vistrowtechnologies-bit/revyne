// Weekly post idea (build order step 2, moved from Home to the Posts page by the navigation change).
// Shows one AI idea for the week; the owner edits it in Create Post and confirms before anything
// goes to Google.
import { useState, type ReactNode } from 'react';
import { useStore, useSuggestion } from '../store';
import { anotherSuggestion, dismissSuggestion } from '../lib/api';
import { invalidate } from '../lib/query';
import { Card, Icon, IconTile, StatusPill } from '../ui';
import { ListSkeleton } from '../widgets';
import { t, useLang } from '../i18n';

function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <div className="col">
      <div className="section-row" style={{ minHeight: 28, marginBottom: 8 }}>
        <span className="section">{title}</span>
      </div>
      {children}
    </div>
  );
}

export default function WeeklyIdea() {
  const s = useStore();
  useLang();
  const q = useSuggestion();
  const [busy, setBusy] = useState<'another' | 'dismiss' | null>(null);
  const [note, setNote] = useState<string | null>(null);
  const [hidden, setHidden] = useState(false);
  const sug = q.data;

  if (hidden) return null;
  if (q.error && !sug) {
    return (
      <Section title={t('idea.title')}>
        <Card pad={18}>
          <div className="row" style={{ gap: 14 }}>
            <IconTile icon="cloud_off" bg="var(--amber-soft)" fg="var(--amber-ink)" />
            <div className="grow" style={{ minWidth: 0 }}>
              <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{t('idea.notReady')}</div>
              <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>{(q.error as Error)?.message || t('idea.loadError')}</div>
            </div>
            <button className="tbtn" onClick={q.reload}><Icon name="refresh" />{t('common.retry')}</button>
          </div>
        </Card>
      </Section>
    );
  }
  if (!sug && q.loading) return <Section title={t('idea.title')}><ListSkeleton rows={2} /></Section>;
  if (!sug) return null;

  const another = async () => {
    setBusy('another');
    setNote(null);
    try {
      const r = await anotherSuggestion(sug.id);
      if (r.limit) setNote(r.limit);
      else await invalidate('suggestion', 'suggestion-history');
    } catch (e) {
      setNote((e as Error).message || t('idea.anotherFailed'));
    } finally {
      setBusy(null);
    }
  };
  const dismiss = async () => {
    setBusy('dismiss');
    setHidden(true);
    try {
      await dismissSuggestion(sug.id);
    } catch {
      /* hidden for now; it may come back on reload */
    }
    invalidate('suggestion', 'suggestion-history');
  };

  return (
    <Section title={t('idea.title')}>
      <Card pad={18}>
        <div className="row" style={{ gap: 14, alignItems: 'flex-start' }}>
          <IconTile icon="auto_awesome" fill />
          <div className="grow" style={{ minWidth: 0 }}>
            {sug.kind !== 'evergreen' && (
              <div style={{ marginBottom: 6 }}>
                <StatusPill label={sug.festival ? t('idea.festivalNamed', { name: sug.festival }) : t('idea.festival')} bg="var(--amber-soft)" fg="var(--amber-ink)" />
              </div>
            )}
            <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{sug.topic}</div>
            <div className="muted clamp" style={{ WebkitLineClamp: 4, fontSize: 'var(--fs-body)', marginTop: 4, whiteSpace: 'pre-line' }}>{sug.summary}</div>
            {sug.imageHint && (
              <div className="row" style={{ gap: 6, marginTop: 10, alignItems: 'flex-start' }}>
                <Icon name="photo_camera" size={18} color="var(--muted)" />
                <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{t('idea.photoIdea', { hint: sug.imageHint })}</span>
              </div>
            )}
          </div>
        </div>
        <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 12 }}>
          {t('idea.note')}
        </div>
        {note && <div role="status" style={{ fontSize: 'var(--fs-chip)', fontWeight: 700, color: 'var(--amber-ink)', marginTop: 8 }}>{note}</div>}
        <div className="row" style={{ gap: 8, marginTop: 14, flexWrap: 'wrap' }}>
          <button className="btn-card" disabled={busy !== null} onClick={() => s.go('new-post', `suggestion=${encodeURIComponent(sug.id)}`)}>{t('idea.reviewPost')}</button>
          <div className="grow" />
          <button className="tbtn" onClick={another} disabled={busy !== null}>
            {busy === 'another' ? <span className="spinner" style={{ width: 16, height: 16, borderWidth: 2 }} /> : <Icon name="refresh" />}{t('idea.another')}
          </button>
          <button className="tbtn" onClick={dismiss} disabled={busy !== null}>{t('common.notNow')}</button>
        </div>
      </Card>
    </Section>
  );
}
