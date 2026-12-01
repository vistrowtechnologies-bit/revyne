// Poster studio: builds a 1080 x 1080 image in the browser and hands it back to Create Post.
// It never posts or uploads anything; the owner still reviews and confirms in Create Post.
import { useEffect, useRef, useState } from 'react';
import { useBusiness } from '../store';
import { reviewLink } from '../lib/supabase';
import { Gap, Icon, SelectChip, Sheet, useToast } from '../ui';
import { loadImg, PosterImage, renderPoster } from '../lib/posters/render';
import { t, useLang } from '../i18n';
import { Img, PosterData, TemplateId, TEMPLATES } from '../lib/posters/templates';
import '../styles.posters.css';

export default function PosterStudio({ initialHeadline = '', onUse, onClose }: { initialHeadline?: string; onUse: (img: PosterImage) => void; onClose: () => void }) {
  useLang();
  const b = useBusiness();
  const toast = useToast();
  const [tpl, setTpl] = useState<TemplateId>('classic');
  const [headline, setHeadline] = useState(initialHeadline);
  const [logo, setLogo] = useState<Img | null>(null);
  const [photo, setPhoto] = useState<Img | null>(null);
  const [showQr, setShowQr] = useState(true);
  const [showPhone, setShowPhone] = useState(false); // off by default; the owner opts in
  const [out, setOut] = useState<PosterImage | null>(null);
  const [busy, setBusy] = useState(true);
  const [err, setErr] = useState('');
  const logoIn = useRef<HTMLInputElement>(null);
  const photoIn = useRef<HTMLInputElement>(null);
  const turn = useRef(0);
  const phone = (b.phone ?? '').trim();

  const needsPhoto = TEMPLATES.find((t) => t.id === tpl)?.needsPhoto && !photo;

  useEffect(() => {
    const mine = ++turn.current;
    setBusy(true);
    const t = setTimeout(async () => {
      const data: PosterData = {
        name: b.name.trim(),
        city: (b.city ?? '').trim(),
        headline: headline.trim(),
        phone: showPhone ? phone : '',
        link: showQr && b.publicSlug ? reviewLink(b.publicSlug) : '',
        logo,
        photo,
      };
      try {
        const r = await renderPoster(tpl, data);
        if (mine !== turn.current) return URL.revokeObjectURL(r.url);
        setOut((old) => {
          if (old) URL.revokeObjectURL(old.url);
          return r;
        });
        setErr('');
      } catch (e) {
        if (mine === turn.current) setErr((e as Error).message);
      } finally {
        if (mine === turn.current) setBusy(false);
      }
    }, 250);
    return () => clearTimeout(t);
  }, [tpl, headline, logo, photo, showQr, showPhone, b.name, b.city, b.publicSlug, phone]);

  // Free the last preview when the studio closes.
  const last = useRef<PosterImage | null>(null);
  last.current = out;
  const kept = useRef(false); // the image handed to Create Post must stay alive
  useEffect(() => () => { if (last.current && !kept.current) URL.revokeObjectURL(last.current.url); }, []);

  const pick = (set: (i: Img | null) => void) => async (e: React.ChangeEvent<HTMLInputElement>) => {
    const f = e.target.files?.[0];
    e.target.value = '';
    if (!f) return;
    try {
      set(await loadImg(f));
    } catch {
      toast(t('poster.readFailed'));
    }
  };

  return (
    <Sheet label={t('poster.title')} onClose={onClose}>
      <div>
          <h2 className="h-medium" style={{ margin: 0 }}>{t('poster.title')}</h2>
          <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>
            {t('poster.intro')}
          </div>
          <Gap h={12} />
          <div className="poster-preview">
            {out && <img src={out.url} alt={t('poster.previewAlt')} style={{ opacity: busy ? 0.5 : 1 }} />}
            {busy && <span className="spinner poster-spin" />}
          </div>
          {err && <div className="poster-err">{err}</div>}
          <Gap h={12} />
          <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
            {TEMPLATES.map((tp) => <SelectChip key={tp.id} label={t(`poster.tpl.${tp.id}`)} selected={tpl === tp.id} onClick={() => setTpl(tp.id)} />)}
          </div>
          {needsPhoto && <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 6 }}>{t('poster.needsPhoto')}</div>}
          <Gap h={12} />
          <input className="input" value={headline} maxLength={120} onChange={(e) => setHeadline(e.target.value)} placeholder={t('poster.headlinePlaceholder')} />
          <div className="counter">{headline.length}/120</div>
          <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
            <button className="tbtn" onClick={() => logoIn.current?.click()}><Icon name="add_photo_alternate" />{logo ? t('poster.changeLogo') : t('poster.addLogo')}</button>
            {logo && <button className="tbtn danger" onClick={() => setLogo(null)}>{t('poster.removeLogo')}</button>}
            <button className="tbtn" onClick={() => photoIn.current?.click()}><Icon name="photo_camera" />{photo ? t('poster.changePhoto') : t('poster.addPhoto')}</button>
            {photo && <button className="tbtn danger" onClick={() => setPhoto(null)}>{t('poster.removePhoto')}</button>}
          </div>
          <input ref={logoIn} type="file" accept="image/jpeg,image/png" hidden onChange={pick(setLogo)} />
          <input ref={photoIn} type="file" accept="image/jpeg,image/png" hidden onChange={pick(setPhoto)} />
          <label className="poster-check"><input type="checkbox" checked={showQr} onChange={(e) => setShowQr(e.target.checked)} />{t('poster.showQr')}</label>
          {phone && (
            <label className="poster-check"><input type="checkbox" checked={showPhone} onChange={(e) => setShowPhone(e.target.checked)} />{t('poster.showPhone')}</label>
          )}
          <Gap h={16} />
          <div className="row" style={{ gap: 8, justifyContent: 'flex-end' }}>
            <button className="tbtn" onClick={onClose}>{t('common.cancel')}</button>
            <button className="poster-use" disabled={!out || busy || !!err} onClick={() => { if (out) { kept.current = true; onUse(out); } }}>{t('poster.use')}</button>
          </div>
      </div>
    </Sheet>
  );
}
