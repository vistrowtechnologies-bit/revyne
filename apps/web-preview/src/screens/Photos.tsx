// Photos page (navigation change, 27 Nov): Google photos, the "What to upload" guide and upload
// checks, split out of the Google profile page. Every upload still goes through the checks and the
// owner's choice of category before it reaches Google.
import { useRef, useState } from 'react';
import '../components/kit/kit.css';
import '../styles.google.css';
import { PageHead } from '../components/kit';
import PhotoGuide from '../components/PhotoGuide';
import { checkPhotoFile, PHOTO_REMINDERS, type PhotoCheck } from '../lib/photoRules';
import { SPLIT_QUERY, useMedia } from '../lib/useMedia';
import { useBusiness, usePhotos, useStore } from '../store';
import { invalidate } from '../lib/query';
import * as api from '../lib/api';
import { Card, ConfirmDialog, EmptyState, Gap, GradientButton, Icon, SelectChip, Sheet, StatusPill, useToast } from '../ui';

export default function PhotosScreen() {
  const s = useStore();
  const b = useBusiness();
  const input = useRef<HTMLInputElement>(null);
  const [guide, setGuide] = useState(false);
  return (
    <div className="page photos-page">
      <PageHead
        title="Photos"
        subtitle={<div className="muted" style={{ fontSize: 15, marginTop: 6 }}>Real photos of your place, work and team. Each one is checked before it goes to Google.</div>}
        action={b.isVerified ? <button className="btn-primary" onClick={() => input.current?.click()}><Icon name="add_a_photo" />Add photo</button> : undefined}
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
            <div className="row" style={{ gap: 12 }}>
              <Icon name="info" color="var(--violet)" />
              <div className="grow" style={{ fontSize: 14.5 }}>Not sure what to upload? Google asks for photos you took yourself, without added text.</div>
              <button className="tbtn" onClick={() => setGuide(true)}>What to upload?</button>
            </div>
          </Card>
          <Gap h={16} />
          <PhotosSection onAdd={() => input.current?.click()} />
          <PhotoAdder inputRef={input} />
          {guide && <PhotoGuide onClose={() => setGuide(false)} />}
        </>
      )}
    </div>
  );
}

export function PhotosSection({ onAdd }: { onAdd: () => void }) {
  const q = usePhotos();
  const [del, setDel] = useState<string | null>(null);
  const [all, setAll] = useState(false);
  const [view, setView] = useState<api.GbpPhoto | null>(null);
  const photos = q.data?.photos ?? [];
  const total = q.data?.total ?? 0;
  // 3 per row on phones (9 shown), 4 per row on desktop (12 shown, on its own page) so the grid stays full.
  const shownCount = useMedia(SPLIT_QUERY) ? 12 : 9;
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
