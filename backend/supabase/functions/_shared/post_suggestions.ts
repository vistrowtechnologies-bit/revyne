// Weekly post suggestion: topic choice, week maths and the owner-voice brief.
// Pure functions, unit-tested. Nothing here talks to Google or the database.

import { postBody, type PostInput } from "./post_edit.ts";
import { EditError } from "./profile_edit.ts";

export type Topic = {
  topic: string; // short label shown to the owner (also used as the skip key)
  kind: "festival" | "evergreen";
  festival: string | null;
  imageHint: string;
};

// ── Dates (all YYYY-MM-DD strings, Asia/Kolkata) ─────────────────────────────

const IST_OFFSET_MS = 330 * 60_000;
const DAY_MS = 86400_000;

/** Today's calendar date in India as YYYY-MM-DD. */
export function istDate(d: Date): string {
  return new Date(d.getTime() + IST_OFFSET_MS).toISOString().slice(0, 10);
}

function dayNumber(iso: string): number {
  return Math.floor(Date.parse(`${iso}T00:00:00Z`) / DAY_MS);
}

/** Monday of the week containing `d`, as YYYY-MM-DD in Asia/Kolkata. */
export function weekStart(d: Date): string {
  const iso = istDate(d);
  const dow = (new Date(`${iso}T00:00:00Z`).getUTCDay() + 6) % 7; // Monday = 0
  return new Date((dayNumber(iso) - dow) * DAY_MS).toISOString().slice(0, 10);
}

/** ISO-8601 week number of a YYYY-MM-DD date. */
export function isoWeek(iso: string): number {
  const dow = (new Date(`${iso}T00:00:00Z`).getUTCDay() + 6) % 7;
  const thursday = dayNumber(iso) - dow + 3;
  const year = new Date(thursday * DAY_MS).getUTCFullYear();
  const jan4 = dayNumber(`${year}-01-04`);
  const week1Thursday = jan4 - ((new Date(jan4 * DAY_MS).getUTCDay() + 6) % 7) + 3;
  return 1 + Math.round((thursday - week1Thursday) / 7);
}

// ── Festival calendar ────────────────────────────────────────────────────────

export const RELIGIONS = ["hindu", "muslim", "christian", "sikh", "jain", "buddhist"] as const;
export type Religion = typeof RELIGIONS[number];

/** Keeps only known religion keys (the owner's festival_religions column), de-duplicated. */
export function cleanReligions(v: unknown): Religion[] {
  if (!Array.isArray(v)) return [];
  return RELIGIONS.filter((r) => v.includes(r));
}

// A festival with `religions` is a religious occasion: it is only suggested when the owner switched on at
// least one of those religions in Preferences. A festival without `religions` (national or secular days)
// is suggested for everyone, as before.
type Festival = { name: string; religions?: Religion[] };

/** Same date every year. */
const FIXED_FESTIVALS: (Festival & { month: number; day: number })[] = [
  { month: 1, day: 1, name: "New Year" },
  { month: 1, day: 14, name: "Makar Sankranti / Pongal", religions: ["hindu"] },
  { month: 1, day: 26, name: "Republic Day" },
  { month: 2, day: 14, name: "Valentine's Day" },
  { month: 3, day: 8, name: "Women's Day" },
  { month: 8, day: 15, name: "Independence Day" },
  { month: 9, day: 5, name: "Teachers' Day" },
  { month: 10, day: 2, name: "Gandhi Jayanti" },
  { month: 11, day: 14, name: "Children's Day" },
  { month: 12, day: 25, name: "Christmas", religions: ["christian"] },
];

