// "Complete your profile": segmented bar, "x of 6 steps", the next step, and (on Google Profile) the full list.
// Steps come from lib/profileSteps.ts (real data only). Opening an editor saves nothing by itself.
import { useState } from 'react';
import { useBusiness, usePhotos, usePosts, useProfile, useScheduled, useStore } from '../store';
import { profileSteps, type StepFix } from '../lib/profileSteps';
import { ProfileEditor, type EditorKind } from '../screens/Editors';
import { Card, Icon } from '../ui';
import { t, useLang } from '../i18n';

export default function ProfileSteps({ full = false }: { full?: boolean }) {
  const s = useStore();
  useLang();
  const b = useBusiness();
  const profile = useProfile();
  const photos = usePhotos();
  const posts = usePosts();
  const scheduled = useScheduled();
  const [open, setOpen] = useState(false);
  const [editor, setEditor] = useState<EditorKind | null>(null);
  const verified = b.isVerified;
  // Wait for the data so the bar does not flash steps that turn out to be done.
  if (verified && (!profile.data || (!photos.data && !photos.error) || (!posts.data && !posts.error) || !scheduled.data)) return null;
  const postCount = posts.data && scheduled.data ? posts.data.length + scheduled.data.filter((x) => x.status !== 'failed').length : undefined;
  const r = profileSteps({ linked: verified, profile: profile.data?.profile ?? null, photos: photos.data?.total, posts: postCount });
  const go = (f: StepFix) => (f.editor && profile.data ? setEditor(f.editor) : s.go(f.route, f.query));
  const host = editor && profile.data ? <ProfileEditor kind={editor} profile={profile.data.profile} onClose={() => setEditor(null)} /> : null;

  if (!r.next) {
    return (
      <Card pad={18}>
        <div className="row" style={{ gap: 12 }}>
          <Icon name="check_circle" fill color="var(--success)" />
          <div className="grow">
            <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{t('steps.complete.title')}</div>
            <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>{t('steps.complete.body', { total: r.total })}</div>
          </div>
        </div>
      </Card>
    );
  }
  return (
    <Card pad={18}>
      <div className="row" style={{ gap: 12 }}>
        <div className="grow" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{t('steps.title')}</div>
        <span className="post-count">{t('steps.count', { done: r.done, total: r.total })}</span>
      </div>
      <div className="complete-bar" role="progressbar" aria-valuemin={0} aria-valuemax={r.total} aria-valuenow={r.done} aria-label={t('steps.aria')}>
        {r.steps.map((st) => <span key={st.key} className={st.done ? 'on' : ''} />)}
      </div>
      <div className="row" style={{ gap: 12, marginTop: 10 }}>
        <div className="grow muted" style={{ fontSize: 'var(--fs-body)' }}>{t('steps.next', { label: r.next.label })}</div>
        <button className="btn-card" onClick={() => go(r.next!.fix)}>{t('steps.doIt')}</button>
      </div>
      {full && (
        <>
          <button className="tbtn" aria-expanded={open} onClick={() => setOpen(!open)} style={{ marginTop: 6 }}>{open ? t('steps.hide') : t('steps.showAll')}</button>
          {open && (
            <div role="list">
              {r.steps.map((st) => (
                <div key={st.key} role="listitem" className="row" style={{ gap: 12, padding: '8px 0' }}>
                  <Icon name={st.done ? 'check_circle' : 'radio_button_unchecked'} fill={st.done} color={st.done ? 'var(--success)' : 'var(--muted)'} />
                  <div className="grow" style={{ fontWeight: 700, fontSize: 'var(--fs-body)', color: st.done ? 'var(--muted)' : undefined }}>{st.label}</div>
                  {!st.done && <button className="btn-card" onClick={() => go(st.fix)}>{st.fix.editor ? t('common.edit') : t('steps.open')}</button>}
                </div>
              ))}
            </div>
          )}
        </>
      )}
      {host}
    </Card>
  );
}
