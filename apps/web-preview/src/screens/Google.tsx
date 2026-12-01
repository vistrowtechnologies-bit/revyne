// lib/features/google_profile/google_profile_screen.dart + profile_panel.dart + google_content/content_sections.dart
import { useState, type ReactNode } from 'react';
import '../components/kit/kit.css';
import '../styles.google.css';
import { useBusiness, useGoogleReviews, useInsights, useProfile, useStore } from '../store';
import { invalidate, useQuery } from '../lib/query';
import * as api from '../lib/api';
import { connectGoogleProfile, GoogleCancelled } from '../lib/google';
import { t, tn, useLang } from '../i18n';
import { scoreLabel, scoreTip } from '../lib/scoreText';
import { Card, ConfirmDialog, EmptyState, Gap, GradientCard, Icon, IconTile, ScoreRing, SectionHeader, Sheet, StatusPill, useToast } from '../ui';
import { CardLoading } from '../widgets';
import { ReconnectButton, isReconnect } from '../components/ReconnectGoogle';
import { ProfileEditor, type EditorKind } from './Editors';
import ProfileSteps from '../components/ProfileSteps';
import { openStatus, weekRows } from '../lib/hours';

const UNLOCKS: [string, string][] = [
  ['reviews', 'reviews'],
  ['add_photo_alternate', 'posts'],
  ['insights', 'insights'],
];

