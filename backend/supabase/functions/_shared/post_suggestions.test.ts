// Run: node --experimental-strip-types --test post_suggestions.test.ts   (or: deno test)
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  buildSuggestionBrief, cleanDraft, cleanReligions, RELIGIONS, draftWithRetry, evergreenOrder, isoWeek, ruleViolation, skipTopicsForAnother, suggestTopic,
  upcomingFestival, weekStart, festivalsForYears,
} from "./post_suggestions.ts";
import { buildPostPrompt } from "./post_edit.ts";

const at = (iso: string) => new Date(`${iso}T06:00:00Z`);

test("weekStart is the Monday in India time", () => {
  assert.equal(weekStart(at("2026-11-26")), "2026-11-23"); // Thursday
  assert.equal(weekStart(at("2026-11-23")), "2026-11-23"); // Monday
  assert.equal(weekStart(at("2026-11-29")), "2026-11-23"); // Sunday
  // Sunday 20:00 UTC is already Monday 01:30 in India
  assert.equal(weekStart(new Date("2026-11-29T20:00:00Z")), "2026-11-30");
  assert.equal(weekStart(at("2027-01-01")), "2026-12-28"); // across the year end
});

test("isoWeek", () => {
  assert.equal(isoWeek("2026-01-01"), 1);
  assert.equal(isoWeek("2026-12-31"), 53);
  assert.equal(isoWeek("2027-01-03"), 53);
  assert.equal(isoWeek("2027-01-04"), 1);
});

test("festival within 10 days is greeted", () => {
  const t = suggestTopic({ category: "Bakery", today: at("2026-08-10") }); // Independence Day in 5 days
  assert.equal(t.kind, "festival");
  assert.equal(t.festival, "Independence Day");
  assert.equal(upcomingFestival("2026-08-05"), null); // 10 days ahead, but it belongs to next week's row
  assert.equal(upcomingFestival("2026-08-09")?.name, undefined); // Sunday before: still last week
  assert.equal(upcomingFestival("2026-08-10")?.name, "Independence Day");
  assert.equal(upcomingFestival("2026-08-15")?.name, "Independence Day"); // on the day
  assert.equal(upcomingFestival("2026-08-16"), null);
});

test("look-ahead crosses the year end", () => {
  assert.equal(upcomingFestival("2026-12-24", ["christian"])?.name, "Christmas");
  assert.equal(upcomingFestival("2026-12-28")?.name, "New Year");
});

test("lunar festivals only where listed", () => {
  assert.equal(upcomingFestival("2026-11-02", ["hindu"])?.name, "Diwali");
  assert.equal(upcomingFestival("2026-02-25", ["hindu"])?.name, "Holi");
  // 2028 lunar dates are not in the table: nothing is guessed
  assert.equal(upcomingFestival("2028-10-20", [...RELIGIONS]), null);
});

test("religious festivals follow the owner's choice; national days do not", () => {
  // Nothing switched on: no religious festival at all, national days unchanged.
  assert.equal(upcomingFestival("2026-11-02"), null);
  assert.equal(upcomingFestival("2026-12-24"), null);
  assert.equal(upcomingFestival("2026-08-10")?.name, "Independence Day");
  const t = suggestTopic({ category: "Bakery", today: at("2026-11-02") });
  assert.equal(t.kind, "evergreen");
  // Only the chosen religions
  assert.equal(upcomingFestival("2026-11-02", ["muslim"]), null);
  assert.equal(upcomingFestival("2026-11-02", ["jain"])?.name, "Diwali");
  assert.equal(upcomingFestival("2026-11-02", ["sikh"])?.name, "Diwali");
  assert.equal(upcomingFestival("2026-03-16", ["muslim"])?.name, "Eid ul-Fitr");
  assert.equal(upcomingFestival("2026-03-16", ["hindu"]), null);
  assert.equal(upcomingFestival("2026-11-20", ["sikh"])?.name, "Guru Nanak Jayanti");
  assert.equal(upcomingFestival("2026-03-26", ["jain"])?.name, "Mahavir Jayanti");
  assert.equal(upcomingFestival("2026-04-27", ["buddhist"])?.name, "Buddha Purnima");
  const on = suggestTopic({ category: "Bakery", today: at("2026-11-02"), religions: ["hindu"] });
  assert.equal(on.festival, "Diwali");
  assert.equal(on.topic, "Diwali greetings");
  const skip = skipTopicsForAnother({ currentTopic: on.topic, category: "Bakery", today: at("2026-11-02"), refreshCount: 0, religions: ["hindu"] });
  assert.ok(skip.includes("Diwali greetings"));
});

