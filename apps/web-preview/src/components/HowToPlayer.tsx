import { useEffect, useRef, useState } from 'react';
import { HOWTO_VIDEOS, howtoFor, readDismissed, writeDismissed } from '../lib/howto';
import { t, useLang } from '../i18n';
import { Icon } from '../ui';

/** Small floating how-to video for the current screen. Renders nothing when the screen has no video or it was dismissed. No autoplay. */
export function HowToPlayer({ route }: { route: string }) {
  useLang();
  const [dismissed, setDismissed] = useState<string[]>(readDismissed);
  const [open, setOpen] = useState(false);
  const [muted, setMuted] = useState(false);
  const opener = useRef<HTMLButtonElement>(null);
  const closeBtn = useRef<HTMLButtonElement>(null);
  const video = howtoFor(route, HOWTO_VIDEOS, dismissed);

  useEffect(() => { setOpen(false); }, [route]);
  useEffect(() => { if (open) closeBtn.current?.focus(); }, [open]);

  if (!video) return null;
  const close = () => { setOpen(false); requestAnimationFrame(() => opener.current?.focus()); };
  const dontShow = () => {
    const next = [...dismissed.filter((r) => r !== route), route];
    writeDismissed(next);
    setDismissed(next);
    setOpen(false);
  };

  if (!open) {
    return (
      <button ref={opener} className="howto-btn" aria-label={t('howto.open')} title={t('howto.open')} onClick={() => setOpen(true)}>
        <Icon name="info" />
      </button>
    );
  }
  return (
    <div className="howto-panel" role="dialog" aria-label={video.title} onKeyDown={(e) => { if (e.key === 'Escape') { e.stopPropagation(); close(); } }}>
      <div className="howto-head">
        <span className="howto-title">{video.title}</span>
        <button ref={closeBtn} className="howto-x" aria-label={t('howto.close')} onClick={close}><Icon name="close" /></button>
      </div>
      <video className="howto-video" src={video.url} controls playsInline preload="metadata" muted={muted} aria-label={video.title} />
      <div className="howto-actions">
        <button className="howto-link" aria-pressed={muted} onClick={() => setMuted((m) => !m)}>{muted ? t('howto.unmute') : t('howto.mute')}</button>
        <button className="howto-link" onClick={dontShow}>{t('howto.dontShow')}</button>
      </div>
    </div>
  );
}
