// Renders a poster to a PNG Blob (client side only). Nothing here posts or uploads anything:
// the caller hands the blob to the Create Post form and the owner confirms as usual.
import { drawPoster, Img, PosterData, SIZE, TemplateId } from './templates';
import { font } from './text';

export const MIN_BYTES = 10 * 1024; // Google photo spec: 10 KB to 5 MB
export const MAX_BYTES = 5 * 1024 * 1024;

export type PosterImage = { blob: Blob; png: boolean; url: string };

/** Loads the picked file as a drawable image (any size; decoded at its own resolution, capped at 2048). */
export async function loadImg(file: File | Blob): Promise<Img> {
  const bmp = await createImageBitmap(file);
  const s = Math.min(1, 2048 / Math.max(bmp.width, bmp.height));
  if (s === 1) return { src: bmp, w: bmp.width, h: bmp.height };
  const c = document.createElement('canvas');
  c.width = Math.round(bmp.width * s);
  c.height = Math.round(bmp.height * s);
  c.getContext('2d')!.drawImage(bmp, 0, 0, c.width, c.height);
  return { src: c, w: c.width, h: c.height };
}

/** Make sure the app font (and a Devanagari fallback if installed) is ready before the first measure. */
export async function loadFonts(sample: string) {
  try {
    await Promise.all([800, 700, 600].map((w) => document.fonts.load(font(w, 40), sample)));
    await document.fonts.ready;
  } catch {
    /* system fonts will do */
  }
}

const toBlob = (c: HTMLCanvasElement, type: string, q?: number) =>
  new Promise<Blob>((res, rej) => c.toBlob((b) => (b ? res(b) : rej(new Error('Could not make the image.'))), type, q));

/**
 * PNG first. If a busy photo pushes it past 5 MB it is re-encoded as JPEG (still 1080 x 1080).
 * Throws if the result cannot land between 10 KB and 5 MB.
 */
export async function renderPoster(id: TemplateId, data: PosterData): Promise<PosterImage> {
  await loadFonts(`${data.name} ${data.city} ${data.headline}`);
  const c = document.createElement('canvas');
  c.width = c.height = SIZE;
  drawPoster(c.getContext('2d')!, id, data);
  let blob = await toBlob(c, 'image/png');
  let png = true;
  for (let q = 0.92; blob.size > MAX_BYTES && q > 0.5; q -= 0.1) {
    blob = await toBlob(c, 'image/jpeg', q);
    png = false;
  }
  if (blob.size > MAX_BYTES || blob.size < MIN_BYTES) throw new Error('The image came out an unusable size. Try a different photo or template.');
  return { blob, png, url: URL.createObjectURL(blob) };
}