test("lunar dates match the published calendars (timeanddate.com India, drikpanchang.com; checked 1 Dec 2026)", () => {
  const dates = new Map(festivalsForYears([2026, 2027]).map((f) => [`${f.name} ${f.date.slice(0, 4)}`, f.date]));
  const want: Record<string, string> = {
    "Holi 2026": "2026-03-04", "Raksha Bandhan 2026": "2026-08-28", "Ganesh Chaturthi 2026": "2026-09-14",
    "Dussehra 2026": "2026-10-20", "Diwali 2026": "2026-11-08", "Guru Nanak Jayanti 2026": "2026-11-24",
    "Mahavir Jayanti 2026": "2026-03-31", "Buddha Purnima 2026": "2026-05-01", "Christmas 2026": "2026-12-25",
    "Holi 2027": "2027-03-22", "Diwali 2027": "2027-10-29", "Dussehra 2027": "2027-10-09",
    "Raksha Bandhan 2027": "2027-08-17", "Ganesh Chaturthi 2027": "2027-09-04", "Guru Nanak Jayanti 2027": "2027-11-14",
    "Mahavir Jayanti 2027": "2027-04-19", "Buddha Purnima 2027": "2027-05-20",
  };
  for (const [k, d] of Object.entries(want)) assert.equal(dates.get(k), d, k);
});

test("cleanReligions keeps only known keys", () => {
  assert.deepEqual(cleanReligions(["jain", "bogus", "hindu", "hindu"]), ["hindu", "jain"]);
  assert.deepEqual(cleanReligions(null), []);
  assert.deepEqual(cleanReligions("hindu"), []);
});

test("no festival: evergreen, rotating by ISO week", () => {
  const a = suggestTopic({ category: "Salon", today: at("2026-06-03") });
  const b = suggestTopic({ category: "Salon", today: at("2026-06-10") });
  assert.equal(a.kind, "evergreen");
  assert.equal(a.festival, null);
  assert.notEqual(a.topic, b.topic);
  assert.equal(a.topic, suggestTopic({ category: "Salon", today: at("2026-06-05") }).topic); // same week
});

test("skipTopics are passed over, including a festival", () => {
  const today = at("2026-08-10");
  const f = suggestTopic({ category: null, today });
  const e = suggestTopic({ category: null, today, skipTopics: [f.topic] });
  assert.equal(e.kind, "evergreen");
  const e2 = suggestTopic({ category: null, today, skipTopics: [f.topic, e.topic] });
  assert.notEqual(e2.topic, e.topic);
  const order = evergreenOrder(null, today);
  assert.equal(new Set(order).size, order.length);
  assert.equal(e.topic, order[0]);
});

test("brief: festival is a greeting without offers; feeds buildPostPrompt as STANDARD", () => {
  const t = suggestTopic({ category: "Bakery", today: at("2026-11-02"), religions: ["hindu"] });
  assert.equal(t.festival, "Diwali");
  const brief = buildSuggestionBrief(t, "Bakery");
  assert.match(brief, /Diwali/);
  assert.match(brief, /no offer, discount/);
  const { instructions, input } = buildPostPrompt({ businessName: "Sweet Spot", category: "Bakery", city: null, type: "STANDARD", brief });
  assert.match(instructions, /an update/);
  assert.match(input, /Diwali/);
});

test("review-nudge brief never asks for 5 stars", () => {
  const brief = buildSuggestionBrief({ topic: "Thank you and a nudge to share feedback", kind: "evergreen", festival: null });
  assert.match(brief, /Do not ask for a particular star rating/);
});

test("cleanDraft and ruleViolation", () => {
  assert.equal(cleanDraft("Hello #sale friends 😀 and 🎉"), "Hello friends 😀 and");
  assert.equal(ruleViolation("Hello #sale"), "hashtag");
  assert.equal(ruleViolation("Hi 😀🎉"), "emoji");
  assert.equal(ruleViolation("Visit us for a GREAT day"), "caps");
  assert.equal(ruleViolation("mail us a@b.com"), "email");
  assert.equal(ruleViolation("We wish you a happy Diwali 🪔"), null);
});

// ── Regression tests for the fix pass ────────────────────────────────────────

