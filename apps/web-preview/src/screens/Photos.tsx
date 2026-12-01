// Photos page (navigation change and "Build Posts and Photos", 27 Nov): Google photos by category,
// the "What to upload" guide and upload checks. Every upload still goes through the checks and the
// owner's choice of category before it reaches Google.
import { useEffect, useMemo, useRef, useState } from 'react';
import '../components/kit/kit.css';
import '../styles.google.css';
import { FilterChips, PageHead } from '../components/kit';
import PhotoGuide from '../components/PhotoGuide';
import { checkPhotoFile, photoReminders, type PhotoCheck } from '../lib/photoRules';
import { CATEGORIES, groupByCategory, OTHER, targetMet } from '../lib/photoCategories';
import { t, useLang } from '../i18n';
import { useBusiness, usePhotos, useStore } from '../store';
import { invalidate } from '../lib/query';
import * as api from '../lib/api';
import { Card, ConfirmDialog, EmptyState, Gap, GradientButton, Icon, SelectChip, Sheet, StatusPill, useToast } from '../ui';

const ALL = 'ALL';
/** Label for the "What does it show?" chips and the confirm text (Cover is "Cover photo" there). */
const addLabel = (api: string) => (api === 'COVER' ? t('photos.catAdd.COVER') : t(`photos.cat.${api}`));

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
  useLang();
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
    <button className="btn-primary" onClick={() => setAdding(true)}><Icon name="add_a_photo" />{t('photos.add')}</button>
  );
  const shown = cat === ALL ? photos : groups[cat] ?? [];
  const label = cat === ALL ? t('common.all') : t(`photos.cat.${cat}`);

  const options = [
    { value: ALL, label: t('photos.chip.all', { n: q.data?.total ?? photos.length }) },
    ...CATEGORIES.map((c) => {
      const n = groups[c.api].length;
      return { value: c.api, label: `${t(`photos.cat.${c.api}`)} ${t('photos.progress', { n, target: c.target })}`, ...(targetMet(n, c.target) ? { icon: 'check_circle', met: true } : {}) };
    }),
    ...(groups[OTHER].length > 0 ? [{ value: OTHER, label: t('photos.chip.other', { n: groups[OTHER].length }) }] : []),
  ];

  return (
    <div className="page photos-page">
      <PageHead
        title={t('nav.photos')}
        subtitle={<div className="muted" style={{ fontSize: 'var(--fs-card-title)', marginTop: 6 }}>{t('photos.subtitle')}</div>}
        action={b.isVerified ? addButton : undefined}
      />
      <Gap h={20} />
      {!b.isVerified ? (
        <>
          <EmptyState icon="add_a_photo" title={t('photos.link.title')} body={t('photos.link.body')} />
          <Gap h={12} />
          <GradientButton label={t('common.linkGoogle')} icon="link" onClick={() => s.go('google')} />
        </>
      ) : (
        <>
          <Card pad="12px 16px">
            <div className="photo-explainer">
              <Icon name="info" color="var(--violet)" />
              <div className="grow" style={{ fontSize: 'var(--fs-body)' }}>
                {t('photos.explainer')}
              </div>
              <button className="tbtn" onClick={() => setGuide(true)}>{t('photos.guideButton')}</button>
            </div>
          </Card>
          <Gap h={16} />
          <div className="photo-chips"><FilterChips label={t('photos.typeLabel')} options={options} value={cat} onChange={setCat} /></div>
          <Gap h={16} />
          {q.error ? (
            <EmptyState icon="cloud_off" title={t('photos.loadError')} body={q.error.message || t('common.pleaseTryAgain')} />
          ) : !q.data ? (
            <div className="photo-grid">{Array.from({ length: 6 }, (_, i) => <div key={i} className="photo-tile sk" />)}</div>
          ) : shown.length === 0 ? (
            <Card pad={20}>
              <div style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{cat === ALL ? t('photos.empty.title') : t('photos.empty.cat', { label: label.toLowerCase() })}</div>
              <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>{cat === ALL ? t('photos.empty.body') : t(`photos.hint.${cat}`)}</div>
              <Gap h={12} />
              <button className="btn-card" onClick={() => setAdding(true)}><Icon name="add_a_photo" />{t('photos.addTitle')}</button>
            </Card>
          ) : (
            <Card pad={14}>
              <PhotoGrid photos={shown} onOpen={setView} onDelete={setDel} />
              <div className="muted" style={{ fontSize: 'var(--fs-chip)', paddingTop: 8 }}>{loading ? `${t('photos.loadingMore')} ` : ''}{t('photos.tapFull')}</div>
            </Card>
          )}
        </>
      )}
      {b.isVerified && <div className="float-pill hide-wide">{addButton}</div>}

      {adding && (
        <Sheet label={t('photos.addTitle')} onClose={() => setAdding(false)}>
          <h2 className="h-small">{t('photos.addTitle')}</h2>
          <Gap h={12} />
          <div className="col" style={{ gap: 4 }}>
            <button className="menu-item" onClick={() => { setAdding(false); setGuide(true); }}><Icon name="info" /><span className="grow">{t('photos.guideButton')}</span><Icon name="chevron_right" color="var(--outline)" /></button>
            <button className="menu-item" onClick={() => { setAdding(false); gallery.current?.click(); }}><Icon name="photo_library" /><span className="grow">{t('photos.gallery')}</span><Icon name="chevron_right" color="var(--outline)" /></button>
            {hasCamera && <button className="menu-item" onClick={() => { setAdding(false); camera.current?.click(); }}><Icon name="photo_camera" /><span className="grow">{t('photos.camera')}</span><Icon name="chevron_right" color="var(--outline)" /></button>}
          </div>
          <Gap h={8} />
          <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{t('photos.formatNote')}</div>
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
  useLang();
  return (
    <div className="photo-grid">
      {photos.map((p) => (
        <div key={p.name} className="photo-tile">
          <button className="photo-open" aria-label={t('photos.seeFull')} onClick={() => onOpen(p)}>
            <img src={p.thumbnailUrl ?? p.url} alt="" loading="lazy" />
          </button>
          <button className="photo-del" title={t('photos.deletePhoto')} aria-label={t('photos.deletePhoto')} onClick={() => onDelete(p.name)}><Icon name="delete" size={18} /></button>
        </div>
      ))}
    </div>
  );
}

/** Every photo on the profile, 24 at a time. */
function PhotoViewer({ photo, onClose, onDelete }: { photo: api.GbpPhoto; onClose: () => void; onDelete: () => void }) {
  useLang();
  const cat = api.PHOTO_CATEGORIES.find((c) => c.api === photo.category) ? addLabel(photo.category as string) : undefined;
  return (
    <Sheet label={t('photos.viewer')} onClose={onClose}>
      <div className="photo-view"><img src={photo.url} alt={cat ? t('photos.alt.cat', { cat }) : t('photos.alt.any')} /></div>
      <div className="row" style={{ gap: 8, marginTop: 12, flexWrap: 'wrap' }}>
        {cat && <StatusPill label={cat} bg="var(--violet50)" fg="var(--violet700)" />}
        <span className="grow" />
        <a className="tbtn" href={photo.url} target="_blank" rel="noopener"><Icon name="open_in_new" />{t('common.open')}</a>
        <button className="tbtn" style={{ color: 'var(--danger)' }} onClick={onDelete}><Icon name="delete" />{t('common.delete')}</button>
      </div>
    </Sheet>
  );
}

function DeletePhoto({ name, onDone }: { name: string; onDone: (gone: boolean) => void }) {
  const toast = useToast();
  useLang();
  return (
    <ConfirmDialog
      title={t('photos.confirmDelete.title')}
      body={t('reviews.confirmDelete.body')}
      action={t('common.delete')}
      danger
      onCancel={() => onDone(false)}
      onConfirm={async () => {
        try {
          await api.deletePhoto(name);
          toast(t('photos.toast.deleted'));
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
  useLang();
  const b = useBusiness();
  const toast = useToast();
  const [photo, setPhoto] = useState<{ blob: Blob; png: boolean; url: string } | null>(null);
  const [busy, setBusy] = useState(false);
  // ── PHOTO GUIDE + PRE-UPLOAD CHECK (start) ──
  const [check, setCheck] = useState<PhotoCheck | null>(null); // result for the ORIGINAL picked file
  const [guide, setGuide] = useState(false);
  const [chosen, setChosen] = useState<string | null>(null); // type picked, waiting for the owner's OK
  const guideButton = <button className="tbtn" onClick={() => setGuide(true)}><Icon name="info" />{t('photos.guideButton')}</button>;
  // ── PHOTO GUIDE + PRE-UPLOAD CHECK (end) ──
  const send = async (category: string) => {
    if (!photo) return;
    setBusy(true);
    toast(t('photos.toast.uploading'));
    try {
      const path = await api.uploadMedia(b.id, photo.blob, photo.png);
      await api.addPhoto(path, category);
      invalidate('photos', 'profile', 'activity');
      toast(t('photos.toast.added'));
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
        <Sheet label={t('photos.cantUse.label')} onClose={() => setCheck(null)}>
          <h2 className="h-small">{t('photos.cantUse.title')}</h2>
          <Gap h={8} />
          <div className="pg-msg err">{check.errors.map((m) => <div key={m}>{m}</div>)}</div>
          <Gap h={12} />
          {guideButton}
        </Sheet>
      )}
      {guide && <PhotoGuide onClose={() => setGuide(false)} />}
      {photo && (
        <Sheet label={t('photos.addTitle')} onClose={() => !busy && setPhoto(null)}>
          <img src={photo.url} alt="" style={{ width: '100%', height: 180, objectFit: 'cover', borderRadius: 16, display: 'block' }} />
          {/* PHOTO CHECK: non-blocking warnings and reminders */}
          <Gap h={12} />
          <div className="pg-msg warn">
            {check?.warnings.map((m) => <div key={m}>{m}</div>)}
            {photoReminders().map((m) => <div key={m}>{m}</div>)}
          </div>
          {guideButton}
          <Gap h={16} />
          <h2 className="h-small">{t('photos.whatShows')}</h2>
          <Gap h={8} />
          <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
            {api.PHOTO_CATEGORIES.map((c) => <SelectChip key={c.api} label={addLabel(c.api)} selected={chosen === c.api} onClick={() => !busy && setChosen(c.api)} />)}
          </div>
          <Gap h={8} />
          <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{busy ? t('common.uploading') : t('photos.pickType')}</div>
          {chosen && (
            <ConfirmDialog
              title={t('photos.confirm.title')}
              body={t('photos.confirm.body', { label: api.PHOTO_CATEGORIES.find((c) => c.api === chosen) ? addLabel(chosen) : t('photos.yourPhotos') })}
              action={t('photos.add')}
              onCancel={() => setChosen(null)}
              onConfirm={() => { const c = chosen; setChosen(null); send(c); }}
            />
          )}
        </Sheet>
      )}
    </>
  );
}