export default function GoogleScreen() {
  const s = useStore();
  useLang();
  const b = useBusiness();
  const toast = useToast();
  const verified = b.isVerified;
  const [busy, setBusy] = useState(false);
  const [locations, setLocations] = useState<api.LocationOption[] | null>(null);
  const [editor, setEditor] = useState<EditorKind | null>(null);

  /** Stored connection first (no second consent), otherwise the Google popup; then pick a profile. */
  const connect = async () => {
    setBusy(true);
    let message = '';
    try {
      let r = await api.gbpLocations();
      if (r.status !== 'ok' || r.locations.length === 0) r = await connectGoogleProfile();
      if (r.status === 'api_not_approved') message = t('google.toast.notApproved');
      else if (r.status === 'missing_scope') message = t('google.toast.missingScope');
      else if (r.status === 'ok' && r.locations.length === 0) message = t('google.toast.noProfile');
      else if (r.status === 'ok') setLocations(r.locations);
      else message = t('google.toast.connectFailed');
    } catch (e) {
      if (!(e instanceof GoogleCancelled)) message = (e as Error).message || t('google.toast.connectFailed');
    }
    setBusy(false);
    if (message) toast(message);
  };

  const pick = async (choice: api.LocationOption) => {
    setLocations(null);
    try {
      const r = await api.claimLocation(choice);
      if (r.status === 'ok') {
        toast(t('google.toast.linked', { title: choice.title }));
        invalidate('business');
      } else
        toast(
          r.status === 'location_taken'
            ? t('google.toast.taken')
            : r.status === 'already_has_business'
              ? t('google.toast.alreadyHas')
              : r.status === 'not_found'
                ? t('google.toast.notFound')
                : t('google.toast.linkFailed'),
        );
    } catch (e) {
      toast((e as Error).message || t('google.toast.linkFailed'));
    }
  };

  return (
    <div className="page google-page">
      <div className="row">
        <h1 className="h-medium grow">{t('title.manageGoogleProfile')}</h1>
        {verified && (
          <div className="page-action"><button className="btn-primary" onClick={() => s.go('new-post')}><Icon name="edit_note" />{t('title.createPost')}</button></div>
        )}
        {verified && (
          <button className="ibtn" title={t('common.refresh')} onClick={() => invalidate('profile', 'greviews', 'posts', 'photos', 'scheduled', 'insights')}>
            <Icon name="refresh" color="var(--muted)" />
          </button>
        )}
      </div>
      <Gap h={24} />
      {verified ? (
        <ProfileHeader onEdit={setEditor} />
      ) : (
      <GradientCard>
        <div className="row">
          <div style={{ width: 48, height: 48, borderRadius: 14, background: 'rgba(255,255,255,.18)', display: 'grid', placeItems: 'center' }}>
            <Icon name="storefront" fill />
          </div>
          <div className="grow" />
          <span style={{ padding: '5px 10px', background: 'rgba(255,255,255,.18)', borderRadius: 999, fontWeight: 700, fontSize: 'var(--fs-chip)' }}>{verified ? t('google.connected') : t('nav.notConnected')}</span>
        </div>
        <Gap h={16} />
        <div style={{ fontSize: 22, fontWeight: 800, lineHeight: 1.25 }}>{verified ? b.name : t('google.connectTitle')}</div>
        <div style={{ marginTop: 6, color: '#fff', fontSize: 'var(--fs-card-title)' }}>
          {verified ? [b.city, t('google.linked')].filter(Boolean).join(' · ') : t('google.useAccount')}
        </div>
        {!verified && (
          <button className="obtn" disabled={busy} onClick={connect} style={{ marginTop: 16, background: '#fff', border: 0 }}>
            {busy ? <span className="spinner" /> : <Icon name="link" />}
            {t('home.connect.button')}
          </button>
        )}
      </GradientCard>
      )}

      {!verified ? (
        <>
          <Gap h={24} />
          <SectionHeader title={t('google.unlocks')} />
          <Gap h={8} />
          <div className="col" style={{ gap: 12 }}>
            {UNLOCKS.map(([icon, id]) => (
              <Card key={id} pad={18}>
                <div className="row" style={{ gap: 16, alignItems: 'flex-start' }}>
                  <IconTile icon={icon} />
                  <div>
                    <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{t(`google.unlock.${id}.title`)}</div>
                    <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>{t(`google.unlock.${id}.body`)}</div>
                  </div>
                </div>
              </Card>
            ))}
          </div>
        </>
      ) : (
        <>
          {/* Manage Google Profile (navigation change, 27 Nov): posts and photos now have their own pages.
              Desktop (>= 1100 px): profile on the left; score, stats and reviews in a sticky rail on the right. */}
          <div className="gp-layout">
            <div className="gp-main">
              <section className="gp-details"><ProfileDetailsSection onEdit={setEditor} /></section>
            </div>
            <aside className="gp-rail" aria-label={t('google.railAria')}>
              <section className="gp-score"><ProfilePanel onEdit={setEditor} /><Gap h={16} /><ProfileSteps full /></section>
              <section className="gp-stats">
                <SectionHeader title={t('nav.googleStats')} />
                <Gap h={8} />
                <InsightsCard />
              </section>
              <section className="gp-reviews">
                <SectionHeader title={t('home.kpi.googleReviews')} />
                <Gap h={8} />
                <ReviewsShortcut />
              </section>
            </aside>
          </div>
          {editor && <EditorHost kind={editor} onClose={() => setEditor(null)} />}
        </>
      )}

      {locations && (
        <Sheet label={t('google.choose.title')} onClose={() => setLocations(null)}>
          <h2 className="h-small">{t('google.choose.title')}</h2>
          <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>{t('google.choose.body')}</div>
          <Gap h={16} />
          <div className="col" style={{ gap: 12 }}>
            {locations.map((l) => (
              <Card key={l.location} pad={16} onClick={l.takenByOther ? undefined : () => pick(l)}>
                <div className="row" style={{ gap: 16 }}>
                  <IconTile icon="storefront" fill />
                  <div className="grow">
                    <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{l.title || t('google.choose.unnamed')}</div>
                    {(l.city || l.takenByOther) && <div style={{ color: l.takenByOther ? 'var(--danger)' : 'var(--muted)', fontSize: 'var(--fs-body)' }}>{l.takenByOther ? t('google.choose.taken') : l.city}</div>}
                  </div>
                  {!l.takenByOther && <Icon name="chevron_right" color="var(--muted)" />}
                </div>
              </Card>
            ))}
          </div>
        </Sheet>
      )}
    </div>
  );
}

