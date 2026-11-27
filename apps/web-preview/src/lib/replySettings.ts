// Per-rating AI reply settings (build order step 3). Mirrors businesses.reply_settings
// and backend/supabase/functions/_shared/reply_prompt.ts. Pure, so it can be tested.

export type ReplyLength = 'auto' | 'ultra_short' | 'short' | 'medium' | 'long';
export type ReplyLanguage = 'same' | 'en' | 'hi' | 'hinglish';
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
export const GROUP_OPTIONS: { value: ReplyGroup; label: string }[] = [
  { value: 'high', label: '3–5 stars' },
  { value: 'low', label: '1–2 stars' },
];

const LENGTHS = new Set(LENGTH_OPTIONS.map((o) => o.value));
const LANGS = new Set(LANGUAGE_OPTIONS.map((o) => o.value));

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
const SAMPLES: Record<Exclude<ReplyLanguage, 'same'>, Record<ReplyGroup, string[]>> = {
  en: {
    high: ['Thank you so much for your kind words!', 'We are really glad you enjoyed your visit to {name}.', 'Your feedback means a lot to our team.', 'We look forward to welcoming you again soon.'],
    low: ['We are sorry to hear about your experience.', 'This is not the standard we aim for at {name}.', 'Please speak to our team directly so we can put it right.', 'Thank you for telling us; it helps us improve.'],
  },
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

/** An example of the style for the settings screen (fixed text, not an AI draft). */
export function sampleReply(group: ReplyGroup, s: GroupSettings, businessName: string): string {
  const lang = s.language === 'same' ? 'en' : s.language;
  return SAMPLES[lang][group]
    .slice(0, COUNT[s.length])
    .map((x) => x.replace('{name}', businessName))
    .join(' ');
}
