// Photos page (navigation change and "Build Posts and Photos", 27 Nov): Google photos by category,
// the "What to upload" guide and upload checks. Every upload still goes through the checks and the
// owner's choice of category before it reaches Google.
import { useEffect, useMemo, useRef, useState } from 'react';
import '../components/kit/kit.css';
import '../styles.google.css';
import { FilterChips, PageHead } from '../components/kit';
import PhotoGuide from '../components/PhotoGuide';
import { checkPhotoFile, PHOTO_REMINDERS, type PhotoCheck } from '../lib/photoRules';
import { CATEGORIES, groupByCategory, OTHER, progressLabel, targetMet } from '../lib/photoCategories';
import { useBusiness, usePhotos, useStore } from '../store';
import { invalidate } from '../lib/query';
import * as api from '../lib/api';
import { Card, ConfirmDialog, EmptyState, Gap, GradientButton, Icon, SelectChip, Sheet, StatusPill, useToast } from '../ui';

const ALL = 'ALL';
const HINTS: Record<string, string> = {
  COVER: 'One wide photo that shows your place. It is the first picture people see.',
  LOGO: 'Your logo on a plain background, so it stays clear in small sizes.',
  EXTERIOR: 'The front of your shop and the street, so people can find you.',
  INTERIOR: 'Inside your place, as a customer would see it.',
  PRODUCT: 'Your products or work, in good light.',
  AT_WORK: 'You or your team at work.',
  TEAMS: 'Your team, with their consent.',
  OTHER: 'Photos Google has not sorted into a type.',
};

/** Every photo, not only the first page of 24, so the counters are right. Capped at 10 pages. */
function useAllPhotos(first: api.PhotoPage | undefined) {
  const [more, setMore] = useState<api.GbpPhoto[]>([]);
  const [loading, setLoading] = useState(false);
  useEffect(() => {
    let cancelled = false;
    setMore([]);
    let token: string | null = first?.nextPageToken ?? null;
    if (!token) return setLoading(false);
    setLoading(true);
    (async () => {
      let acc: api.GbpPhoto[] = [];
      for (let n = 0; token && n < 9 && !cancelled; n++) {
        const page: api.PhotoPage | null = await api.listPhotos(token).catch(() => null);
        if (!page) break;
        acc = [...acc, ...page.photos];
        if (!cancelled) setMore(acc);
        token = page.nextPageToken;
      }
      if (!cancelled) setLoading(false);
    })();
    return () => { cancelled = true; };
  }, [first]);
  return useMemo(() => {
    const seen = new Set((first?.photos ?? []).map((p) => p.name));
    return { photos: [...(first?.photos ?? []), ...more.filter((p) => !seen.has(p.name))], loading };
  }, [first, more, loading]);
}