function EditorHost({ kind, onClose }: { kind: EditorKind; onClose: () => void }) {
  const p = useProfile();
  if (!p.data) return null;
  return <ProfileEditor kind={kind} profile={p.data.profile} onClose={onClose} />;
}

function InsightsCard() {
  const s = useStore();
  useLang();
  const q = useInsights({ days: 28 });
  const v = q.data;
  return (
    <Card pad={18} onClick={() => s.go('stats')}>
      <div className="row" style={{ gap: 16 }}>
        <IconTile icon="insights" />
        <div className="grow">
          <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{v ? `${tn('google.stats.view', v.totals.views, { n: v.totals.views.toLocaleString('en-IN') })} · ${tn('google.stats.action', v.totals.actions, { n: v.totals.actions.toLocaleString('en-IN') })}` : q.error ? t('google.unlock.insights.title') : t('google.stats.loading')}</div>
          <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 2 }}>
            {v ? t('google.stats.sub', { calls: tn('home.kpi.call', v.totals.calls, { n: v.totals.calls.toLocaleString('en-IN') }), directions: tn('home.kpi.direction', v.totals.directions, { n: v.totals.directions.toLocaleString('en-IN') }) }) : q.error ? q.error.message || t('google.stats.retry') : t('home.kpi.last28Google')}
          </div>
        </div>
        <Icon name="chevron_right" color="var(--muted)" />
      </div>
    </Card>
  );
}

/** Opens what fixes a score task (openProfileAction). */
function useScoreAction(onEdit: (k: EditorKind) => void) {
  const s = useStore();
  return (a: api.ScoreAction) => {
    if (a === 'description' || a === 'hours' || a === 'phone' || a === 'website') onEdit(a);
    else if (a === 'get_reviews') s.go('get-reviews');
    else if (a === 'reply') s.go('reviews');
    else if (a === 'photos') s.go('photos');
    else if (a === 'posts') s.go('posts');
  };
}

function ProfilePanel({ onEdit }: { onEdit: (k: EditorKind) => void }) {
  useLang();
  const p = useProfile();
  const act = useScoreAction(onEdit);
  const [all, setAll] = useState(false);
  if (p.error) {
    if (isReconnect(p.error)) return <div className="col" style={{ gap: 12, alignItems: 'center' }}><EmptyState icon="link_off" title={t('reviews.err.reconnect.title')} body={t('google.reconnect.body')} /><ReconnectButton /></div>;
    return <EmptyState icon="cloud_off" title={t('google.loadError')} body={p.error.message || t('common.pleaseTryAgain')} />;
  }
  if (!p.data) return <CardLoading />;
  const v = p.data;
  const tasks = v.tasks;
  const shown = all ? tasks : tasks.slice(0, 3);
  const verdict = v.score >= 80 ? t('home.score.strong') : v.score >= 55 ? t('home.score.good') : t('home.score.room');
  return (
    <Card pad={18}>
      <div className="row" style={{ gap: 16 }}>
        <ScoreRing score={v.score} size={76} />
        <div className="grow">
          <div style={{ fontWeight: 800, fontSize: 'var(--fs-section)' }}>{t('home.score.title')}</div>
          <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 2 }}>{verdict}</div>
          {tasks.length > 0 && <div style={{ color: 'var(--violet)', fontWeight: 700, fontSize: 'var(--fs-body)', marginTop: 2 }}>{tn('home.score.ways', tasks.length)}</div>}
        </div>
      </div>
      {shown.length > 0 && (
        <>
          <Gap h={16} />
          <hr className="divider" />
          {shown.map((k) => (
            <button key={k.key} className="row" disabled={k.action === 'none'} onClick={() => act(k.action)} style={{ width: '100%', padding: '10px 0', textAlign: 'left', alignItems: 'flex-start', gap: 12 }}>
              <span style={{ padding: '3px 8px', background: 'var(--success-soft)', color: 'var(--success)', fontWeight: 800, fontSize: 'var(--fs-chip)', borderRadius: 999 }}>+{k.max - k.earned}</span>
              <div className="grow">
                <div style={{ fontWeight: 700, fontSize: 'var(--fs-card-title)' }}>{scoreLabel(k)}</div>
                {scoreTip(k) && <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{scoreTip(k)}</div>}
              </div>
              {k.action !== 'none' && <Icon name="chevron_right" color="var(--muted)" />}
            </button>
          ))}
          {tasks.length > 3 && (
            <div style={{ textAlign: 'center' }}>
              <button className="tbtn" onClick={() => setAll(!all)}>{all ? t('google.showFewer') : t('google.showAll', { n: tasks.length })}</button>
            </div>
          )}
        </>
      )}
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 4 }}>{t('google.scoreNote')}</div>
    </Card>
  );
}


