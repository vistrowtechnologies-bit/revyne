// lib/features/onboarding/options.dart
export const REVIEW_LANGUAGES: [string, string][] = [
  ['en', 'English'], ['hi', 'Hindi'], ['hinglish', 'Hinglish'], ['mr', 'Marathi'], ['gu', 'Gujarati'],
  ['ta', 'Tamil'], ['te', 'Telugu'], ['kn', 'Kannada'], ['ml', 'Malayalam'], ['bn', 'Bengali'],
  ['pa', 'Punjabi'], ['or', 'Odia'], ['ur', 'Urdu'],
];

export const REPLY_TONES: [string, string, string][] = [
  ['friendly', 'Friendly', 'Thank you so much! See you again soon 😊'],
  ['professional', 'Professional', 'Thank you for your feedback. We appreciate your visit.'],
  ['warm', 'Warm', 'This made our day — thank you for choosing us!'],
  ['formal', 'Formal', 'We sincerely thank you for your valuable review.'],
];

export const MAX_PRODUCTS = 20;
export const MAX_REVIEW_LANGUAGES = 10;

/** Message shared with customers on WhatsApp — honest feedback only (review_link_card.dart). */
export function reviewRequestMessage(businessName: string, link: string, customerName?: string) {
  const n = (customerName ?? '').trim();
  return `Namaste${n ? ` ${n}` : ''}! Thank you for visiting ${businessName}. We'd love to hear about your experience: ${link}`;
}

/** Opens WhatsApp (wa.me) in a new tab. A 10-digit number is taken as Indian unless
 *  `international` says the number already includes its country code (e.g. Singapore
 *  65 + 8 digits is also 10 digits long). */
export function openWhatsApp(text: string, phone?: string, opts?: { international?: boolean }) {
  const digits = (phone ?? '').replace(/\D/g, '');
  const to = digits ? (digits.length === 10 && !opts?.international ? `91${digits}` : digits) : '';
  window.open(`https://wa.me/${to}?text=${encodeURIComponent(text)}`, '_blank', 'noopener');
}

/** Shares a link with the device's own share sheet (phones, some browsers). Where there is none the link is copied.
 *  Returns what happened so the screen can say it plainly. The owner chooses who gets it; nothing is sent from here. */
export async function shareLink(opts: { title: string; text: string; url: string }): Promise<'shared' | 'copied' | 'cancelled' | 'failed'> {
  if (typeof navigator.share === 'function') { // not-an-icon
    try {
      await navigator.share(opts);
      return 'shared';
    } catch (e) {
      if ((e as DOMException)?.name === 'AbortError') return 'cancelled'; // the owner closed the share sheet
      // any other error: fall through to copying
    }
  }
  try {
    await navigator.clipboard.writeText(opts.url);
    return 'copied';
  } catch {
    return 'failed';
  }
}