export default function PhotosScreen() {
  const s = useStore();
  const b = useBusiness();
  const q = usePhotos();
  const gallery = useRef<HTMLInputElement>(null);
  const camera = useRef<HTMLInputElement>(null);
  const [guide, setGuide] = useState(false);
  const [adding, setAdding] = useState(false);
  const [cat, setCat] = useState<string>(ALL);
  const [view, setView] = useState<api.GbpPhoto | null>(null);
  const [del, setDel] = useState<string | null>(null);
  const { photos, loading } = useAllPhotos(q.data);
  const groups = useMemo(() => groupByCategory(photos), [photos]);
  const hasCamera = typeof navigator !== 'undefined' && navigator.maxTouchPoints > 0;
  const addButton = (
    <button className="btn-primary" onClick={() => setAdding(true)}><Icon name="add_a_photo" />Add photo</button>
  );
  const shown = cat === ALL ? photos : groups[cat] ?? [];
  const label = cat === ALL ? 'All' : cat === OTHER ? 'Other' : CATEGORIES.find((c) => c.api === cat)?.label ?? cat;

  const options = [
    { value: ALL, label: `All ${q.data?.total ?? photos.length}` },
    ...CATEGORIES.map((c) => {
      const n = groups[c.api].length;
      return { value: c.api, label: `${c.label} ${progressLabel(n, c.target)}`, ...(targetMet(n, c.target) ? { icon: 'check_circle', met: true } : {}) };
    }),
    ...(groups[OTHER].length > 0 ? [{ value: OTHER, label: `Other ${groups[OTHER].length}` }] : []),
  ];

  return (
    <div className="page photos-page">
      <PageHead
        title="Photos"
        subtitle={<div className="muted" style={{ fontSize: 'var(--fs-card-title)', marginTop: 6 }}>Real photos of your place, work and team. Each one is checked before it goes to Google.</div>}
        action={b.isVerified ? addButton : undefined}
      />
      <Gap h={20} />
      {!b.isVerified ? (
        <>
          <EmptyState icon="add_a_photo" title="Link your Google profile to add photos" body="Photos appear on your Google Business Profile, so RevYne needs it linked first." />
          <Gap h={12} />
          <GradientButton label="Link Google profile" icon="link" onClick={() => s.go('google')} />
        </>
      ) : (
        <>
          <Card pad="12px 16px">
            <div className="photo-explainer">
              <Icon name="info" color="var(--violet)" />
              <div className="grow" style={{ fontSize: 'var(--fs-body)' }}>
                These photos go to your Google profile. Google checks them first, so they can take 24 to 48 hours to appear. Google suggests at least 3 photos each for outside, inside, products, at work and team.
              </div>
              <button className="tbtn" onClick={() => setGuide(true)}>What to upload?</button>
            </div>
          </Card>
          <Gap h={16} />
          <div className="photo-chips"><FilterChips label="Photo type" options={options} value={cat} onChange={setCat} /></div>
          <Gap h={16} />
          {q.error ? (
            <EmptyState icon="cloud_off" title="Couldn't load photos" body={q.error.message || 'Please try again.'} />
          ) : !q.data ? (
            <div className="photo-grid">{Array.from({ length: 6 }, (_, i) => <div key={i} className="photo-tile sk" />)}</div>
          ) : shown.length === 0 ? (
            <Card pad={20}>
              <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{cat === ALL ? 'No photos yet' : `No ${label.toLowerCase()} photos yet`}</div>
              <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>{cat === ALL ? 'Add photos of your shop, work and team. Profiles with photos get more calls.' : HINTS[cat]}</div>
              <Gap h={12} />
              <button className="btn-card" onClick={() => setAdding(true)}><Icon name="add_a_photo" />Add a photo</button>
            </Card>
          ) : (
            <Card pad={14}>
              <PhotoGrid photos={shown} onOpen={setView} onDelete={setDel} />
              <div className="muted" style={{ fontSize: 'var(--fs-chip)', paddingTop: 8 }}>{loading ? 'Loading more photos… ' : ''}Tap a photo to see it full size.</div>
            </Card>
          )}
        </>
      )}
      {b.isVerified && <div className="float-pill hide-wide">{addButton}</div>}

      {adding && (
        <Sheet label="Add a photo" onClose={() => setAdding(false)}>
          <h2 className="h-small">Add a photo</h2>
          <Gap h={12} />
          <div className="col" style={{ gap: 4 }}>
            <button className="menu-item" onClick={() => { setAdding(false); setGuide(true); }}><Icon name="info" /><span className="grow">What to upload?</span><Icon name="chevron_right" color="var(--outline)" /></button>
            <button className="menu-item" onClick={() => { setAdding(false); gallery.current?.click(); }}><Icon name="photo_library" /><span className="grow">Choose from gallery</span><Icon name="chevron_right" color="var(--outline)" /></button>
            {hasCamera && <button className="menu-item" onClick={() => { setAdding(false); camera.current?.click(); }}><Icon name="photo_camera" /><span className="grow">Take a photo</span><Icon name="chevron_right" color="var(--outline)" /></button>}
          </div>
          <Gap h={8} />
          <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>JPG or PNG, 10 KB to 5 MB, at least 250 × 250 px. You pick the type before it is sent.</div>
        </Sheet>
      )}
      {guide && <PhotoGuide onClose={() => setGuide(false)} />}
      {view && <PhotoViewer photo={view} onClose={() => setView(null)} onDelete={() => setDel(view.name)} />}
      {del && <DeletePhoto name={del} onDone={(gone) => { setDel(null); if (gone) setView(null); }} />}
      {b.isVerified && <PhotoAdder inputRef={gallery} cameraRef={camera} />}
    </div>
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
function PhotoAdder({ inputRef, cameraRef }: { inputRef: React.RefObject<HTMLInputElement>; cameraRef: React.RefObject<HTMLInputElement> }) {
  const b = useBusiness();
  const toast = useToast();
  const [photo, setPhoto] = useState<{ blob: Blob; png: boolean; url: string } | null>(null);
  const [busy, setBusy] = useState(false);
  // ── PHOTO GUIDE + PRE-UPLOAD CHECK (start) ──
  const [check, setCheck] = useState<PhotoCheck | null>(null); // result for the ORIGINAL picked file
  const [guide, setGuide] = useState(false);
  const [chosen, setChosen] = useState<string | null>(null); // type picked, waiting for the owner's OK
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
  const pick = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const f = e.target.files?.[0];
    e.target.value = '';
    // PHOTO CHECK (start): judge the original file; hard-rule failures stop here, warnings go on.
    if (!f) return;
    const result = await checkPhotoFile(f);
    setCheck(result);
    if (result.errors.length === 0) setPhoto(await api.shrinkImage(f, 2048).catch(() => null));
    // PHOTO CHECK (end)
  };
  return (
    <>
      {/* Gallery and camera share one handler. The capture attribute opens the camera on phones; desktop browsers show a file picker. */}
      <input ref={inputRef} type="file" accept="image/jpeg,image/png" hidden onChange={pick} />
      <input ref={cameraRef} type="file" accept="image/jpeg,image/png" capture="environment" hidden onChange={pick} />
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
            {api.PHOTO_CATEGORIES.map((c) => <SelectChip key={c.api} label={c.label} selected={chosen === c.api} onClick={() => !busy && setChosen(c.api)} />)}
          </div>
          <Gap h={8} />
          <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{busy ? 'Uploading…' : 'Pick the type, then confirm. Nothing goes to Google before that.'}</div>
          {chosen && (
            <ConfirmDialog
              title="Add this photo to Google?"
              body={`It will go on your Google profile under ${api.PHOTO_CATEGORIES.find((c) => c.api === chosen)?.label ?? 'your photos'}, after Google checks it.`}
              action="Add photo"
              onCancel={() => setChosen(null)}
              onConfirm={() => { const c = chosen; setChosen(null); send(c); }}
            />
          )}
        </Sheet>
      )}
    </>
  );
}