function ProfileDetailsSection({ onEdit }: { onEdit: (k: EditorKind) => void }) {
  useLang();
  const q = useProfile();
  const b = useBusiness();
  const [changes, setChanges] = useState(false);
  if (!q.data) return null;
  const p = q.data.profile;
  const status = openStatus(p.hours, p.specialHours, new Date());
  const days = weekRows(p.hours);
  const todayIdx = (new Date().getDay() + 6) % 7; // Monday = 0
  // Editable rows are buttons; read-only rows (address, category) are plain rows, not disabled buttons.
  const row = (icon: string, label: string, value: string, missing: boolean, kind?: EditorKind, extra?: ReactNode) => {
    const body = (
      <>
        <Icon name={icon} color="var(--violet)" />
        <div className="grow" style={{ paddingLeft: 2, textAlign: 'left' }}>
          <div style={{ fontWeight: 700, fontSize: 'var(--fs-card-title)' }}>{label}</div>
          <div className="clamp" style={{ WebkitLineClamp: 2, color: missing ? 'var(--danger)' : 'var(--muted)', fontSize: 'var(--fs-body)' }}>{value}</div>
          {extra}
        </div>
        {kind && <Icon name="edit" size={20} color="var(--muted)" />}
      </>
    );
    return kind ? (
      <button className="list-row tap" onClick={() => onEdit(kind)} style={{ padding: '12px 16px' }}>{body}</button>
    ) : (
      <div className="list-row" style={{ padding: '12px 16px' }}>{body}</div>
    );
  };
  return (
    <>
      {(p.hasPendingEdits || p.googleUpdated) && (
        <Card pad="6px 0" style={{ marginBottom: 16 }}>
          {p.hasPendingEdits && (
            <div className="row" style={{ gap: 8, margin: '8px 12px', padding: 12, background: 'var(--amber-soft)', borderRadius: 14, fontSize: 'var(--fs-chip)', color: 'var(--amber-ink)' }}>
              <Icon name="hourglass_top" size={18} color="var(--amber-ink)" />
              {t('google.pendingEdits')}
            </div>
          )}
          {p.googleUpdated && (
            <div className="row" style={{ gap: 8, margin: '8px 12px', padding: '10px 4px 10px 12px', background: 'var(--danger-soft)', borderRadius: 14, fontSize: 'var(--fs-chip)' }}>
              <Icon name="info" size={18} color="var(--danger)" />
              <span className="grow">{t('google.googleUpdated')}</span>
              <button className="tbtn" onClick={() => setChanges(true)}>{t('google.check')}</button>
            </div>
          )}
        </Card>
      )}

      {/* Step 5: opening hours day by day with an open-now badge */}
      <div className="row">
        <div className="grow"><SectionHeader title={t('google.hours.title')} /></div>
        <button className="tbtn" onClick={() => onEdit('hours')} aria-label={t('google.hours.editAria')}><Icon name="edit" />{t('common.edit')}</button>
      </div>
      <Gap h={8} />
      <Card pad="14px 16px">
        <span className={`open-pill ${status.state}`}>{status.text}</span>
        {p.hours.length > 0 && (
          <div className="week-hours">
            {days.map((d, i) => (
              <div key={d.day} className={`wh-row${i === todayIdx ? ' today' : ''}${d.closed ? ' closed' : ''}`}>
                <span>{d.short}</span>
                <span>{d.text}</span>
              </div>
            ))}
          </div>
        )}
        <hr className="divider" style={{ margin: '12px 0 4px' }} />
        <button className="list-row tap" onClick={() => onEdit('specialHours')} style={{ padding: '8px 0' }}>
          <Icon name="event_busy" color="var(--violet)" />
          <div className="grow" style={{ paddingLeft: 2, textAlign: 'left' }}>
            <div style={{ fontWeight: 700, fontSize: 'var(--fs-card-title)' }}>{t('google.holiday.title')}</div>
            <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>{p.specialHours.length ? tn('google.holiday.set', p.specialHours.length) : t('google.holiday.none')}</div>
          </div>
          <Icon name="edit" size={20} color="var(--muted)" />
        </button>
      </Card>

      <Gap h={24} />
      <SectionHeader title={t('google.contact.title')} />
      <Gap h={8} />
      <Card pad="6px 0">
        {row('call', t('google.contact.phone'), p.phone || t('google.notSet'), !p.phone, 'phone')}
        <hr className="divider" style={{ marginLeft: 56 }} />
        {row('language', t('google.contact.website'), p.website || t('google.notSet'), !p.website, 'website')}
        <hr className="divider" style={{ marginLeft: 56 }} />
        {row('map', t('google.contact.address'), b.address || t('google.addressNone'), !b.address, undefined, <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 2 }}>{t('google.addressNote')}</div>)}
        {p.primaryCategory && (
          <>
            <hr className="divider" style={{ marginLeft: 56 }} />
            {row('category', t('google.contact.category'), [p.primaryCategory, ...p.additionalCategories].join(', '), false)}
          </>
        )}
      </Card>
      {changes && <GoogleChangesSheet onClose={() => setChanges(false)} />}
    </>
  );
}

