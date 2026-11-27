// Pre-upload photo checks. Pure functions, no network, no DOM except readPhotoMeta.
//
// SOURCE: COMPETITOR_STUDY.md, "Google's own photo and video rules" (Google Business Profile Help
// 6103862 and 6123536, Maps policy 7411351). Only rules stated there are used:
//   Photos: JPG or PNG; 10 KB to 5 MB; recommended 720 x 720 px; minimum 250 x 250 px.
// NOT stated there, so NOT checked: logo size, cover-photo ratio, any video format, or any AI rule beyond
// "no excessive filters or AI". Videos are not handled here at all (this screen only picks photos).
//
// WHAT THE CHECK CAN KNOW: run it on the ORIGINAL picked File, before api.shrinkImage. shrinkImage
// downscales to at most 2048 px on the long side and re-encodes (JPEG quality 0.85, or PNG), so the blob that is
// actually uploaded has a different byte size and possibly smaller pixels than the original. Checking the
// shrunk blob would judge RevYne's copy, not the owner's photo. Consequences:
//   - Size and pixel limits are judged on the original, which is what the owner picked.
//   - The uploaded copy can be smaller or larger in bytes than the original; this is not re-checked. Only
//     files over 5 MB are rejected up front, and shrinking only ever shrinks pixels, so a pass here is a
//     reasonable (not guaranteed) pass for the uploaded copy.
//   - Format is judged from the browser-reported MIME type (File.type), which comes from the extension and
//     can be wrong or empty; it is not a check of the file's real bytes. The browser decoding it is the
//     second signal (readPhotoMeta fails for unreadable files).
//   - Focus, lighting, stock photos, screenshots, filters, added text, borders, people, and "must represent
//     reality" cannot be judged by code. They appear only as non-blocking reminders.
//   - Google, not RevYne, decides what goes live.

export const PHOTO_LIMITS = {
  minBytes: 10 * 1024, // 10 KB
  maxBytes: 5 * 1024 * 1024, // 5 MB
  minPx: 250,
  recommendedPx: 720,
} as const;

export type PhotoMeta = { type: string; size: number; width: number; height: number };
export type PhotoCheck = {
  /** Hard rules from Google's specs. If any, do not upload. */
  errors: string[];
  /** Advice only. Never blocks. */
  warnings: string[];
};

const kb = (n: number) => `${(n / 1024).toFixed(0)} KB`;
const mb = (n: number) => `${(n / 1024 / 1024).toFixed(1)} MB`;

/** Subjective rules code cannot judge. Shown as a reminder, never as a block. */
export const PHOTO_REMINDERS: string[] = [
  'RevYne cannot tell whether a photo is in focus, well lit, a stock photo or heavily filtered. Google decides.',
  'Use a photo you took at the place. Avoid stock photos, screenshots, collages, added text or borders.',
];

export function checkPhoto(m: PhotoMeta): PhotoCheck {
  const errors: string[] = [];
  const warnings: string[] = [];
  const t = m.type.toLowerCase();
  if (t !== 'image/jpeg' && t !== 'image/png') errors.push('Google accepts JPG or PNG photos only.');
  if (m.size > PHOTO_LIMITS.maxBytes) errors.push(`This photo is ${mb(m.size)}. Google's limit is 5 MB.`);
  else if (m.size < PHOTO_LIMITS.minBytes) errors.push(`This photo is only ${kb(m.size)}. Google needs at least 10 KB.`);
  if (m.width < PHOTO_LIMITS.minPx || m.height < PHOTO_LIMITS.minPx) {
    errors.push(`This photo is ${m.width} x ${m.height} px. Google needs at least 250 x 250 px.`);
  } else if (m.width < PHOTO_LIMITS.recommendedPx || m.height < PHOTO_LIMITS.recommendedPx) {
    warnings.push(`This photo is ${m.width} x ${m.height} px. Google recommends 720 x 720 px or more.`);
  }
  return { errors, warnings };
}

/** Browser-only: reads pixel size of the ORIGINAL file. Rejects if the browser cannot decode it. */
export async function readPhotoMeta(file: File): Promise<PhotoMeta> {
  const bmp = await createImageBitmap(file);
  const meta = { type: file.type, size: file.size, width: bmp.width, height: bmp.height };
  bmp.close?.();
  return meta;
}

/** Original file in, verdict out. An undecodable file is a blocking error. */
export async function checkPhotoFile(file: File): Promise<PhotoCheck> {
  try {
    return checkPhoto(await readPhotoMeta(file));
  } catch {
    const base = checkPhoto({ type: file.type, size: file.size, width: PHOTO_LIMITS.recommendedPx, height: PHOTO_LIMITS.recommendedPx });
    return { errors: [...base.errors, 'This file could not be read as a photo.'], warnings: [] };
  }
}
