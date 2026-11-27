// Poster studio: builds a 1080 x 1080 image in the browser and hands it back to Create Post.
// It never posts or uploads anything; the owner still reviews and confirms in Create Post.
import { useEffect, useRef, useState } from 'react';
import { useBusiness } from '../store';
import { reviewLink } from '../lib/supabase';
import { Gap, Icon, SelectChip, useToast } from '../ui';
import { loadImg, PosterImage, renderPoster } from '../lib/posters/render';
import { Img, PosterData, TemplateId, TEMPLATES } from '../lib/posters/templates';
import '../styles.posters.css';

export default function PosterStudio({ initialHeadline = '', onUse, onClose }: { initialHeadline?: string; onUse: (img: PosterImage) => void; onClose: () => void }) {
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
      toast('Could not read that picture. Try a JPG or PNG.');
    }
  };

  return (
    <div className="scrim" onClick={(e) => e.target === e.currentTarget && onClose()}>
      <div className="sheet poster-sheet" role="dialog" aria-label="Make an image">
        <div className="handle" />
        <div className="sheet-body">
          <h2 className="h-medium" style={{ margin: 0 }}>Make an image</h2>
          <div className="muted" style={{ fontSize: 14, marginTop: 4 }}>
            For your Google post. For the Photos tab, use real photos of your place instead; Google asks for photos you took yourself, without added text.
          </div>
          <Gap h={12} />
          <div className="poster-preview">
            {out && <img src={out.url} alt="Poster preview" style={{ opacity: busy ? 0.5 : 1 }} />}
            {busy && <span className="spinner poster-spin" />}
          </div>
          {err && <div className="poster-err">{err}</div>}
          <Gap h={12} />
          <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
            {TEMPLATES.map((t) => <SelectChip key={t.id} label={t.label} selected={tpl === t.id} onClick={() => setTpl(t.id)} />)}
          </div>
          {needsPhoto && <div className="muted" style={{ fontSize: 13, marginTop: 6 }}>Add a photo below to use the full-photo look (without one it shows a plain violet background).</div>}
          <Gap h={12} />
          <input className="input" value={headline} maxLength={120} onChange={(e) => setHeadline(e.target.value)} placeholder="Headline (optional), in your own words" />
          <div className="counter">{headline.length}/120</div>
          <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
            <button className="tbtn" onClick={() => logoIn.current?.click()}><Icon name="add_photo_alternate" />{logo ? 'Change logo' : 'Add logo'}</button>
            {logo && <button className="tbtn danger" onClick={() => setLogo(null)}>Remove logo</button>}
            <button className="tbtn" onClick={() => photoIn.current?.click()}><Icon name="photo_camera" />{photo ? 'Change photo' : 'Add photo'}</button>
            {photo && <button className="tbtn danger" onClick={() => setPhoto(null)}>Remove photo</button>}
          </div>
          <input ref={logoIn} type="file" accept="image/jpeg,image/png" hidden onChange={pick(setLogo)} />
          <input ref={photoIn} type="file" accept="image/jpeg,image/png" hidden onChange={pick(setPhoto)} />
          <label className="poster-check"><input type="checkbox" checked={showQr} onChange={(e) => setShowQr(e.target.checked)} />Show the review QR code</label>
          {phone && (
            <label className="poster-check"><input type="checkbox" checked={showPhone} onChange={(e) => setShowPhone(e.target.checked)} />Show my phone number on the image</label>
          )}
          <Gap h={16} />
          <div className="row" style={{ gap: 8, justifyContent: 'flex-end' }}>
            <button className="tbtn" onClick={onClose}>Cancel</button>
            <button className="poster-use" disabled={!out || busy || !!err} onClick={() => { if (out) { kept.current = true; onUse(out); } }}>Use this image</button>
          </div>
        </div>
      </div>
    </div>
  );
}