/** Step 5: the profile as customers see it on Google: name, category and city, the full
 *  description with "Rewrite with AI", and a link to the live listing. */
function ProfileHeader({ onEdit }: { onEdit: (k: EditorKind) => void }) {
  useLang();
  const b = useBusiness();
  const q = useProfile();
  const [more, setMore] = useState(false);
  const p = q.data?.profile;
  const desc = p?.description ?? '';
  return (
    <Card pad={0} className="flat profile-head">
      <div className="ph-cover" />
      <div className="ph-body">
        <div className="ph-logo"><Icon name="storefront" fill size={30} color="var(--violet)" /></div>
        <div className="row" style={{ gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
          <h2 className="h-small" style={{ margin: 0, flex: '1 1 200px', minWidth: 0, overflowWrap: 'anywhere' }}>
            {p?.title || b.name}
          </h2>
          <StatusPill label={t('nav.onGoogle')} bg="var(--success-soft)" fg="var(--success)" dot />
          {p?.mapsUri && (
            <a className="tbtn" href={p.mapsUri} target="_blank" rel="noopener noreferrer"><Icon name="open_in_new" />{t('google.openInGoogle')}</a>
          )}
        </div>
        <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 2 }}>{[p?.primaryCategory, b.city].filter(Boolean).join(' · ') || t('google.linked')}</div>
        <Gap h={12} />
        {!q.data ? (
          <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>{q.error ? t('google.loadErrorDot') : t('common.loading')}</div>
        ) : desc ? (
          <>
            <div className={more ? '' : 'clamp'} style={{ WebkitLineClamp: 4, fontSize: 'var(--fs-card-title)', lineHeight: 1.55, whiteSpace: 'pre-wrap' }}>{desc}</div>
            {desc.length > 240 && <button className="tbtn" style={{ marginLeft: -12 }} onClick={() => setMore(!more)}>{more ? t('google.showLess') : t('google.showMore')}</button>}
          </>
        ) : (
          <div style={{ color: 'var(--danger)', fontSize: 'var(--fs-body)' }}>{t('google.noDescription')}</div>
        )}
        <Gap h={12} />
        <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
          <button className="ai-btn" onClick={() => onEdit('description')}><Icon name="auto_awesome" fill />{desc ? t('createPost.rewriteAi') : t('createPost.writeWithAi')}</button>
          <button className="tbtn" onClick={() => onEdit('description')} aria-label={t('google.editDescription')}><Icon name="edit" />{t('common.edit')}</button>
        </div>
        <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 8 }}>{t('google.aiNote')}</div>
      </div>
    </Card>
  );
}

