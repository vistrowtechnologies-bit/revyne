// Four 1080 x 1080 poster templates. Every element is drawn only if the owner supplied it:
// no placeholder labels, no invented offers, prices or claims. The only fixed wording is the
// QR caption, which is a plain instruction (it never asks for a rating).
import { drawQr } from './qr';
import { Ctx, drawLines, fit, font } from './text';

export const SIZE = 1080;
export type TemplateId = 'classic' | 'bold' | 'photo' | 'light';
export const TEMPLATES: { id: TemplateId; label: string; needsPhoto?: boolean }[] = [
  { id: 'classic', label: 'Classic' },
  { id: 'bold', label: 'Bold' },
  { id: 'photo', label: 'Photo', needsPhoto: true },
  { id: 'light', label: 'Light' },
];

export type Img = { src: CanvasImageSource; w: number; h: number };
export type PosterData = {
  name: string;
  city: string; // '' when unknown
  headline: string; // '' when the owner left it empty
  phone: string; // '' unless the owner switched it on
  link: string; // review link; '' draws no QR
  logo?: Img | null;
  photo?: Img | null;
};

export const QR_CAPTION = 'Scan to share your experience on Google';
const VIOLET = '#6334E2';
const INK = '#16112E';

type Block = { h: number; draw: (y: number) => void };
type Look = { x: number; w: number; align: 'left' | 'center'; name: string; sub: string; head: string; plate: boolean; qrDark?: string };

function roundRect(ctx: Ctx, x: number, y: number, w: number, h: number, r: number) {
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}

/** Scale-to-cover into a box (clipped). */
function cover(ctx: Ctx, im: Img, x: number, y: number, w: number, h: number) {
  const s = Math.max(w / im.w, h / im.h);
  const dw = im.w * s, dh = im.h * s;
  ctx.save();
  ctx.beginPath();
  ctx.rect(x, y, w, h);
  ctx.clip();
  ctx.drawImage(im.src, x + (w - dw) / 2, y + (h - dh) / 2, dw, dh);
  ctx.restore();
}

/** Scale-to-contain inside a box, never cropped. */
function contain(ctx: Ctx, im: Img, x: number, y: number, w: number, h: number) {
  const s = Math.min(w / im.w, h / im.h);
  ctx.drawImage(im.src, x + (w - im.w * s) / 2, y + (h - im.h * s) / 2, im.w * s, im.h * s);
}

/** Text blocks for one scale factor (1 = largest). Returns blocks and their total height. */
function blocks(ctx: Ctx, p: PosterData, look: Look, s: number, withQr: boolean): { list: Block[]; total: number } {
  const list: Block[] = [];
  const gap = Math.round(30 * s);
  const cx = look.align === 'center' ? look.x + look.w / 2 : look.x;
  const ax = look.align;
  if (p.logo) {
    const box = Math.round(170 * s);
    list.push({
      h: box,
      draw: (y) => {
        const x = look.align === 'center' ? cx - box / 2 : look.x;
        if (look.plate) {
          ctx.save();
          ctx.shadowColor = 'rgba(22,17,46,.18)';
          ctx.shadowBlur = 24;
          ctx.fillStyle = '#fff';
          roundRect(ctx, x, y, box, box, 32);
          ctx.fill();
          ctx.restore();
        }
        const pad = look.plate ? 14 : 0;
        contain(ctx, p.logo!, x + pad, y + pad, box - pad * 2, box - pad * 2);
      },
    });
  }
  const nm = fit(ctx, p.name, 800, 76 * s, 30, look.w, 200 * s, 2);
  list.push({ h: nm.lines.length * nm.lineH, draw: (y) => { ctx.fillStyle = look.name; drawLines(ctx, nm, 800, cx, y, ax); } });
  if (p.city) {
    const c = fit(ctx, p.city, 600, 36 * s, 22, look.w, 60 * s, 1);
    list.push({ h: c.lineH, draw: (y) => { ctx.fillStyle = look.sub; drawLines(ctx, c, 600, cx, y, ax); } });
  }
  if (p.headline) {
    const hd = fit(ctx, p.headline, 800, 68 * s, 28, look.w, 270 * s, 4, 1.2);
    list.push({ h: hd.lines.length * hd.lineH, draw: (y) => { ctx.fillStyle = look.head; drawLines(ctx, hd, 800, cx, y, ax); } });
  }
  if (withQr && p.link) {
    const q = Math.round(330 * s);
    const cap = fit(ctx, QR_CAPTION, 600, 28 * s, 20, look.w, 80, 2);
    list.push({
      h: q + 14 + cap.lines.length * cap.lineH + 24,
      draw: (y0) => {
        const y = y0 + 12; // room for the plate edge
        const x = look.align === 'center' ? cx - q / 2 : look.x;
        // Rounded plate behind the QR so it scans on any background.
        ctx.save();
        ctx.fillStyle = '#fff';
        roundRect(ctx, x - 6, y - 6, q + 12, q + 12, 28);
        ctx.fill();
        ctx.restore();
        drawQr(ctx, p.link, x, y, q, look.qrDark ?? INK);
        ctx.fillStyle = look.sub;
        drawLines(ctx, cap, 600, cx, y + q + 14, ax);
      },
    });
  }
  if (p.phone) {
    const ph = fit(ctx, p.phone, 700, 38 * s, 24, look.w, 60, 1);
    list.push({ h: ph.lineH, draw: (y) => { ctx.fillStyle = look.name; drawLines(ctx, ph, 700, cx, y, ax); } });
  }
  const total = list.reduce((a, b) => a + b.h, 0) + gap * Math.max(0, list.length - 1);
  return { list, total };
}

