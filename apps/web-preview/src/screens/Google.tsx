// lib/features/google_profile/google_profile_screen.dart + profile_panel.dart + google_content/content_sections.dart
import { useRef, useState, type ReactNode } from 'react';
import { SPLIT_QUERY, useMedia } from '../lib/useMedia';
import '../components/kit/kit.css';
import '../styles.google.css';
import { useBusiness, useGoogleReviews, useInsights, usePhotos, usePosts, useProfile, useScheduled, useStore } from '../store';
import { invalidate, useQuery } from '../lib/query';
import * as api from '../lib/api';
import { connectGoogleProfile, GoogleCancelled } from '../lib/google';
import { timeAgo, whenLabel, count } from '../lib/format';
import { Card, ConfirmDialog, EmptyState, Gap, GradientButton, GradientCard, Icon, IconTile, ScoreRing, SectionHeader, SelectChip, Sheet, StatusPill, useToast } from '../ui';
import { CardLoading } from '../widgets';
import { ProfileEditor, type EditorKind } from './Editors';
import { openStatus, weekRows } from '../lib/hours';
// photo guide + pre-upload checks (used only by PhotoAdder below)
import PhotoGuide from '../components/PhotoGuide';
import { checkPhotoFile, PHOTO_REMINDERS, type PhotoCheck } from '../lib/photoRules';

const UNLOCKS: [string, string, string][] = [
  ['reviews', 'Google reviews & AI replies', 'Every review in one inbox. AI drafts a warm reply in your tone — it is posted only after you approve it.'],
  ['add_photo_alternate', 'Posts & photos', 'Share offers, festival updates and fresh photos to your Google profile from your phone.'],
  ['insights', 'Calls, directions & searches', 'See how many people called you, asked for directions or found you on Google each week.'],
];

