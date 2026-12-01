// Per-rating AI reply settings (build order step 3). Mirrors businesses.reply_settings
// and backend/supabase/functions/_shared/reply_prompt.ts. Pure, so it can be tested.

export type ReplyLength = 'auto' | 'ultra_short' | 'short' | 'medium' | 'long';
export type ReplyLanguage = 'same' | 'en' | 'hi' | 'hinglish' | 'mr' | 'gu' | 'ta' | 'te' | 'kn' | 'ml' | 'bn' | 'pa' | 'or' | 'ur';
export type ReplyGroup = 'high' | 'low';
export type GroupSettings = { length: ReplyLength; language: ReplyLanguage };
export type ReplySettings = Record<ReplyGroup, GroupSettings>;

export const LENGTH_OPTIONS: { value: ReplyLength; label: string }[] = [
  { value: 'auto', label: 'Automatic' },
  { value: 'ultra_short', label: 'Very short' },
  { value: 'short', label: 'Short' },
  { value: 'medium', label: 'Medium' },
  { value: 'long', label: 'Long' },
];
export const LANGUAGE_OPTIONS: { value: ReplyLanguage; label: string }[] = [
  { value: 'same', label: "Review's language" },
  { value: 'en', label: 'English' },
  { value: 'hi', label: 'Hindi' },
  { value: 'hinglish', label: 'Hinglish' },
];
/** Flip to true once the owner has applied migration 20261128000000 and gbp-reviews is redeployed; until then the
 *  ten extra languages are hidden so nobody picks one the server would refuse. */
export const MORE_LANGUAGES_LIVE = false;

/** Behind the "More languages" sheet (same ten as the review page). Needs migration 20261128000000 applied and gbp-reviews deployed. */
export const MORE_LANGUAGES: { value: ReplyLanguage; label: string; native: string }[] = [
  { value: 'mr', label: 'Marathi', native: 'मराठी' },
  { value: 'gu', label: 'Gujarati', native: 'ગુજરાતી' },
  { value: 'ta', label: 'Tamil', native: 'தமிழ்' },
  { value: 'te', label: 'Telugu', native: 'తెలుగు' },
  { value: 'kn', label: 'Kannada', native: 'ಕನ್ನಡ' },
  { value: 'ml', label: 'Malayalam', native: 'മലയാളം' },
  { value: 'bn', label: 'Bengali', native: 'বাংলা' },
  { value: 'pa', label: 'Punjabi', native: 'ਪੰਜਾਬੀ' },
  { value: 'or', label: 'Odia', native: 'ଓଡ଼ିଆ' },
  { value: 'ur', label: 'Urdu', native: 'اردو' },
];
/** Four stops for the length slider, shortest first (Automatic is a separate switch). */
export const SLIDER_STOPS: { value: Exclude<ReplyLength, 'auto'>; label: string }[] = [
  { value: 'ultra_short', label: 'Ultra short' },
  { value: 'short', label: 'Short' },
  { value: 'medium', label: 'Medium' },
  { value: 'long', label: 'Long' },
];
export const GROUP_OPTIONS: { value: ReplyGroup; label: string }[] = [
  { value: 'high', label: '3–5 stars' },
  { value: 'low', label: '1–2 stars' },
];

const LENGTHS = new Set(LENGTH_OPTIONS.map((o) => o.value));
const LANGS = new Set<ReplyLanguage>([...LANGUAGE_OPTIONS.map((o) => o.value), ...MORE_LANGUAGES.map((o) => o.value)]);

/** Reads the stored JSON; anything missing or unknown becomes the previous behaviour. */
export function normalizeSettings(raw: unknown): ReplySettings {
  const read = (g: unknown): GroupSettings => {
    const o = (g && typeof g === 'object' ? g : {}) as Record<string, unknown>;
    return {
      length: LENGTHS.has(o.length as ReplyLength) ? (o.length as ReplyLength) : 'auto',
      language: LANGS.has(o.language as ReplyLanguage) ? (o.language as ReplyLanguage) : 'same',
    };
  };
  const r = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  return { high: read(r.high), low: read(r.low) };
}

/** What is saved: only non-default values, so the database keeps "no settings" as {}. */
export function toStored(s: ReplySettings): Record<string, Partial<GroupSettings>> {
  const out: Record<string, Partial<GroupSettings>> = {};
  for (const g of ['high', 'low'] as ReplyGroup[]) {
    const v: Partial<GroupSettings> = {};
    if (s[g].length !== 'auto') v.length = s[g].length;
    if (s[g].language !== 'same') v.language = s[g].language;
    if (Object.keys(v).length) out[g] = v;
  }
  return out;
}