// LUNAR FESTIVALS: these dates move every year. Only dates checked against a published calendar
// (timeanddate.com India, drikpanchang.com) are listed, checked 1 Dec 2026. Dates for years not listed MUST be
// filled in from an official panchang (never guessed). A festival missing here is simply not suggested, and the
// weekly post falls back to an evergreen topic.
// Eid and Muharram depend on moon sighting and can land a day later than listed; the greeting window is
// 10 days, so a one-day shift still greets in the right week. Eid 2027 and Bakrid 2027 are "tentative" at the source.
const LUNAR_FESTIVALS: (Festival & { date: string })[] = [
  { date: "2026-03-04", name: "Holi", religions: ["hindu"] },
  { date: "2026-03-21", name: "Eid ul-Fitr", religions: ["muslim"] },
  { date: "2026-03-31", name: "Mahavir Jayanti", religions: ["jain"] },
  { date: "2026-04-14", name: "Baisakhi", religions: ["sikh", "hindu"] },
  { date: "2026-05-01", name: "Buddha Purnima", religions: ["buddhist"] },
  { date: "2026-05-28", name: "Eid al-Adha", religions: ["muslim"] },
  { date: "2026-08-28", name: "Raksha Bandhan", religions: ["hindu"] },
  { date: "2026-09-14", name: "Ganesh Chaturthi", religions: ["hindu"] },
  { date: "2026-10-20", name: "Dussehra", religions: ["hindu"] },
  { date: "2026-11-08", name: "Diwali", religions: ["hindu", "jain", "sikh"] },
  { date: "2026-11-24", name: "Guru Nanak Jayanti", religions: ["sikh"] },
  { date: "2027-01-15", name: "Guru Gobind Singh Jayanti", religions: ["sikh"] },
  { date: "2027-03-10", name: "Eid ul-Fitr", religions: ["muslim"] },
  { date: "2027-03-22", name: "Holi", religions: ["hindu"] },
  { date: "2027-04-14", name: "Baisakhi", religions: ["sikh", "hindu"] },
  { date: "2027-04-19", name: "Mahavir Jayanti", religions: ["jain"] },
  { date: "2027-05-17", name: "Eid al-Adha", religions: ["muslim"] },
  { date: "2027-05-20", name: "Buddha Purnima", religions: ["buddhist"] },
  { date: "2027-08-17", name: "Raksha Bandhan", religions: ["hindu"] },
  { date: "2027-09-04", name: "Ganesh Chaturthi", religions: ["hindu"] },
  { date: "2027-10-09", name: "Dussehra", religions: ["hindu"] },
  { date: "2027-10-29", name: "Diwali", religions: ["hindu", "jain", "sikh"] },
  { date: "2027-11-14", name: "Guru Nanak Jayanti", religions: ["sikh"] },
];

export const FESTIVAL_LOOKAHEAD_DAYS = 10;

const PAD = (n: number) => String(n).padStart(2, "0");

/** All known festivals for the given years, as {date, name}. */
export function festivalsForYears(years: number[]): { date: string; name: string; religions?: Religion[] }[] {
  const out: { date: string; name: string; religions?: Religion[] }[] = [];
  for (const y of years) {
    for (const f of FIXED_FESTIVALS) out.push({ date: `${y}-${PAD(f.month)}-${PAD(f.day)}`, name: f.name, religions: f.religions });
  }
  for (const f of LUNAR_FESTIVALS) if (years.includes(Number(f.date.slice(0, 4)))) out.push(f);
  return out;
}

/** Monday (YYYY-MM-DD) of the week containing a YYYY-MM-DD date. */
function mondayOf(iso: string): string {
  const dow = (new Date(`${iso}T00:00:00Z`).getUTCDay() + 6) % 7;
  return new Date((dayNumber(iso) - dow) * DAY_MS).toISOString().slice(0, 10);
}

/**
 * The nearest festival that is still ahead (today included) within 10 days AND
 * belongs to today's week. Each festival belongs to exactly one weekly row: the
 * week containing the date three days before it. So Thursday to Sunday festivals
 * are greeted in their own week, and Monday to Wednesday festivals in the week
 * before (some lead time). This stops one festival greeting two weeks running.
 */
