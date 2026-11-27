// Draws the review-link QR straight onto the canvas as square modules.
// Uses the same `qrcode` package as lib/pdf.ts (GetReviews' on-screen preview uses qrcode.react, same encoder family).
import QRCode from 'qrcode';
import type { Ctx } from './text';

/** Draws a QR of `link` into a size x size box at (x, y), dark modules on a white plate with a 4-module quiet zone. */
export function drawQr(ctx: Ctx, link: string, x: number, y: number, size: number, dark = '#16112E') {
  const qr = QRCode.create(link, { errorCorrectionLevel: 'M' });
  const n = qr.modules.size;
  const quiet = 4;
  const cell = Math.floor(size / (n + quiet * 2));
  const total = cell * (n + quiet * 2);
  const ox = x + Math.round((size - total) / 2);
  const oy = y + Math.round((size - total) / 2);
  ctx.fillStyle = '#FFFFFF';
  ctx.fillRect(ox, oy, total, total);
  ctx.fillStyle = dark;
  for (let r = 0; r < n; r++) for (let c = 0; c < n; c++) if (qr.modules.get(r, c)) ctx.fillRect(ox + (c + quiet) * cell, oy + (r + quiet) * cell, cell, cell);
}