export default function GoogleScreen() {
  const s = useStore();
  const b = useBusiness();
  const toast = useToast();
  const verified = b.isVerified;
  const [busy, setBusy] = useState(false);
  const [locations, setLocations] = useState<api.LocationOption[] | null>(null);
  const [editor, setEditor] = useState<EditorKind | null>(null);
  const photoInput = useRef<HTMLInputElement>(null);

  /** Stored connection first (no second consent), otherwise the Google popup; then pick a profile. */
  const connect = async () => {
    setBusy(true);
    let message = '';
    try {
      let r = await api.gbpLocations();
      if (r.status !== 'ok' || r.locations.length === 0) r = await connectGoogleProfile();
      if (r.status === 'api_not_approved') message = "Your Google account is linked. Google is still reviewing RevYne — we'll finish setup once approved.";
      else if (r.status === 'missing_scope') message = 'Please allow RevYne to manage your Business Profile and try again.';
      else if (r.status === 'ok' && r.locations.length === 0) message = "This Google account doesn't manage a Business Profile. Try the account that does.";
      else if (r.status === 'ok') setLocations(r.locations);
      else message = 'Could not connect right now. Please try again.';
    } catch (e) {
      if (!(e instanceof GoogleCancelled)) message = (e as Error).message || 'Could not connect right now. Please try again.';
    }
    setBusy(false);
    if (message) toast(message);
  };

  const pick = async (choice: api.LocationOption) => {
    setLocations(null);
    try {
      const r = await api.claimLocation(choice);
      if (r.status === 'ok') {
        toast(`${choice.title} is now linked to RevYne.`);
        invalidate('business');
      } else
        toast(
          r.status === 'location_taken'
            ? 'This profile is already linked to another RevYne account.'
            : r.status === 'already_has_business'
              ? 'Your RevYne account is already linked to a Google profile.'
              : r.status === 'not_found'
                ? 'Google no longer lists this profile for your account.'
                : 'Could not link right now. Please try again.',
        );
    } catch (e) {
      toast((e as Error).message || 'Could not link right now. Please try again.');
    }
  };

  return (
    <div className="page google-page">
      <div className="row">
        <h1 className="h-medium grow">Google Profile</h1>
        {verified && (
          <div className="page-action"><button className="btn-primary" onClick={() => s.go('new-post')}><Icon name="edit_note" />Create post</button></div>
        )}
        {verified && (
          <button className="ibtn" title="Refresh" onClick={() => invalidate('profile', 'greviews', 'posts', 'photos', 'scheduled', 'insights')}>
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
          <span style={{ padding: '5px 10px', background: 'rgba(255,255,255,.18)', borderRadius: 999, fontWeight: 700, fontSize: 12.5 }}>{verified ? 'Connected' : 'Not connected'}</span>
        </div>
        <Gap h={16} />
        <div style={{ fontSize: 22, fontWeight: 800, lineHeight: 1.25 }}>{verified ? b.name : 'Connect your Google Business Profile'}</div>
        <div style={{ marginTop: 6, color: 'rgba(255,255,255,.9)', fontSize: 15 }}>
          {verified ? [b.city, 'Linked to your Google Business Profile'].filter(Boolean).join(' · ') : 'Use the Google account that manages your business on Google Maps.'}
        </div>
        {!verified && (
          <button className="obtn" disabled={busy} onClick={connect} style={{ marginTop: 16, background: '#fff', border: 0 }}>
            {busy ? <span className="spinner" /> : <Icon name="link" />}
            Connect Google Profile
          </button>
        )}
      </GradientCard>
      )}

      {!verified ? (
        <>
          <Gap h={24} />
          <SectionHeader title="What you unlock" />
          <Gap h={8} />
          <div className="col" style={{ gap: 12 }}>
            {UNLOCKS.map(([icon, title, body]) => (
              <Card key={title} pad={18}>
                <div className="row" style={{ gap: 16, alignItems: 'flex-start' }}>
                  <IconTile icon={icon} />
                  <div>
                    <div style={{ fontWeight: 800, fontSize: 16 }}>{title}</div>
                    <div className="muted" style={{ fontSize: 14.5, marginTop: 4 }}>{body}</div>
                  </div>
                </div>
              </Card>
            ))}
          </div>
        </>
      ) : (
        <>
          {/* D1.3: phones show one column in this order: stats, score, profile, reviews, posts, photos.
              Desktop (>= 1100 px): profile, posts and photos on the left; score, stats and reviews in a
              sticky rail on the right. CSS in styles.google.css. */}
          <div className="gp-layout">
            <div className="gp-main">
              <section className="gp-details"><ProfileDetailsSection onEdit={setEditor} /></section>
              <section className="gp-posts">
                <SectionHeader title="Posts" />
                <Gap h={8} />
                <PostsSection />
              </section>
              <section className="gp-photos">
                <SectionHeader title="Photos" />
                <Gap h={8} />
                <PhotosSection onAdd={() => photoInput.current?.click()} />
              </section>
            </div>
            <aside className="gp-rail" aria-label="Google Score and shortcuts">
              <section className="gp-score"><ProfilePanel onEdit={setEditor} onAddPhoto={() => photoInput.current?.click()} /></section>
              <section className="gp-stats">
                <SectionHeader title="Google stats" />
                <Gap h={8} />
                <InsightsCard />
              </section>
              <section className="gp-reviews">
                <SectionHeader title="Google reviews" />
                <Gap h={8} />
                <ReviewsShortcut />
              </section>
            </aside>
          </div>
          <PhotoAdder inputRef={photoInput} />
          {editor && <EditorHost kind={editor} onClose={() => setEditor(null)} />}
        </>
      )}

      {locations && (
        <Sheet label="Choose your business" onClose={() => setLocations(null)}>
          <h2 className="h-small">Choose your business</h2>
          <div className="muted" style={{ fontSize: 14.5, marginTop: 4 }}>Google profiles this account manages. RevYne links one business per account.</div>
          <Gap h={16} />
          <div className="col" style={{ gap: 12 }}>
            {locations.map((l) => (
              <Card key={l.location} pad={16} onClick={l.takenByOther ? undefined : () => pick(l)}>
                <div className="row" style={{ gap: 16 }}>
                  <IconTile icon="storefront" fill />
                  <div className="grow">
                    <div style={{ fontWeight: 800, fontSize: 16 }}>{l.title || 'Unnamed business'}</div>
                    {(l.city || l.takenByOther) && <div style={{ color: l.takenByOther ? 'var(--danger)' : 'var(--muted)', fontSize: 14 }}>{l.takenByOther ? 'Linked to another RevYne account' : l.city}</div>}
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
  const q = useInsights({ days: 28 });
  const v = q.data;
  return (
    <Card pad={18} onClick={() => s.go('stats')}>
      <div className="row" style={{ gap: 16 }}>
        <IconTile icon="insights" />
        <div className="grow">
          <div style={{ fontWeight: 800, fontSize: 16 }}>{v ? `${count(v.totals.views, 'view')} · ${count(v.totals.actions, 'action')}` : q.error ? 'Calls, directions & searches' : 'Loading stats…'}</div>
          <div className="muted" style={{ fontSize: 14, marginTop: 2 }}>
            {v ? `Last 28 days · ${count(v.totals.calls, 'call')}, ${count(v.totals.directions, 'direction')}` : q.error ? q.error.message || 'Tap to try again' : 'Last 28 days on Google'}
          </div>
        </div>
        <Icon name="chevron_right" color="var(--muted)" />
      </div>
    </Card>
  );
}

/** Opens what fixes a score task (openProfileAction). */
function useScoreAction(onEdit: (k: EditorKind) => void, onAddPhoto: () => void) {
  const s = useStore();
  return (a: api.ScoreAction) => {
    if (a === 'description' || a === 'hours' || a === 'phone' || a === 'website') onEdit(a);
    else if (a === 'get_reviews') s.go('get-reviews');
    else if (a === 'reply') s.go('reviews');
    else if (a === 'photos') onAddPhoto();
    else if (a === 'posts') s.go('new-post');
  };
}

function ProfilePanel({ onEdit, onAddPhoto }: { onEdit: (k: EditorKind) => void; onAddPhoto: () => void }) {
  const p = useProfile();
  const act = useScoreAction(onEdit, onAddPhoto);
  const [all, setAll] = useState(false);
  if (p.error) return <EmptyState icon="cloud_off" title="Couldn't load your profile" body={p.error.message || 'Please try again.'} />;
  if (!p.data) return <CardLoading />;
  const v = p.data;
  const tasks = v.tasks;
  const shown = all ? tasks : tasks.slice(0, 3);
  const verdict = v.score >= 80 ? 'Strong profile' : v.score >= 55 ? 'Good — a few quick wins left' : 'Room to grow';
  return (
    <Card pad={18}>
      <div className="row" style={{ gap: 16 }}>
        <ScoreRing score={v.score} size={76} />
        <div className="grow">
          <div style={{ fontWeight: 800, fontSize: 18 }}>Google Score</div>
          <div className="muted" style={{ fontSize: 14.5, marginTop: 2 }}>{verdict}</div>
          {tasks.length > 0 && <div style={{ color: 'var(--violet)', fontWeight: 700, fontSize: 14, marginTop: 2 }}>{tasks.length} way{tasks.length === 1 ? '' : 's'} to improve</div>}
        </div>
      </div>
      {shown.length > 0 && (
        <>
          <Gap h={16} />
          <hr className="divider" />
          {shown.map((t) => (
            <button key={t.key} className="row" disabled={t.action === 'none'} onClick={() => act(t.action)} style={{ width: '100%', padding: '10px 0', textAlign: 'left', alignItems: 'flex-start', gap: 12 }}>
              <span style={{ padding: '3px 8px', background: 'var(--success-soft)', color: 'var(--success)', fontWeight: 800, fontSize: 12.5, borderRadius: 999 }}>+{t.max - t.earned}</span>
              <div className="grow">
                <div style={{ fontWeight: 700, fontSize: 15 }}>{t.label}</div>
                {t.tip && <div className="muted" style={{ fontSize: 13.5 }}>{t.tip}</div>}
              </div>
              {t.action !== 'none' && <Icon name="chevron_right" color="var(--muted)" />}
            </button>
          ))}
          {tasks.length > 3 && (
            <div style={{ textAlign: 'center' }}>
              <button className="tbtn" onClick={() => setAll(!all)}>{all ? 'Show fewer' : `Show all ${tasks.length}`}</button>
            </div>
          )}
        </>
      )}
      <div className="muted" style={{ fontSize: 12.5, marginTop: 4 }}>RevYne's score, based on what Google rewards. Google's own "profile strength" isn't shared with apps.</div>
    </Card>
  );
}


function ProfileDetailsSection({ onEdit }: { onEdit: (k: EditorKind) => void }) {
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
          <div style={{ fontWeight: 700, fontSize: 15 }}>{label}</div>
          <div className="clamp" style={{ WebkitLineClamp: 2, color: missing ? 'var(--danger)' : 'var(--muted)', fontSize: 14 }}>{value}</div>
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
            <div className="row" style={{ gap: 8, margin: '8px 12px', padding: 12, background: 'var(--amber-soft)', borderRadius: 14, fontSize: 13.5, color: '#5C3D00' }}>
              <Icon name="hourglass_top" size={18} color="var(--amber-ink)" />
              Google is reviewing a recent change. It shows once approved.
            </div>
          )}
          {p.googleUpdated && (
            <div className="row" style={{ gap: 8, margin: '8px 12px', padding: '10px 4px 10px 12px', background: 'var(--danger-soft)', borderRadius: 14, fontSize: 13.5 }}>
              <Icon name="info" size={18} color="var(--danger)" />
              <span className="grow">Google changed some of your details (often from public suggestions). Check they're right.</span>
              <button className="tbtn" onClick={() => setChanges(true)}>Check</button>
            </div>
          )}
        </Card>
      )}

      {/* Step 5: opening hours day by day with an open-now badge */}
      <div className="row">
        <div className="grow"><SectionHeader title="Opening hours" /></div>
        <button className="tbtn" onClick={() => onEdit('hours')} aria-label="Edit opening hours"><Icon name="edit" />Edit</button>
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
            <div style={{ fontWeight: 700, fontSize: 15 }}>Holiday hours</div>
            <div className="muted" style={{ fontSize: 14 }}>{p.specialHours.length ? `${p.specialHours.length} date${p.specialHours.length === 1 ? '' : 's'} set` : 'None coming up'}</div>
          </div>
          <Icon name="edit" size={20} color="var(--muted)" />
        </button>
      </Card>

      <Gap h={24} />
      <SectionHeader title="Contact & address" />
      <Gap h={8} />
      <Card pad="6px 0">
        {row('call', 'Phone', p.phone || 'Not set', !p.phone, 'phone')}
        <hr className="divider" style={{ marginLeft: 56 }} />
        {row('language', 'Website', p.website || 'Not set', !p.website, 'website')}
        <hr className="divider" style={{ marginLeft: 56 }} />
        {row('map', 'Address', b.address || 'Not on file in RevYne', !b.address, undefined, <div className="muted" style={{ fontSize: 12.5, marginTop: 2 }}>Change your address on Google Maps; Google verifies address changes.</div>)}
        {p.primaryCategory && (
          <>
            <hr className="divider" style={{ marginLeft: 56 }} />
            {row('category', 'Category', [p.primaryCategory, ...p.additionalCategories].join(', '), false)}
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
          <StatusPill label="On Google" bg="var(--success-soft)" fg="var(--success)" dot />
          {p?.mapsUri && (
            <a className="tbtn" href={p.mapsUri} target="_blank" rel="noopener noreferrer"><Icon name="open_in_new" />Open in Google</a>
          )}
        </div>
        <div className="muted" style={{ fontSize: 14.5, marginTop: 2 }}>{[p?.primaryCategory, b.city].filter(Boolean).join(' · ') || 'Linked to your Google Business Profile'}</div>
        <Gap h={12} />
        {!q.data ? (
          <div className="muted" style={{ fontSize: 14 }}>{q.error ? "Couldn't load your profile." : 'Loading…'}</div>
        ) : desc ? (
          <>
            <div className={more ? '' : 'clamp'} style={{ WebkitLineClamp: 4, fontSize: 15, lineHeight: 1.55, whiteSpace: 'pre-wrap' }}>{desc}</div>
            {desc.length > 240 && <button className="tbtn" style={{ marginLeft: -12 }} onClick={() => setMore(!more)}>{more ? 'Show less' : 'Show more'}</button>}
          </>
        ) : (
          <div style={{ color: 'var(--danger)', fontSize: 14.5 }}>No description yet. Customers read it on Google before they call or visit.</div>
        )}
        <Gap h={12} />
        <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
          <button className="ai-btn" onClick={() => onEdit('description')}><Icon name="auto_awesome" fill />{desc ? 'Rewrite with AI' : 'Write with AI'}</button>
          <button className="tbtn" onClick={() => onEdit('description')} aria-label="Edit description"><Icon name="edit" />Edit</button>
        </div>
        <div className="muted" style={{ fontSize: 12.5, marginTop: 8 }}>AI writes a draft; you review it, and nothing changes on Google until you confirm.</div>
      </div>
    </Card>
  );
}

/** "Google changed some of your details": each change side by side; keep yours or take Google's. */
function GoogleChangesSheet({ onClose }: { onClose: () => void }) {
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
      toast(keep ? 'Sent your version to Google. It can take a few minutes to show.' : "Using Google's version.");
      await invalidate('profile', 'activity', 'google-changes');
    } catch (e) {
      toast((e as Error).message || 'Could not update right now. Please try again.');
    } finally {
      setBusy(null);
    }
  };

  return (
    <Sheet label="What Google changed" onClose={onClose}>
      <h2 className="h-small">What Google changed</h2>
      <div className="muted" style={{ fontSize: 14.5, marginTop: 4 }}>
        Google sometimes updates your profile itself, often from suggestions by the public. Check each one and keep the right version.
      </div>
      <Gap h={16} />
      {q.error ? (
        <EmptyState icon="cloud_off" title="Couldn't load Google's changes" body={q.error.message || 'Please try again.'} />
      ) : !q.data ? (
        <CardLoading />
      ) : q.data.changes.length === 0 ? (
        <EmptyState icon="task_alt" title="Nothing to check" body="Your details on Google match yours. The note can take a little while to disappear." />
      ) : (
        <div className="col" style={{ gap: 12 }}>
          {q.data.changes.map((c) => (
            <Card key={c.field} pad={16}>
              <div style={{ fontWeight: 800, fontSize: 16 }}>{c.label}</div>
              {(c.mine || c.google) && (
                <div className="changes-grid">
                  <div className="change-box">
                    <div className="change-tag">Yours</div>
                    <div className="change-val">{c.mine}</div>
                    {c.field === 'latlng' && c.mine !== 'Not set' && <PinMap q={c.mine} />}
                  </div>
                  <div className="change-box google">
                    <div className="change-tag">Google's version</div>
                    <div className="change-val">{c.google}</div>
                    {c.field === 'latlng' && c.google !== 'Not set' && <PinMap q={c.google} />}
                  </div>
                </div>
              )}
              {c.editable ? (
                <div className="row" style={{ gap: 8, marginTop: 12, flexWrap: 'wrap' }}>
                  <button className="obtn" style={{ flex: 1, minHeight: 44, fontSize: 15 }} disabled={!!busy} onClick={() => setPick({ c, keep: true })}>
                    {busy === c.field ? <span className="spinner" /> : <Icon name="undo" />}Keep mine
                  </button>
                  <button className="obtn" style={{ flex: 1, minHeight: 44, fontSize: 15 }} disabled={!!busy} onClick={() => setPick({ c, keep: false })}>
                    <Icon name="check" />Use Google's
                  </button>
                </div>
              ) : (
                <div className="muted" style={{ fontSize: 13.5, marginTop: 10 }}>
                  {c.field === 'latlng' ? pinNote(c) : "This can't be changed from RevYne yet."}{' '}
                  <a href="https://business.google.com/" target="_blank" rel="noopener" style={{ color: 'var(--violet)', fontWeight: 700 }}>Open Google Business Profile</a>
                </div>
              )}
            </Card>
          ))}
        </div>
      )}
      {q.data?.mapsUri && (
        <div style={{ textAlign: 'center', marginTop: 12 }}>
          <button className="tbtn" onClick={() => window.open(q.data!.mapsUri!, '_blank', 'noopener')}><Icon name="map" />See it on Google Maps</button>
        </div>
      )}
      {pick && (
        <ConfirmDialog
          title={pick.keep ? 'Send your version to Google?' : "Use Google's version?"}
          body={`${pick.c.label}: customers will see "${(pick.keep ? pick.c.mine : pick.c.google).slice(0, 160)}" on Google Search and Maps.`}
          action={pick.keep ? 'Keep mine' : "Use Google's"}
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
  if (!a || !b) return 'Google changed your map pin. If the spot is wrong, fix it in Google Business Profile.';
  const rad = (d: number) => (d * Math.PI) / 180;
  const h = Math.sin(rad(b.latitude - a.latitude) / 2) ** 2 + Math.cos(rad(a.latitude)) * Math.cos(rad(b.latitude)) * Math.sin(rad(b.longitude - a.longitude) / 2) ** 2;
  const m = 2 * 6371000 * Math.asin(Math.sqrt(h));
  const dist = m < 1000 ? `${Math.max(1, Math.round(m))} m` : `${(m / 1000).toFixed(1)} km`;
  return m < 30
    ? `Google moved your map pin by about ${dist} — almost the same spot, so this is usually fine.`
    : `Google moved your map pin by about ${dist}. If the new spot is wrong, move it back in Google Business Profile.`;
}

/** A small embedded Google map centred on one pin, with a link to open it full size. */
function PinMap({ q }: { q: string }) {
  return (
    <>
      <iframe
        title={`Map at ${q}`}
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
    <a href={`https://www.google.com/maps?q=${encodeURIComponent(q)}`} target="_blank" rel="noopener" style={{ display: 'inline-flex', alignItems: 'center', gap: 4, marginTop: 6, color: 'var(--violet)', fontWeight: 700, fontSize: 13.5 }}>
      <Icon name="open_in_new" size={16} />Open in Google Maps
    </a>
  );
}

function ReviewsShortcut() {
  const s = useStore();
  const q = useGoogleReviews();
  const v = q.data;
  const waiting = v?.reviews.filter((r) => r.needsReply).length ?? 0;
  return (
    <Card pad={18} onClick={() => s.go('reviews', 'tab=google')}>
      <div className="row" style={{ gap: 16 }}>
        <IconTile icon="star" fill />
        <div className="grow">
          <div style={{ fontWeight: 800, fontSize: 16 }}>
            {!v ? (q.error ? 'Open your reviews inbox' : 'Loading reviews…') : v.totalCount === 0 ? 'No Google reviews yet' : `${v.averageRating?.toFixed(1) ?? '–'} ★ · ${v.totalCount} review${v.totalCount === 1 ? '' : 's'}`}
          </div>
          <div className="muted" style={{ fontSize: 14, marginTop: 2 }}>
            {!v || v.totalCount === 0 ? 'Read and reply to Google reviews' : waiting > 0 ? `${waiting} waiting for your reply` : 'All replied — nice work'}
          </div>
        </div>
        <Icon name="chevron_right" color="var(--muted)" />
      </div>
    </Card>
  );
}

function PostsSection() {
  const s = useStore();
  const toast = useToast();
  const posts = usePosts();
  const sched = useScheduled();
  const [confirm, setConfirm] = useState<{ kind: 'post' | 'sched'; id: string } | null>(null);
  const run = async () => {
    const c = confirm!;
    setConfirm(null);
    try {
      if (c.kind === 'post') await api.deletePost(c.id);
      else await api.cancelScheduled(c.id);
      invalidate(c.kind === 'post' ? 'posts' : 'scheduled', 'profile', 'activity');
    } catch (e) {
      toast((e as Error).message);
    }
  };
  return (
    <div className="col">
      <GradientButton label="Create a post" icon="edit_note" onClick={() => s.go('new-post')} />
      <Gap h={12} />
      <div className="col post-list" style={{ gap: 12 }}>
        {(sched.data ?? []).map((x) => {
          const failed = x.status === 'failed';
          return (
            <Card key={x.id} pad="12px 4px 14px 16px" border={failed ? 'rgba(208,47,53,.35)' : 'var(--violet200)'}>
              <div className="row" style={{ gap: 8 }}>
                {failed ? (
                  <StatusPill label="Not posted" bg="var(--danger-soft)" fg="var(--danger)" dot />
                ) : (
                  <StatusPill label={x.status === 'publishing' ? 'Posting now' : 'Scheduled'} bg="var(--violet50)" fg="var(--violet700)" dot />
                )}
                <span className="grow muted ellipsis" style={{ fontSize: 13 }}>{api.postTypeLabel(x.type)} · {whenLabel(x.publishAt)}</span>
                {x.status === 'pending' && <button className="ibtn" title="Cancel" onClick={() => setConfirm({ kind: 'sched', id: x.id })}><Icon name="close" color="var(--muted)" /></button>}
              </div>
              {x.title && <div style={{ fontWeight: 800, fontSize: 16 }}>{x.title}</div>}
              <div className="clamp" style={{ WebkitLineClamp: 3, fontSize: 14.5, lineHeight: 1.45, paddingRight: 12 }}>{x.summary}</div>
              {failed && x.error && <div style={{ color: 'var(--danger)', fontSize: 13.5, marginTop: 6 }}>{x.error}</div>}
            </Card>
          );
        })}
        {posts.error ? (
          <div className="muted">{posts.error.message || "Couldn't load posts."}</div>
        ) : !posts.data ? (
          <CardLoading />
        ) : posts.data.length === 0 ? (
          <EmptyState icon="campaign" title="No posts yet" body="A weekly update or festival offer keeps your profile fresh on Google." />
        ) : (
          posts.data.slice(0, 5).map((p) => <PostCard key={p.name} post={p} onDelete={() => setConfirm({ kind: 'post', id: p.name })} />)
        )}
      </div>
      {confirm && (
        <ConfirmDialog
          title={confirm.kind === 'post' ? 'Delete this post?' : 'Cancel this scheduled post?'}
          body={confirm.kind === 'post' ? 'It will be removed from your Google profile.' : "It won't be posted on Google."}
          action={confirm.kind === 'post' ? 'Delete' : 'Cancel post'}
          danger
          onCancel={() => setConfirm(null)}
          onConfirm={run}
        />
      )}
    </div>
  );
}

function PostCard({ post: p, onDelete }: { post: api.GbpPost; onDelete: () => void }) {
  const [label, bg, fg] =
    p.state === 'LIVE' ? ['Live', 'var(--success-soft)', 'var(--success)'] : p.state === 'REJECTED' ? ['Rejected by Google', 'var(--danger-soft)', 'var(--danger)'] : ['Google is checking', 'var(--amber-soft)', 'var(--amber-ink)'];
  const [imgOk, setImgOk] = useState(true);
  return (
    <Card pad={0} className={`flat${p.searchUrl ? ' tap' : ''}`} onClick={p.searchUrl ? () => window.open(p.searchUrl!, '_blank', 'noopener') : undefined}>
      {p.photoUrl && imgOk && <img src={p.photoUrl} alt="" onError={() => setImgOk(false)} style={{ width: '100%', height: 150, objectFit: 'cover', display: 'block' }} />}
      <div style={{ padding: '12px 4px 14px 16px' }}>
        <div className="row" style={{ gap: 8 }}>
          <StatusPill label={label} bg={bg} fg={fg} dot />
          <span className="muted" style={{ fontSize: 13 }}>{api.postTypeLabel(p.type)} · {timeAgo(p.createdAt)}</span>
          <div className="grow" />
          <button className="ibtn" title="Delete" onClick={(e) => { e.stopPropagation(); onDelete(); }}><Icon name="delete" color="var(--muted)" /></button>
        </div>
        {p.title && <div style={{ fontWeight: 800, fontSize: 16 }}>{p.title}</div>}
        <div className="clamp" style={{ WebkitLineClamp: 4, fontSize: 14.5, lineHeight: 1.45, paddingRight: 12 }}>{p.summary}</div>
      </div>
    </Card>
  );
}

function PhotosSection({ onAdd }: { onAdd: () => void }) {
  const q = usePhotos();
  const [del, setDel] = useState<string | null>(null);
  const [all, setAll] = useState(false);
  const [view, setView] = useState<api.GbpPhoto | null>(null);
  const photos = q.data?.photos ?? [];
  const total = q.data?.total ?? 0;
  // 3 per row on phones (9 shown), 4 per row on desktop (8 shown) so the grid stays full.
  const shownCount = useMedia(SPLIT_QUERY) ? 8 : 9;
  return (
    <Card pad={14}>
      <div className="row">
        <div className="grow" style={{ fontWeight: 800, fontSize: 16 }}>{q.data ? `${total} photo${total === 1 ? '' : 's'} on Google` : 'Photos'}</div>
        <button className="tbtn" onClick={onAdd}><Icon name="add_a_photo" />Add</button>
      </div>
      <Gap h={8} />
      {q.error ? (
        <div className="muted">{q.error.message || "Couldn't load photos."}</div>
      ) : !q.data ? (
        <div className="photo-grid">{Array.from({ length: 6 }, (_, i) => <div key={i} className="photo-tile sk" />)}</div>
      ) : photos.length === 0 ? (
        <div className="muted">Add photos of your shop, work and team — profiles with photos get more calls.</div>
      ) : (
        <>
          <PhotoGrid photos={photos.slice(0, shownCount)} onOpen={setView} onDelete={setDel} />
          <div className="row" style={{ paddingTop: 8 }}>
            <span className="grow muted" style={{ fontSize: 12.5 }}>Tap a photo to see it full size.</span>
            {total > shownCount && (
              <button className="tbtn" onClick={() => setAll(true)}>See all {total}<Icon name="chevron_right" /></button>
            )}
          </div>
        </>
      )}
      {all && <AllPhotosSheet first={q.data!} onClose={() => setAll(false)} onOpen={setView} onDelete={setDel} />}
      {view && <PhotoViewer photo={view} onClose={() => setView(null)} onDelete={() => setDel(view.name)} />}
      {del && <DeletePhoto name={del} onDone={(gone) => { setDel(null); if (gone) setView(null); }} />}
    </Card>
  );
}

function PhotoGrid({ photos, onOpen, onDelete }: { photos: api.GbpPhoto[]; onOpen: (p: api.GbpPhoto) => void; onDelete: (name: string) => void }) {
  return (
    <div className="photo-grid">
      {photos.map((p) => (
        <div key={p.name} className="photo-tile">
          <button className="photo-open" aria-label="See photo full size" onClick={() => onOpen(p)}>
            <img src={p.thumbnailUrl ?? p.url} alt="" loading="lazy" />
          </button>
          <button className="photo-del" title="Delete photo" aria-label="Delete photo" onClick={() => onDelete(p.name)}><Icon name="delete" size={18} /></button>
        </div>
      ))}
    </div>
  );
}

/** Every photo on the profile, 24 at a time. */
function AllPhotosSheet({ first, onClose, onOpen, onDelete }: { first: api.PhotoPage; onClose: () => void; onOpen: (p: api.GbpPhoto) => void; onDelete: (name: string) => void }) {
  const toast = useToast();
  const latest = usePhotos().data ?? first; // refreshed after a delete
  const [more, setMore] = useState<api.GbpPhoto[]>([]);
  const [next, setNext] = useState<string | null>(first.nextPageToken);
  const [busy, setBusy] = useState(false);
  const seen = new Set(latest.photos.map((p) => p.name));
  const photos = [...latest.photos, ...more.filter((p) => !seen.has(p.name))];
  const loadMore = async () => {
    if (!next) return;
    setBusy(true);
    try {
      const page = await api.listPhotos(next);
      setMore((m) => [...m, ...page.photos]);
      setNext(page.nextPageToken);
    } catch (e) {
      toast((e as Error).message || "Couldn't load more photos.");
    } finally {
      setBusy(false);
    }
  };
  return (
    <Sheet label="All photos" onClose={onClose}>
      <h2 className="h-small">{latest.total} photo{latest.total === 1 ? '' : 's'} on Google</h2>
      <div className="muted" style={{ fontSize: 14.5, marginTop: 4 }}>Newest first. Tap a photo to see it full size.</div>
      <Gap h={14} />
      <PhotoGrid photos={photos} onOpen={onOpen} onDelete={onDelete} />
      {next && (
        <div style={{ textAlign: 'center', marginTop: 14 }}>
          <button className="obtn" style={{ width: 'auto', padding: '0 22px', minHeight: 44 }} disabled={busy} onClick={loadMore}>
            {busy ? <span className="spinner" /> : <Icon name="expand_more" />}Show more
          </button>
        </div>
      )}
    </Sheet>
  );
}

function PhotoViewer({ photo, onClose, onDelete }: { photo: api.GbpPhoto; onClose: () => void; onDelete: () => void }) {
  const cat = api.PHOTO_CATEGORIES.find((c) => c.api === photo.category)?.label;
  return (
    <Sheet label="Photo" onClose={onClose}>
      <div className="photo-view"><img src={photo.url} alt={cat ? `${cat} photo` : 'Photo on Google'} /></div>
      <div className="row" style={{ gap: 8, marginTop: 12, flexWrap: 'wrap' }}>
        {cat && <StatusPill label={cat} bg="var(--violet50)" fg="var(--violet700)" />}
        <span className="grow" />
        <a className="tbtn" href={photo.url} target="_blank" rel="noopener"><Icon name="open_in_new" />Open</a>
        <button className="tbtn" style={{ color: 'var(--danger)' }} onClick={onDelete}><Icon name="delete" />Delete</button>
      </div>
    </Sheet>
  );
}

function DeletePhoto({ name, onDone }: { name: string; onDone: (gone: boolean) => void }) {
  const toast = useToast();
  return (
    <ConfirmDialog
      title="Delete this photo?"
      body="It will be removed from your Google profile."
      action="Delete"
      danger
      onCancel={() => onDone(false)}
      onConfirm={async () => {
        try {
          await api.deletePhoto(name);
          toast('Photo deleted. Google can take a little while to update everywhere.');
          invalidate('photos', 'profile', 'activity');
          onDone(true);
        } catch (e) {
          toast((e as Error).message);
          onDone(false);
        }
      }}
    />
  );
}

/** Pick → choose where it belongs → upload → send to Google (startAddPhoto). */
function PhotoAdder({ inputRef }: { inputRef: React.RefObject<HTMLInputElement> }) {
  const b = useBusiness();
  const toast = useToast();
  const [photo, setPhoto] = useState<{ blob: Blob; png: boolean; url: string } | null>(null);
  const [busy, setBusy] = useState(false);
  // ── PHOTO GUIDE + PRE-UPLOAD CHECK (start) ──
  const [check, setCheck] = useState<PhotoCheck | null>(null); // result for the ORIGINAL picked file
  const [guide, setGuide] = useState(false);
  const guideButton = <button className="tbtn" onClick={() => setGuide(true)}><Icon name="info" />What to upload?</button>;
  // ── PHOTO GUIDE + PRE-UPLOAD CHECK (end) ──
  const send = async (category: string) => {
    if (!photo) return;
    setBusy(true);
    toast('Uploading photo…');
    try {
      const path = await api.uploadMedia(b.id, photo.blob, photo.png);
      await api.addPhoto(path, category);
      invalidate('photos', 'profile', 'activity');
      toast('Photo added to Google. It may take a little while to appear.');
      setPhoto(null);
      setCheck(null);
    } catch (e) {
      toast((e as Error).message);
    } finally {
      setBusy(false);
    }
  };
  return (
    <>
      <input
        ref={inputRef}
        type="file"
        accept="image/jpeg,image/png"
        hidden
        onChange={async (e) => {
          const f = e.target.files?.[0];
          e.target.value = '';
          // PHOTO CHECK (start): judge the original file; hard-rule failures stop here, warnings go on.
          if (!f) return;
          const result = await checkPhotoFile(f);
          setCheck(result);
          if (result.errors.length === 0) setPhoto(await api.shrinkImage(f, 2048).catch(() => null));
          // PHOTO CHECK (end)
        }}
      />
      {/* PHOTO CHECK: blocking errors (format, size, 250 px minimum) */}
      {check && check.errors.length > 0 && !photo && (
        <Sheet label="Photo can't be used" onClose={() => setCheck(null)}>
          <h2 className="h-small">This photo can't be uploaded</h2>
          <Gap h={8} />
          <div className="pg-msg err">{check.errors.map((m) => <div key={m}>{m}</div>)}</div>
          <Gap h={12} />
          {guideButton}
        </Sheet>
      )}
      {guide && <PhotoGuide onClose={() => setGuide(false)} />}
      {photo && (
        <Sheet label="Add a photo" onClose={() => !busy && setPhoto(null)}>
          <img src={photo.url} alt="" style={{ width: '100%', height: 180, objectFit: 'cover', borderRadius: 16, display: 'block' }} />
          {/* PHOTO CHECK: non-blocking warnings and reminders */}
          <Gap h={12} />
          <div className="pg-msg warn">
            {check?.warnings.map((m) => <div key={m}>{m}</div>)}
            {PHOTO_REMINDERS.map((m) => <div key={m}>{m}</div>)}
          </div>
          {guideButton}
          <Gap h={16} />
          <h2 className="h-small">What does it show?</h2>
          <Gap h={8} />
          <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
            {api.PHOTO_CATEGORIES.map((c) => <SelectChip key={c.api} label={c.label} selected={false} onClick={() => !busy && send(c.api)} />)}
          </div>
          <Gap h={8} />
          <div className="muted" style={{ fontSize: 13.5 }}>{busy ? 'Uploading…' : 'Tapping a type adds the photo to your Google profile.'}</div>
        </Sheet>
      )}
    </>
  );
}