export function upcomingFestival(todayIso: string, religions: readonly string[] = []): { date: string; name: string } | null {
  const y = Number(todayIso.slice(0, 4));
  const t = dayNumber(todayIso);
  const thisWeek = mondayOf(todayIso);
  const hits = festivalsForYears([y, y + 1])
    .filter((f) => !f.religions || f.religions.some((r) => religions.includes(r)))
    .filter((f) => dayNumber(f.date) - t >= 0 && dayNumber(f.date) - t <= FESTIVAL_LOOKAHEAD_DAYS)
    .filter((f) => mondayOf(new Date((dayNumber(f.date) - 3) * DAY_MS).toISOString().slice(0, 10)) === thisWeek)
    .sort((a, b) => a.date.localeCompare(b.date));
  return hits[0] ?? null;
}

// ── Evergreen topics ─────────────────────────────────────────────────────────

/** What a business of this category sells, in plain words, for the spotlight topic. */
function offering(category: string | null): string {
  const c = (category ?? "").toLowerCase();
  if (/restaurant|cafe|café|bakery|sweet|food|kitchen|dhaba|catering|juice|tea|coffee/.test(c)) return "dish or menu favourite";
  if (/salon|spa|beauty|barber|parlou?r|makeup|clinic|dental|gym|fitness|yoga/.test(c)) return "service";
  if (/store|shop|mart|boutique|jewel|garment|cloth|furniture|electronics|mobile|hardware/.test(c)) return "product";
  return "product or service";
}

type Evergreen = { topic: string; imageHint: (what: string) => string };

const EVERGREEN: Evergreen[] = [
  { topic: "A helpful tip for our customers", imageHint: () => "A clear photo that goes with the tip, ideally taken at your place." },
  { topic: "Behind the scenes at our place", imageHint: () => "A real photo of your team or a day at work. Natural light works best." },
  { topic: "A question customers often ask", imageHint: () => "A photo of the counter, the entrance or the item the question is about." },
  { topic: "Spotlight on one of our offerings", imageHint: (what) => `A bright close-up of one ${what} you are proud of.` },
  { topic: "Thank you and a nudge to share feedback", imageHint: () => "A friendly photo of your team or your shopfront." },
  { topic: "Meet the people behind the business", imageHint: () => "A warm photo of you or your team at work." },
];

/** The evergreen topics in the order this week would use them (rotated by ISO week). */
export function evergreenOrder(category: string | null, today: Date): string[] {
  const week = isoWeek(istDate(today));
  const start = (week + (category ? hash(category.toLowerCase()) : 0)) % EVERGREEN.length;
  return EVERGREEN.map((_, i) => EVERGREEN[(start + i) % EVERGREEN.length].topic);
}

/**
 * Topics "Another idea" must not show again this week: the one on screen, every
 * evergreen topic already used (they are served in rotation order), and the
 * festival greeting (a festival is only ever the first pick of a week).
 */
export function skipTopicsForAnother(o: { currentTopic: string | null; category: string | null; today: Date; refreshCount: number; religions?: readonly string[] }): string[] {
  const fest = upcomingFestival(istDate(o.today), o.religions);
  return [
    ...(o.currentTopic ? [o.currentTopic] : []),
    ...(fest ? [`${fest.name} greetings`] : []),
    ...evergreenOrder(o.category, o.today).slice(0, o.refreshCount),
  ];
}

function hash(s: string): number {
  let h = 0;
  for (const ch of s) h = (h * 31 + ch.codePointAt(0)!) % 100003;
  return h;
}

/**
 * Picks this week's topic. A festival within the next 10 days gets a greeting
 * (never an invented offer). Otherwise an evergreen topic, rotated by ISO week
 * and business category. Topics listed in skipTopics are passed over. Religious festivals are only
 * considered for the religions the owner switched on (none by default); national days always are.
 */
export function suggestTopic(o: { category: string | null; today: Date; skipTopics?: string[]; religions?: readonly string[] }): Topic {
  const skip = new Set(o.skipTopics ?? []);
  const fest = upcomingFestival(istDate(o.today), o.religions);
  if (fest) {
    const topic = `${fest.name} greetings`;
    if (!skip.has(topic)) {
      return {
        topic,
        kind: "festival",
        festival: fest.name,
        imageHint: `A warm, simple photo of your shopfront or team, or a festive touch for ${fest.name}.`,
      };
    }
  }
  const what = offering(o.category);
  const order = evergreenOrder(o.category, o.today);
  const pick = order.find((t) => !skip.has(t)) ?? order[0];
  const e = EVERGREEN.find((x) => x.topic === pick)!;
  return { topic: e.topic, kind: "evergreen", festival: null, imageHint: e.imageHint(what) };
}