/** "Google changed some of your details": each change side by side; keep yours or take Google's. */
function GoogleChangesSheet({ onClose }: { onClose: () => void }) {
  useLang();
  const toast = useToast();
  const q = useQuery('google-changes', api.googleChanges);
  const [pick, setPick] = useState<{ c: api.GoogleChange; keep: boolean } | null>(null);
  const [busy, setBusy] = useState<string | null>(null);

  const apply = async () => {
    const { c, keep } = pick!;
    setPick(null);
    setBusy(c.field);
    try {
      await api.updateProfile(c.field, keep ? c.mineValue : c.googleValue);
      toast(keep ? t('google.changes.toast.kept') : t('google.changes.toast.usingGoogles'));
      await invalidate('profile', 'activity', 'google-changes');
    } catch (e) {
      toast((e as Error).message || t('google.changes.toast.failed'));
    } finally {
      setBusy(null);
    }
  };

  return (
    <Sheet label={t('google.changes.title')} onClose={onClose}>
      <h2 className="h-small">{t('google.changes.title')}</h2>
      <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>
        {t('google.changes.intro')}
      </div>
      <Gap h={16} />
      {q.error ? (
        <EmptyState icon="cloud_off" title={t('google.changes.loadError')} body={q.error.message || t('common.pleaseTryAgain')} />
      ) : !q.data ? (
        <CardLoading />
      ) : q.data.changes.length === 0 ? (
        <EmptyState icon="task_alt" title={t('google.changes.none.title')} body={t('google.changes.none.body')} />
      ) : (
        <div className="col" style={{ gap: 12 }}>
          {q.data.changes.map((c) => (
            <Card key={c.field} pad={16}>
              <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{c.label}</div>
              {(c.mine || c.google) && (
                <div className="changes-grid">
                  <div className="change-box">
                    <div className="change-tag">{t('google.changes.yours')}</div>
                    <div className="change-val">{c.mine}</div>
                    {c.field === 'latlng' && c.mine !== 'Not set' && <PinMap q={c.mine} />}
                  </div>
                  <div className="change-box google">
                    <div className="change-tag">{t('google.changes.googles')}</div>
                    <div className="change-val">{c.google}</div>
                    {c.field === 'latlng' && c.google !== 'Not set' && <PinMap q={c.google} />}
                  </div>
                </div>
              )}
              {c.editable ? (
                <div className="row" style={{ gap: 8, marginTop: 12, flexWrap: 'wrap' }}>
                  <button className="obtn" style={{ flex: 1, minHeight: 44, fontSize: 'var(--fs-card-title)' }} disabled={!!busy} onClick={() => setPick({ c, keep: true })}>
                    {busy === c.field ? <span className="spinner" /> : <Icon name="undo" />}{t('google.changes.keepMine')}
                  </button>
                  <button className="obtn" style={{ flex: 1, minHeight: 44, fontSize: 'var(--fs-card-title)' }} disabled={!!busy} onClick={() => setPick({ c, keep: false })}>
                    <Icon name="check" />{t('google.changes.useGoogles')}
                  </button>
                </div>
              ) : (
                <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 10 }}>
                  {c.field === 'latlng' ? pinNote(c) : t('google.changes.cantChange')}{' '}
                  <a href="https://business.google.com/" target="_blank" rel="noopener" style={{ color: 'var(--violet)', fontWeight: 700 }}>{t('google.changes.openGbp')}</a>
                </div>
              )}
            </Card>
          ))}
        </div>
      )}
      {q.data?.mapsUri && (
        <div style={{ textAlign: 'center', marginTop: 12 }}>
          <button className="tbtn" onClick={() => window.open(q.data!.mapsUri!, '_blank', 'noopener')}><Icon name="map" />{t('google.changes.seeMaps')}</button>
        </div>
      )}
      {pick && (
        <ConfirmDialog
          title={pick.keep ? t('google.changes.confirmKeep.title') : t('google.changes.confirmUse.title')}
          body={t('google.changes.confirm.body', { label: pick.c.label, value: (pick.keep ? pick.c.mine : pick.c.google).slice(0, 160) })}
          action={pick.keep ? t('google.changes.keepMine') : t('google.changes.useGoogles')}
          onCancel={() => setPick(null)}
          onConfirm={apply}
        />
      )}
    </Sheet>
  );
}

