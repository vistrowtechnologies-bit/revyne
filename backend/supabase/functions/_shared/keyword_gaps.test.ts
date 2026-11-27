// Run: node --experimental-strip-types --test keyword_gaps.test.ts   (or: deno test)
import { test } from "node:test";
import assert from "node:assert/strict";
import { keywordGaps, singular, tokens } from "./keyword_gaps.ts";

const kw = (keyword: string, count: number | null = null, below: number | null = null) => ({ keyword, count, below });

test("singular is conservative", () => {
  assert.equal(singular("bakeries"), "bakery");
  assert.equal(singular("cakes"), "cake");
  assert.equal(singular("boxes"), "box");
  assert.equal(singular("glass"), "glass");
  assert.equal(singular("bus"), "bus");
  assert.equal(singular("gas"), "gas");
  assert.equal(singular("this"), "this");
});

test("tokens: case, punctuation, hyphen, apostrophe, Devanagari kept intact", () => {
  assert.deepEqual(tokens("Best Cake-Shop, in Pune!"), ["best", "cake", "shop", "in", "pune"]);
  assert.deepEqual(tokens("Ravi's"), ["ravi", "s"]);
  assert.deepEqual(tokens("केक की दुकान"), ["केक", "की", "दुकान"]);
});

test("matches regardless of case, punctuation and plural", () => {
  const r = keywordGaps([kw("birthday cake", 40)], "We bake BIRTHDAY-cakes daily.", ["Birthday cake offer!"]);
  assert.equal(r.gaps.length, 0);
  assert.equal(r.covered.length, 1);
});

test("word boundary: cake does not match pancake", () => {
  const r = keywordGaps([kw("cake", 5)], "Fresh pancakes", []);
  assert.equal(r.gaps[0].missing, "both");
});

test("partial words are flagged but still a gap", () => {
  const r = keywordGaps([kw("cake shop", 9)], "A shop that sells a cake.", ["cake shop sale"]);
  assert.equal(r.gaps[0].missing, "description");
  assert.equal(r.gaps[0].partialDescription, true);
  assert.match(r.gaps[0].reason, /separately/);
});

test("phrase must sit inside one post, not across posts", () => {
  const r = keywordGaps([kw("cake shop")], "cake shop", ["our cake", "a shop"]);
  assert.equal(r.gaps[0].missing, "posts");
  assert.equal(r.gaps[0].partialPosts, true);
});

test("ranking: both missing first, then by exact count, hidden counts last", () => {
  const r = keywordGaps(
    [kw("a1", null, 15), kw("b1", 10), kw("c1", 50), kw("d1", 99)],
    "d1",
    [],
  );
  assert.deepEqual(r.gaps.map((g) => g.keyword), ["c1", "b1", "a1", "d1"]);
  assert.equal(r.gaps[3].missing, "posts");
});

test("reasons use only Google's own numbers", () => {
  const r = keywordGaps([kw("sweets", 12), kw("mithai", null, 15), kw("khoya")], "", []);
  const by = Object.fromEntries(r.gaps.map((g) => [g.keyword, g.reason]));
  assert.match(by.sweets, /reports 12 searches/);
  assert.match(by.mithai, /fewer than 15/);
  assert.match(by.khoya, /People searched/);
  assert.equal(r.descriptionEmpty, true);
  assert.match(by.sweets, /no recent posts/);
});

test("brand searches are skipped, duplicates collapsed, limit respected", () => {
  const r = keywordGaps([kw("Ravi Bakery", 80), kw("ravi bakeries", 3), kw("x1"), kw("x2"), kw("x3")], "", [], "Ravi Bakery", 2);
  assert.deepEqual(r.skippedBrand, ["Ravi Bakery"]); // the plural duplicate collapses into it
  assert.equal(r.gaps.length, 2);
});

test("empty keyword list and blank keywords", () => {
  assert.deepEqual(keywordGaps([], "x", []).gaps, []);
  assert.equal(keywordGaps([kw("!!!")], "x", []).gaps.length, 0);
});
