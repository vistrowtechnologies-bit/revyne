// Text measurement and wrapping for the poster canvas. No DOM beyond a 2D context,
// so it also runs against a node canvas in tests.

export type Ctx = CanvasRenderingContext2D;

/** Latin first (Plus Jakarta Sans ships with the app), then Devanagari and system fallbacks. */
export const FONT_STACK =
  "'Plus Jakarta Sans', 'Noto Sans Devanagari', 'Kohinoor Devanagari', 'Devanagari Sangam MN', 'Mangal', system-ui, sans-serif";

export const font = (weight: number, px: number) => `${weight} ${px}px ${FONT_STACK}`;

const seg = (s: string, g: 'word' | 'grapheme'): string[] => {
  const S = (Intl as any).Segmenter;
  if (S) return Array.from(new S(undefined, { granularity: g }).segment(s), (x: any) => x.segment as string);
  return g === 'word' ? s.split(/(\s+)/).filter(Boolean) : Array.from(s);
};

/** Greedy wrap by word; a single word wider than the box is broken at grapheme boundaries (keeps Devanagari clusters whole). */
export function wrap(ctx: Ctx, text: string, maxW: number): string[] {
  const lines: string[] = [];
  for (const para of text.replace(/\r/g, '').split('\n')) {
    let line = '';
    const push = () => {
      if (line.trim()) lines.push(line.trim());
      line = '';
    };
    for (const w of seg(para, 'word')) {
      // Closing punctuation (e.g. the Hindi danda) never starts a line.
      if (line && /^[\p{P}]+$/u.test(w)) {
        line += w;
        continue;
      }
      if (ctx.measureText(line + w).width <= maxW) {
        line += w;
        continue;
      }
      push();
      if (ctx.measureText(w.trim()).width <= maxW) {
        line = w.trimStart();
        continue;
      }
      for (const g of seg(w, 'grapheme')) {
        if (ctx.measureText(line + g).width > maxW && line) push();
        line += g;
      }
    }
    push();
  }
  return lines;
}

export type Fitted = { lines: string[]; size: number; lineH: number };

/**
 * Largest font size in [minPx, maxPx] whose wrapped text fits maxW x maxH and maxLines.
 * If even minPx does not fit, the text is cut with an ellipsis rather than overflowing.
 */
export function fit(ctx: Ctx, text: string, weight: number, maxPx: number, minPx: number, maxW: number, maxH: number, maxLines: number, lh = 1.18): Fitted {
  for (let px = maxPx; px >= minPx; px -= 2) {
    ctx.font = font(weight, px);
    const lines = wrap(ctx, text, maxW);
    if (lines.length <= maxLines && lines.length * px * lh <= maxH) return { lines, size: px, lineH: px * lh };
  }
  ctx.font = font(weight, minPx);
  let lines = wrap(ctx, text, maxW);
  const cap = Math.max(1, Math.min(maxLines, Math.floor(maxH / (minPx * lh))));
  if (lines.length > cap) {
    lines = lines.slice(0, cap);
    let last = lines[cap - 1];
    while (last && ctx.measureText(last + '…').width > maxW) last = seg(last, 'grapheme').slice(0, -1).join('');
    lines[cap - 1] = last.trimEnd() + '…';
  }
  return { lines, size: minPx, lineH: minPx * lh };
}

/** Draws fitted lines; returns the y after the last line. align is 'left' or 'center'. */
export function drawLines(ctx: Ctx, f: Fitted, weight: number, x: number, y: number, align: 'left' | 'center'): number {
  ctx.font = font(weight, f.size);
  ctx.textAlign = align;
  ctx.textBaseline = 'top';
  f.lines.forEach((l, i) => ctx.fillText(l, x, y + i * f.lineH));
  return y + f.lines.length * f.lineH;
}