/** "Google moved your pin about 6 m" — haversine distance between the two pins. */
function pinNote(c: api.GoogleChange) {
  const a = c.mineValue as { latitude: number; longitude: number } | null;
  const b = c.googleValue as { latitude: number; longitude: number } | null;
  if (!a || !b) return t('google.pin.noPoints');
  const rad = (d: number) => (d * Math.PI) / 180;
  const h = Math.sin(rad(b.latitude - a.latitude) / 2) ** 2 + Math.cos(rad(a.latitude)) * Math.cos(rad(b.latitude)) * Math.sin(rad(b.longitude - a.longitude) / 2) ** 2;
  const m = 2 * 6371000 * Math.asin(Math.sqrt(h));
  const dist = m < 1000 ? `${Math.max(1, Math.round(m))} m` : `${(m / 1000).toFixed(1)} km`;
  return m < 30 ? t('google.pin.near', { dist }) : t('google.pin.far', { dist });
}

/** A small embedded Google map centred on one pin, with a link to open it full size. */
function PinMap({ q }: { q: string }) {
  return (
    <>
      <iframe
        title={t('google.pin.mapAt', { q })}
        className="pin-map"
        loading="lazy"
        referrerPolicy="no-referrer-when-downgrade"
        src={`https://maps.google.com/maps?q=${encodeURIComponent(q)}&z=17&output=embed`}
      />
      <MapLink q={q} />
    </>
  );
}

function MapLink({ q }: { q: string }) {
  return (
    <a href={`https://www.google.com/maps?q=${encodeURIComponent(q)}`} target="_blank" rel="noopener" style={{ display: 'inline-flex', alignItems: 'center', gap: 4, marginTop: 6, color: 'var(--violet)', fontWeight: 700, fontSize: 'var(--fs-chip)' }}>
      <Icon name="open_in_new" size={16} />{t('google.pin.openMaps')}
    </a>
  );
}

function ReviewsShortcut() {
  const s = useStore();
  useLang();
  const q = useGoogleReviews();
  const v = q.data;
  const waiting = v?.reviews.filter((r) => r.needsReply).length ?? 0;
  return (
    <Card pad={18} onClick={() => s.go('reviews', 'tab=google')}>
      <div className="row" style={{ gap: 16 }}>
        <IconTile icon="star" fill />
        <div className="grow">
          <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>
            {!v ? (q.error ? t('google.shortcut.open') : t('google.shortcut.loading')) : v.totalCount === 0 ? t('reviews.empty.none.title') : `${v.averageRating?.toFixed(1) ?? '–'} ★ · ${tn('common.review', v.totalCount)}`}
          </div>
          <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 2 }}>
            {!v || v.totalCount === 0 ? t('google.shortcut.read') : waiting > 0 ? t('google.shortcut.waiting', { n: waiting }) : t('google.shortcut.allReplied')}
          </div>
        </div>
        <Icon name="chevron_right" color="var(--muted)" />
      </div>
    </Card>
  );
}
