// Run: node --experimental-strip-types --test reply_prompt.test.ts   (or: deno test)
import { test } from "node:test";
import assert from "node:assert/strict";
import { buildReplyPrompt, firstName, originalText, replyFits } from "./reply_prompt.ts";

const base = { businessName: "Sharma Sweets", category: "Sweet shop", tone: "friendly", reviewer: "Priya Sharma", rating: 5, comment: "Fresh kaju katli" };

test("passes rating, mood and review text to the model", () => {
  const { input } = buildReplyPrompt(base);
  assert.match(input, /Rating: 5\/5 \(positive\)/);
  assert.match(input, /"Fresh kaju katli"/);
});

test("uses only the first name, and none for anonymous or odd names", () => {
  assert.match(buildReplyPrompt(base).instructions, /first name: Priya\./);
  assert.equal(firstName(null), null);
  assert.equal(firstName("A Google User"), null);
  assert.equal(firstName("Google User"), null);
  assert.equal(firstName("9876543210"), null);
  assert.equal(firstName("राहुल वर्मा"), "राहुल");
  assert.match(buildReplyPrompt({ ...base, reviewer: null }).instructions, /Do not use a name/);
});

test("forbids invented offers, contact details and asking for rating changes", () => {
  const { instructions } = buildReplyPrompt(base);
  assert.match(instructions, /Never promise discounts, refunds/);
  assert.match(instructions, /never invent phone numbers/);
  assert.match(instructions, /Never ask the reviewer to change/);
  assert.match(instructions, /never ask anyone for 5 stars/);
});

test("negative reviews get an apology and an invitation to talk", () => {
  const { input, instructions } = buildReplyPrompt({ ...base, rating: 2, comment: "Rude staff" });
  assert.match(input, /2\/5 \(negative\)/);
  assert.match(instructions, /apologise sincerely/);
});

test("replies to the original text of a Google-translated review", () => {
  const comment = "(Translated by Google) Very tasty\n\n(Original)\nबहुत स्वादिष्ट";
  assert.equal(originalText(comment), "बहुत स्वादिष्ट");
  assert.match(buildReplyPrompt({ ...base, comment }).input, /"बहुत स्वादिष्ट"/);
  assert.equal(originalText("(Translated by Google) Nice"), "Nice");
});

test("rating-only reviews are marked as having no text", () => {
  assert.match(buildReplyPrompt({ ...base, comment: "" }).input, /none \(rating only\)/);
});

test("reply length is checked in bytes, as Google does", () => {
  assert.equal(replyFits("a".repeat(4096)), true);
  assert.equal(replyFits("अ".repeat(1400)), false); // 3 bytes each
});

// ── Per-rating reply settings (27 Nov 2026) ──────────────────────────────────
import { groupSettings, ratingGroup } from "./reply_prompt.ts";

test("rating groups: 1-2 stars low, 3-5 stars and unrated high", () => {
  assert.deepEqual([0, 1, 2, 3, 4, 5].map(ratingGroup), ["high", "low", "low", "high", "high", "high"]);
});

test("no settings keeps the previous length and language rules exactly", () => {
  const { instructions } = buildReplyPrompt(base);
  assert.match(instructions, /Write 1 to 3 short sentences; at most 4 for a detailed negative review\./);
  assert.match(instructions, /Reply in the same language and script as the review\. If the review has no text, reply in English\./);
  assert.equal(buildReplyPrompt({ ...base, settings: {} }).instructions, instructions);
  assert.equal(buildReplyPrompt({ ...base, settings: { high: { length: "auto", language: "same" } } }).instructions, instructions);
});

test("high group settings apply to 3-5 stars only", () => {
  const settings = { high: { length: "ultra_short" as const, language: "hinglish" as const } };
  const five = buildReplyPrompt({ ...base, rating: 5, settings }).instructions;
  assert.match(five, /Write exactly 1 short sentence\./);
  assert.match(five, /Reply in Hinglish/);
  assert.doesNotMatch(five, /same language and script/);
  const two = buildReplyPrompt({ ...base, rating: 2, settings }).instructions;
  assert.match(two, /Write 1 to 3 short sentences; at most 4/);
  assert.match(two, /same language and script/);
});

test("low group settings apply to 1-2 stars and keep the negative-review safeguards", () => {
  const settings = { low: { length: "long" as const, language: "hi" as const } };
  const one = buildReplyPrompt({ ...base, rating: 1, comment: "Rude staff", settings }).instructions;
  assert.match(one, /Write 3 to 5 sentences\./);
  assert.match(one, /Reply in Hindi, written in Devanagari script\./);
  assert.match(one, /apologise sincerely/);
  assert.match(one, /Never ask the reviewer to change, update, raise or remove their rating/);
  assert.match(one, /Never promise discounts, refunds/);
});

test("unknown or malformed values fall back to the previous behaviour", () => {
  assert.deepEqual(groupSettings({ high: { length: "huge" as never, language: "fr" as never } }, 5), { length: "auto", language: "same" });
  assert.deepEqual(groupSettings(null, 1), { length: "auto", language: "same" });
  assert.deepEqual(groupSettings({ low: { length: "medium" } }, 2), { length: "medium", language: "same" });
});

test("the ten added Indian languages are accepted and each draft names its language and script", () => {
  const expected: Record<string, RegExp> = {
    mr: /Marathi.*Devanagari/, gu: /Gujarati.*Gujarati script/, ta: /Tamil.*Tamil script/, te: /Telugu.*Telugu script/, kn: /Kannada.*Kannada script/,
    ml: /Malayalam.*Malayalam script/, bn: /Bengali.*Bengali script/, pa: /Punjabi.*Gurmukhi/, or: /Odia.*Odia script/, ur: /Urdu.*Nastaliq/,
  };
  for (const [code, re] of Object.entries(expected)) {
    assert.deepEqual(groupSettings({ high: { language: code as never } }, 5), { length: "auto", language: code });
    const p = buildReplyPrompt({ ...base, rating: 5, comment: "Great", settings: { high: { language: code as never } } }).instructions;
    assert.match(p, re, code);
  }
  // a language that is still not offered falls back to the review's language
  assert.deepEqual(groupSettings({ high: { language: "fr" as never } }, 5), { length: "auto", language: "same" });
});