/** Walks the real "Another idea" loop the way gbp-suggestions/index.ts does. */
function weekOfIdeas(category: string | null, today: Date, presses: number): string[] {
  const religions = [...RELIGIONS];
  let row = suggestTopic({ category, today, religions });
  let refreshCount = 0;
  const seen = [row.topic];
  for (let i = 0; i < presses; i++) {
    const skip = skipTopicsForAnother({ currentTopic: row.topic, category, today, refreshCount, religions });
    row = suggestTopic({ category, today, skipTopics: skip, religions });
    refreshCount++;
    seen.push(row.topic);
  }
  return seen;
}

test("another idea never repeats a topic within a week, festival week included", () => {
  for (const cat of ["Bakery", "Salon", null]) {
    for (const day of ["2026-12-18", "2026-12-21", "2026-08-10", "2026-06-03", "2026-11-02"]) {
      const seen = weekOfIdeas(cat, at(day), 3);
      assert.equal(new Set(seen).size, seen.length, `${cat} ${day}: ${seen.join(" | ")}`);
    }
  }
  const xmas = weekOfIdeas("Bakery", at("2026-12-21"), 3); // Christmas (Fri 12-25) is greeted in the week of 12-21
  assert.equal(xmas[0], "Christmas greetings");
  assert.equal(xmas.filter((t) => t === "Christmas greetings").length, 1);
});

test("a festival greets in exactly one weekly row", () => {
  const names = (open: string) => upcomingFestival(open)?.name ?? null;
  // Independence Day (Sat 2026-08-15): only the week of 08-10 greets.
  assert.equal(names("2026-08-05"), null);
  assert.equal(names("2026-08-10"), "Independence Day");
  assert.equal(names("2026-08-14"), "Independence Day");
  // Walk every day of 2026 and 2027: no festival name appears in two different weeks of the same year.
  const weeksByFestival = new Map<string, Set<string>>();
  for (let d = Date.parse("2026-01-01T00:00:00Z"); d < Date.parse("2028-01-01T00:00:00Z"); d += 86400_000) {
    const iso = new Date(d).toISOString().slice(0, 10);
    const f = upcomingFestival(iso, [...RELIGIONS]);
    if (!f) continue;
    const key = `${f.name} ${f.date}`;
    (weeksByFestival.get(key) ?? weeksByFestival.set(key, new Set()).get(key)!).add(weekStart(at(iso)));
  }
  for (const [k, weeks] of weeksByFestival) assert.equal(weeks.size, 1, `${k} greeted in ${[...weeks].join(", ")}`);
  assert.ok(weeksByFestival.size >= 15); // the rule does not silently drop every festival
});

test("every generation attempt is counted, including failed ones", async () => {
  // OpenAI throws on the first call: the attempt is still recorded.
  let counted = 0;
  await assert.rejects(
    draftWithRetry(() => Promise.reject(new Error("openai down")), async () => { counted++; }),
    /openai down/,
  );
  assert.equal(counted, 1);
  // Two unusable drafts (hashtag-only text cannot be cleaned into a post): two calls, two records, then a friendly error.
  counted = 0;
  let calls = 0;
  await assert.rejects(
    draftWithRetry(async () => { calls++; return "#sale"; }, async () => { counted++; }),
    /Couldn't prepare a suggestion/,
  );
  assert.equal(calls, 2);
  assert.equal(counted, 2);
  // A good first draft costs and counts one.
  counted = 0;
  assert.equal(await draftWithRetry(async () => "  Happy Diwali from all of us!  ", async () => { counted++; }), "Happy Diwali from all of us!");
  assert.equal(counted, 1);
});

test("every image hint is a full sentence the screens can show after 'Photo idea:'", () => {
  const hints = new Set<string>();
  const cats = [null, "Restaurant", "Salon", "Mobile store", "Plumber"];
  for (const category of cats) {
    for (const day of ["2026-06-03", "2026-08-10", "2026-12-21"]) {
      const skip: string[] = [];
      for (let i = 0; i < 8; i++) {
        const t = suggestTopic({ category, today: at(day), skipTopics: skip });
        hints.add(t.imageHint);
        skip.push(t.topic);
      }
    }
  }
  assert.ok(hints.size >= 7, [...hints].join(" | ")); // 6 evergreen (some category-specific) + festival
  for (const h of hints) {
    assert.match(h, /^[A-Z]/, h);
    assert.match(h, /[.]$/, h);
    assert.doesNotMatch(h, /^add /i, h);
  }
});
