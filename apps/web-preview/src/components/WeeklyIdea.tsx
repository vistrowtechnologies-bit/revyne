// Weekly post idea (build order step 2, moved from Home to the Posts page by the navigation change).
// Shows one AI idea for the week; the owner edits it in Create Post and confirms before anything
// goes to Google.
import { useState, type ReactNode } from 'react';
import { useStore, useSuggestion } from '../store';
import { anotherSuggestion, dismissSuggestion } from '../lib/api';
import { invalidate } from '../lib/query';
import { Card, GradientButton, Icon, IconTile, StatusPill } from '../ui';
import { ListSkeleton } from '../widgets';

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
  const q = useSuggestion();
  const [busy, setBusy] = useState<'another' | 'dismiss' | null>(null);
  const [note, setNote] = useState<string | null>(null);
  const [hidden, setHidden] = useState(false);
  const sug = q.data;

  if (hidden) return null;
  if (q.error && !sug) {
    return (
      <Section title="This week's idea">
        <Card pad={18}>
          <div className="row" style={{ gap: 14 }}>
            <IconTile icon="cloud_off" bg="var(--amber-soft)" fg="var(--amber-ink)" />
            <div className="grow" style={{ minWidth: 0 }}>
              <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>This week's idea isn't ready</div>
              <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>{(q.error as Error)?.message || "Couldn't load this week's idea. Please try again."}</div>
            </div>
            <button className="tbtn" onClick={q.reload}><Icon name="refresh" />Retry</button>
          </div>
        </Card>
      </Section>
    );
  }
  if (!sug && q.loading) return <Section title="This week's idea"><ListSkeleton rows={2} /></Section>;
  if (!sug) return null;

  const another = async () => {
    setBusy('another');
    setNote(null);
    try {
      const r = await anotherSuggestion(sug.id);
      if (r.limit) setNote(r.limit);
      else await invalidate('suggestion', 'suggestion-history');
    } catch (e) {
      setNote((e as Error).message || "Couldn't get another idea right now. Please try again.");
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
    <Section title="This week's idea">
      <Card pad={18}>
        <div className="row" style={{ gap: 14, alignItems: 'flex-start' }}>
          <IconTile icon="auto_awesome" fill />
          <div className="grow" style={{ minWidth: 0 }}>
            {sug.kind !== 'evergreen' && (
              <div style={{ marginBottom: 6 }}>
                <StatusPill label={sug.festival ? `Festival · ${sug.festival}` : 'Festival'} bg="var(--amber-soft)" fg="var(--amber-ink)" />
              </div>
            )}
            <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{sug.topic}</div>
            <div className="muted clamp" style={{ WebkitLineClamp: 4, fontSize: 'var(--fs-body)', marginTop: 4, whiteSpace: 'pre-line' }}>{sug.summary}</div>
            {sug.imageHint && (
              <div className="row" style={{ gap: 6, marginTop: 10, alignItems: 'flex-start' }}>
                <Icon name="photo_camera" size={18} color="var(--muted)" />
                <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>Photo idea: {sug.imageHint}</span>
              </div>
            )}
          </div>
        </div>
        <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 12 }}>
          An AI draft for you to edit. Nothing is posted until you review it and confirm.
        </div>
        {note && <div role="status" style={{ fontSize: 'var(--fs-chip)', fontWeight: 700, color: 'var(--amber-ink)', marginTop: 8 }}>{note}</div>}
        <div className="row" style={{ gap: 8, marginTop: 14, flexWrap: 'wrap' }}>
          <div style={{ flex: '1 1 180px' }}>
            <GradientButton label="Review & post" icon="edit" disabled={busy !== null} onClick={() => s.go('new-post', `suggestion=${encodeURIComponent(sug.id)}`)} />
          </div>
          <button className="tbtn" onClick={another} disabled={busy !== null}>
            {busy === 'another' ? <span className="spinner" style={{ width: 16, height: 16, borderWidth: 2 }} /> : <Icon name="refresh" />}Another idea
          </button>
          <button className="tbtn" onClick={dismiss} disabled={busy !== null}>Not now</button>
        </div>
      </Card>
    </Section>
  );
}