// ── Brief for the existing post writer ───────────────────────────────────────

/** Owner-voice brief handed to buildPostPrompt (type STANDARD). */
export function buildSuggestionBrief(t: Pick<Topic, "topic" | "kind" | "festival">, category: string | null = null): string {
  if (t.kind === "festival") {
    return `Warm ${t.festival} greetings to our customers. Greeting only: no offer, discount, price, opening hours or special event. Thank them for their support.`;
  }
  const what = offering(category);
  const byTopic: Record<string, string> = {
    "A helpful tip for our customers": "Share one simple, general tip related to what we do that helps customers. Keep it generic and true, no specific numbers or claims.",
    "Behind the scenes at our place": "Give customers a friendly peek at a normal day behind the scenes at our place. Do not mention specific products, prices or events.",
    "A question customers often ask": "Answer a common question customers have about our business in a general way, and invite them to ask us anything else. No specific prices, timings or promises.",
    "Spotlight on one of our offerings": `Introduce one ${what} we offer and what makes it a good choice. Keep it general; no prices, discounts or stock claims.`,
    "Thank you and a nudge to share feedback": "Thank customers for their support and say we would love to hear about their experience. Do not ask for a particular star rating or for only positive reviews.",
    "Meet the people behind the business": "Introduce the people behind the business and what we enjoy about serving our customers. Do not invent names or details.",
  };
  return byTopic[t.topic] ?? `Write a friendly post about: ${t.topic}. Keep it general and do not invent facts.`;
}

// ── Google rules for AI text ─────────────────────────────────────────────────

/** Removes hashtags and any emoji after the first; trims. */
export function cleanDraft(text: string): string {
  let seen = 0;
  return text
    .replace(/#\p{L}[\p{L}\p{N}_]*/gu, "")
    .replace(/\p{Extended_Pictographic}️?/gu, (m) => (++seen > 1 ? "" : m))
    .replace(/[ \t]{2,}/g, " ")
    .replace(/ +([.,!?])/g, "$1")
    .trim();
}

/** Extra Google rules beyond postBody (which catches links and phone numbers). Returns a reason or null. */
export function ruleViolation(text: string): string | null {
  if (/#\p{L}/u.test(text)) return "hashtag";
  if ((text.match(/\p{Extended_Pictographic}/gu) ?? []).length > 1) return "emoji";
  if (/\b[A-Z]{4,}\b/.test(text)) return "caps";
  if (/[\w.+-]+@[\w-]+\.[\w.]+/.test(text)) return "email";
  return null;
}

export function toPostInput(summary: string): PostInput {
  return { type: "STANDARD", summary };
}

/**
 * AI text that passes postBody and our Google rules, with one fresh try.
 * `generate` is one OpenAI call; `onAttempt` runs BEFORE each call so every
 * attempt counts toward the daily cap, even when the call fails.
 */
export async function draftWithRetry(generate: () => Promise<string>, onAttempt: () => Promise<void>): Promise<string> {
  for (let attempt = 0; attempt < 2; attempt++) {
    await onAttempt();
    const text = (await generate()).slice(0, 1500).trim();
    try {
      postBody(toPostInput(text), null);
      if (!ruleViolation(text)) return text;
    } catch (e) {
      if (!(e instanceof EditError)) throw e;
    }
    // Hashtags and extra emoji can be stripped safely; anything else gets one fresh try.
    const cleaned = cleanDraft(text);
    try {
      postBody(toPostInput(cleaned), null);
      if (cleaned && !ruleViolation(cleaned)) return cleaned;
    } catch (e) {
      if (!(e instanceof EditError)) throw e;
    }
  }
  throw new EditError("Couldn't prepare a suggestion right now. Please try again later.");
}