/** Shrinks the whole stack until it fits the height, then draws it (vertically 'center' or 'bottom'). */
function stack(ctx: Ctx, p: PosterData, look: Look, top: number, maxH: number, valign: 'center' | 'bottom', withQr = true) {
  let s = 1;
  let b = blocks(ctx, p, look, s, withQr);
  while (b.total > maxH && s > 0.5) {
    s = Math.round((s - 0.05) * 100) / 100;
    b = blocks(ctx, p, look, s, withQr);
  }
  const gap = Math.round(30 * s);
  let y = valign === 'center' ? top + Math.max(0, (maxH - b.total) / 2) : top + Math.max(0, maxH - b.total);
  for (const bl of b.list) {
    bl.draw(y);
    y += bl.h + gap;
  }
}

function violetGradient(ctx: Ctx) {
  const g = ctx.createLinearGradient(0, 0, SIZE, SIZE);
  g.addColorStop(0, '#7B4BF0');
  g.addColorStop(1, '#391698');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, SIZE, SIZE);
}

const draw: Record<TemplateId, (ctx: Ctx, p: PosterData) => void> = {
  // White card on a violet frame, centred, like the printed review poster.
  classic(ctx, p) {
    violetGradient(ctx);
    ctx.fillStyle = '#fff';
    roundRect(ctx, 56, 56, SIZE - 112, SIZE - 112, 56);
    ctx.fill();
    stack(ctx, p, { x: 140, w: SIZE - 280, align: 'center', name: INK, sub: '#5B5575', head: VIOLET, plate: false }, 110, SIZE - 220, 'center');
  },
  // Full violet, big white type, soft circles for depth.
  bold(ctx, p) {
    violetGradient(ctx);
    ctx.fillStyle = 'rgba(255,255,255,.07)';
    ctx.beginPath(); ctx.arc(SIZE - 80, 120, 330, 0, Math.PI * 2); ctx.fill();
    ctx.beginPath(); ctx.arc(60, SIZE - 40, 260, 0, Math.PI * 2); ctx.fill();
    stack(ctx, p, { x: 110, w: SIZE - 220, align: 'center', name: '#fff', sub: 'rgba(255,255,255,.82)', head: '#E8E2F9', plate: true }, 90, SIZE - 180, 'center');
  },
  // Owner photo full-bleed with a dark scrim; text bottom-left, QR bottom-right. Falls back to violet if no photo.
  photo(ctx, p) {
    if (p.photo) cover(ctx, p.photo, 0, 0, SIZE, SIZE);
    else violetGradient(ctx);
    const g = ctx.createLinearGradient(0, SIZE * 0.25, 0, SIZE);
    g.addColorStop(0, 'rgba(10,6,28,0)');
    g.addColorStop(1, 'rgba(10,6,28,.88)');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, SIZE, SIZE);
    const hasQr = !!p.link;
    const q = 280;
    const textW = hasQr ? SIZE - 120 - q - 50 : SIZE - 120;
    // The logo, if any, sits top-left on a plate.
    if (p.logo) {
      ctx.save();
      ctx.shadowColor = 'rgba(0,0,0,.3)';
      ctx.shadowBlur = 24;
      ctx.fillStyle = '#fff';
      roundRect(ctx, 60, 60, 150, 150, 30);
      ctx.fill();
      ctx.restore();
      contain(ctx, p.logo, 72, 72, 126, 126);
    }
    stack(ctx, { ...p, logo: null, link: '' }, { x: 60, w: textW, align: 'left', name: '#fff', sub: 'rgba(255,255,255,.85)', head: '#fff', plate: false }, 260, SIZE - 260 - 60, 'bottom', false);
    if (hasQr) {
      const x = SIZE - 60 - q, y = SIZE - 60 - q - 62;
      ctx.fillStyle = '#fff';
      roundRect(ctx, x - 14, y - 14, q + 28, q + 28 + 62, 30);
      ctx.fill();
      drawQr(ctx, p.link, x, y, q);
      const cap = fit(ctx, 'Scan to review us', 700, 28, 20, q, 40, 1);
      ctx.fillStyle = INK;
      drawLines(ctx, cap, 700, x + q / 2, y + q + 10, 'center');
    }
  },
  // Quiet off-white layout, left aligned, violet accent bar.
  light(ctx, p) {
    ctx.fillStyle = '#F7F6FC';
    ctx.fillRect(0, 0, SIZE, SIZE);
    ctx.fillStyle = VIOLET;
    ctx.fillRect(0, 0, 24, SIZE);
    stack(ctx, p, { x: 110, w: SIZE - 220, align: 'left', name: INK, sub: '#5B5575', head: VIOLET, plate: true }, 100, SIZE - 200, 'center');
  },
};

export function drawPoster(ctx: Ctx, id: TemplateId, p: PosterData) {
  ctx.clearRect(0, 0, SIZE, SIZE);
  ctx.textBaseline = 'top';
  draw[id](ctx, p);
  ctx.font = font(500, 12); // leave the context in a defined state
}