// Fixed example sentences (not AI). Real drafts respond to what each review says.
// English follows the kind of business (a meal, a visit, an appointment...); Hindi and Hinglish stay generic until a
// native speaker has checked more wording. The ten added languages have no example text: they say so instead.
export type BusinessKind = 'food' | 'care' | 'beauty' | 'retail' | 'learning' | 'service' | 'general';

/** What the owner's Google category suggests, by words in its name. Order matters: first match wins. */
export function businessKind(category?: string | null): BusinessKind {
  const c = (category ?? '').toLowerCase();
  if (!c) return 'general';
  if (/restaurant|caf[eé]|bakery|sweet|food|kitchen|dhaba|catering|ice cream|juice|\btea\b|pizza|biryani|snack|bar\b/.test(c)) return 'food';
  if (/dentist|dental|clinic|doctor|hospital|physio|pharmacy|diagnostic|medical|ayurved|health/.test(c)) return 'care';
  if (/salon|spa\b|beauty|barber|makeup|gym|fitness|yoga|massage|parlou?r/.test(c)) return 'beauty';
  if (/school|coaching|tuition|academy|institute|classes|training|college|learning/.test(c)) return 'learning';
  if (/shop|store|boutique|mart|supermarket|showroom|jewel|garment|furniture|electronics/.test(c)) return 'retail';
  if (/agency|consult|marketing|repair|service|contractor|advisor|software|design|photograph/.test(c)) return 'service';
  return 'general';
}
const THING: Record<BusinessKind, string> = { food: 'meal', care: 'appointment', beauty: 'visit', retail: 'shopping', learning: 'classes', service: 'experience working with us', general: 'visit' };

function englishSample(group: ReplyGroup, kind: BusinessKind): string[] {
  if (group === 'high') {
    return ['Thank you so much for your kind words!', `We are really glad you enjoyed your ${THING[kind]} at {name}.`, 'Your feedback means a lot to our team.', kind === 'care' ? 'Please do look after yourself, and see us again whenever you need.' : 'We look forward to welcoming you again soon.'];
  }
  const fix: Record<BusinessKind, string> = {
    food: 'Please speak to our team directly so we can look into your meal and put it right.',
    care: 'Please call our team directly so we can look into your appointment and put it right.',
    beauty: 'Please speak to our team directly so we can look into your visit and put it right.',
    retail: 'Please speak to our team directly so we can look into your purchase and put it right.',
    learning: 'Please speak to our team directly so we can look into your classes and put it right.',
    service: 'Please speak to our team directly so we can look into the work and put it right.',
    general: 'Please speak to our team directly so we can put it right.',
  };
  return ['We are sorry to hear about your experience.', 'This is not the standard we aim for at {name}.', fix[kind], 'Thank you for telling us; it helps us improve.'];
}

const SAMPLES: Record<'hi' | 'hinglish', Record<ReplyGroup, string[]>> = {
  hi: {
    high: ['आपके प्यारे शब्दों के लिए बहुत धन्यवाद!', 'हमें खुशी है कि आपको {name} आना अच्छा लगा।', 'आपकी राय हमारी टीम के लिए बहुत मायने रखती है।', 'हम जल्द ही आपका फिर से स्वागत करने की आशा करते हैं।'],
    low: ['आपके अनुभव के बारे में जानकर हमें खेद है।', '{name} में हम ऐसा अनुभव नहीं चाहते।', 'कृपया हमारी टीम से सीधे बात करें ताकि हम इसे ठीक कर सकें।', 'बताने के लिए धन्यवाद, इससे हमें सुधार करने में मदद मिलती है।'],
  },
  hinglish: {
    high: ['Aapke pyaare words ke liye bahut thank you!', 'Humein khushi hai ki aapko {name} aana achha laga.', 'Aapka feedback hamari team ke liye bahut matter karta hai.', 'Jaldi phir milte hain!'],
    low: ['Aapke experience ke baare mein sunke humein afsos hai.', '{name} mein hum aisa experience nahi chahte.', 'Please hamari team se seedha baat kijiye, hum ise theek karenge.', 'Batane ke liye thank you, isse humein improve karne mein help milti hai.'],
  },
};
const COUNT: Record<ReplyLength, number> = { ultra_short: 1, short: 2, medium: 3, long: 4, auto: 3 };

/** An example of the style for the settings screen (fixed text, not an AI draft), or null for a language without one. */
export function sampleReply(group: ReplyGroup, s: GroupSettings, businessName: string, category?: string | null): string | null {
  const lang = s.language === 'same' ? 'en' : s.language;
  const lines = lang === 'en' ? englishSample(group, businessKind(category)) : lang === 'hi' || lang === 'hinglish' ? SAMPLES[lang][group] : null;
  if (!lines) return null;
  return lines.slice(0, COUNT[s.length]).map((x) => x.replace('{name}', businessName)).join(' ');
}
