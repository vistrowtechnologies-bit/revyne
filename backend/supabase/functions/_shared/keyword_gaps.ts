// Which of the business's real top Google search keywords are missing from its
// Google description and from its recent posts. Pure functions, unit-tested.
//
// Input is only what Google actually reports (see insights.ts `keywords`): a
// keyword plus either an exact count or a "fewer than N" threshold. We never
// invent volumes, ranks or competitor numbers; "gap" only means the words are
// not written in the description or recent posts. It says nothing about ranking.
//
// Normalisation (documented so the behaviour is predictable):
//  - Unicode NFC, lower-cased. Combining marks are KEPT, so Devanagari and other
//    Indic scripts are not damaged.
//  - Text is split into tokens on anything that is not a letter, digit or combining
//    mark (punctuation, hyphens, slashes and apostrophes all separate tokens).
//  - Each token gets a conservative singular form: "ies" -> "y" (bakeries -> bakery),
//    "ches/shes/xes/sses/zes" -> drop "es", otherwise a trailing "s" is dropped unless
//    the word ends in "ss", "us" or "is" or has 3 letters or fewer (so "gas", "spa", "bus"
//    stay as they are). Non-Latin tokens are left alone.
//  - A keyword is "in" a text when its tokens appear as a contiguous run of whole
//    tokens (word boundary: "cake" does not match "pancake"; "salon" does not match
//    "salons" only by accident, since plurals are folded).
//  - "partial" means every word of the keyword appears somewhere in the text but not
//    together. Partial is reported, but still counts as a gap for that text.

import type { Keyword } from "./insights.ts";

export type KeywordGap = {
  keyword: string;
  count: number | null; // exact count from Google, when Google gave one
  below: number | null; // "fewer than N" from Google, when it hid a small count
  inDescription: boolean;
  inPosts: boolean;
  partialDescription: boolean; // words present but not as the phrase
  partialPosts: boolean;
  missing: "both" | "description" | "posts" | "none";
  reason: string;
};

export type GapResult = {
  gaps: KeywordGap[]; // ranked, most useful first
  covered: KeywordGap[]; // already in the description and in a recent post
  skippedBrand: string[]; // searches that are just the business name
  descriptionEmpty: boolean;
  postsChecked: number;
};

const LETTERS = /[^\p{L}\p{N}\p{M}]+/u;

export function singular(w: string): string {
  if (!/^[a-z]+$/.test(w) || w.length <= 3) return w;
  if (w.endsWith("ies") && w.length > 4) return w.slice(0, -3) + "y";
  if (/(ches|shes|xes|sses|zes)$/.test(w)) return w.slice(0, -2);
  if (w.endsWith("s") && !/(ss|us|is)$/.test(w)) return w.slice(0, -1);
  return w;
}

export function tokens(text: string): string[] {
  return text.normalize("NFC").toLowerCase().split(LETTERS).filter(Boolean).map(singular);
}

/** True when `phrase` tokens appear as a contiguous run in `hay` tokens. */
function hasPhrase(hay: string[], phrase: string[]): boolean {
  if (!phrase.length) return false;
  for (let i = 0; i + phrase.length <= hay.length; i++) {
    if (phrase.every((p, j) => hay[i + j] === p)) return true;
  }
  return false;
}

function hasAllWords(hay: string[], phrase: string[]): boolean {
  if (phrase.length < 2) return false; // a single word is either there or not
  const set = new Set(hay);
  return phrase.every((p) => set.has(p));
}

function reasonFor(k: Keyword, missing: KeywordGap["missing"], partialD: boolean, postsChecked: number): string {
  const seen = k.count != null
    ? `Google reports ${k.count} searches for this`
    : k.below != null
    ? `Google shows fewer than ${k.below} searches for this`
    : "People searched for this";
  const where = missing === "both"
    ? "but neither your description nor your recent posts use it"
    : missing === "description"
    ? "but your description does not use it"
    : "but none of your recent posts use it";
  const hint = partialD && missing !== "posts" ? " (the words appear separately, not as this phrase)" : "";
  const noPosts = postsChecked === 0 && missing !== "description" ? " You have no recent posts to check." : "";
  return `${seen} ${where}${hint}.${noPosts}`;
}

/**
 * keywords: Google's top search terms (already ranked by Google's own counts).
 * description: the profile "From the business" text. posts: text of recent posts.
 * brandName: searches that are just the business name are skipped (they find you anyway).
 */
export function keywordGaps(
  kws: Keyword[],
  description: string,
  posts: string[],
  brandName = "",
  maxGaps = 10,
): GapResult {
  const desc = tokens(description);
  const postTokens = posts.map(tokens);
  const allPosts = postTokens.flat();
  const brand = tokens(brandName);
  const skippedBrand: string[] = [];
  const gaps: KeywordGap[] = [];
  const covered: KeywordGap[] = [];
  const seen = new Set<string>();

  for (const k of kws) {
    const kt = tokens(k.keyword);
    if (!kt.length) continue;
    const id = kt.join(" ");
    if (seen.has(id)) continue;
    seen.add(id);
    if (brand.length && kt.length <= brand.length + 2 && hasPhrase(kt, brand)) {
      skippedBrand.push(k.keyword);
      continue;
    }
    const inDescription = hasPhrase(desc, kt);
    // "In posts" means one post carries the whole phrase (not stitched across posts).
    const inPosts = postTokens.some((p) => hasPhrase(p, kt));
    const partialDescription = !inDescription && hasAllWords(desc, kt);
    const partialPosts = !inPosts && hasAllWords(allPosts, kt);
    const missing = !inDescription && !inPosts ? "both" : !inDescription ? "description" : !inPosts ? "posts" : "none";
    const g: KeywordGap = {
      keyword: k.keyword,
      count: k.count,
      below: k.below,
      inDescription,
      inPosts,
      partialDescription,
      partialPosts,
      missing,
      reason: missing === "none" ? "Already in your description and a recent post." : reasonFor(k, missing, partialDescription, posts.length),
    };
    (missing === "none" ? covered : gaps).push(g);
  }

  // Missing from both first, then description, then posts; within a group, Google's
  // exact counts first (high to low), then hidden small counts (smaller threshold last).
  const rank = { both: 0, description: 1, posts: 2, none: 3 } as const;
  gaps.sort((a, b) =>
    rank[a.missing] - rank[b.missing] ||
    (b.count ?? -1) - (a.count ?? -1) ||
    (b.below ?? 0) - (a.below ?? 0)
  );

  return {
    gaps: gaps.slice(0, maxGaps),
    covered,
    skippedBrand,
    descriptionEmpty: desc.length === 0,
    postsChecked: posts.length,
  };
}
