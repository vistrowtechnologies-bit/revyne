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
  // 2029 lunar dates are not in the table: nothing is guessed
  assert.equal(upcomingFestival("2029-10-20", [...RELIGIONS]), null);
  assert.equal(upcomingFestival("2029-03-01", [...RELIGIONS]), null);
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

// Every dated festival, pinned: [name, religions, 2026, 2027, 2028]. "-" means deliberately not listed (not verified in 2 sources).
// Sources and confidence are in the table at the top of post_suggestions.ts (checked 1 Dec 2026).
const PINNED: [string, string[], string, string, string][] = [
  ["Makar Sankranti / Pongal", ["hindu"], "2026-01-14", "2027-01-15", "2028-01-15"],
  ["Holi", ["hindu"], "2026-03-04", "2027-03-22", "2028-03-11"],
  ["Eid ul-Fitr", ["muslim"], "2026-03-21", "2027-03-10", "2028-02-27"],
  ["Mahavir Jayanti", ["jain"], "2026-03-31", "2027-04-19", "2028-04-07"],
  ["Easter", ["christian"], "2026-04-05", "2027-03-28", "2028-04-16"],
  ["Baisakhi", ["sikh", "hindu"], "2026-04-14", "2027-04-14", "2028-04-13"],
  ["Buddha Purnima", ["buddhist"], "2026-05-01", "2027-05-20", "2028-05-08"],
  ["Eid al-Adha", ["muslim"], "2026-05-28", "2027-05-17", "2028-05-06"],
  ["Guru Purnima", ["hindu", "jain", "buddhist"], "2026-07-29", "2027-07-18", "2028-07-06"],
  ["Eid-e-Milad", ["muslim"], "2026-08-26", "2027-08-15", "-"],
  ["Onam", ["hindu"], "2026-08-26", "2027-09-12", "2028-09-01"],
  ["Raksha Bandhan", ["hindu"], "2026-08-28", "2027-08-17", "2028-08-05"],
  ["Janmashtami", ["hindu"], "2026-09-04", "2027-08-25", "2028-08-13"],
  ["Ganesh Chaturthi", ["hindu"], "2026-09-14", "2027-09-04", "2028-08-23"],
  ["Navratri", ["hindu"], "2026-10-11", "2027-09-30", "2028-09-19"],
  ["Dussehra", ["hindu"], "2026-10-20", "2027-10-09", "2028-09-27"],
  ["Diwali", ["hindu", "jain", "sikh"], "2026-11-08", "2027-10-29", "2028-10-17"],
  ["Guru Nanak Jayanti", ["sikh"], "2026-11-24", "2027-11-14", "2028-11-02"],
  ["Guru Gobind Singh Jayanti", ["sikh"], "-", "2027-01-15", "-"],
  // Fixed-date days, same every year
  ["New Year", [], "2026-01-01", "2027-01-01", "2028-01-01"],
  ["Republic Day", [], "2026-01-26", "2027-01-26", "2028-01-26"],
  ["Independence Day", [], "2026-08-15", "2027-08-15", "2028-08-15"],
  ["Gandhi Jayanti", [], "2026-10-02", "2027-10-02", "2028-10-02"],
  ["Christmas", ["christian"], "2026-12-25", "2027-12-25", "2028-12-25"],
];

test("every festival date is pinned to the published calendars (timeanddate.com, drikpanchang.com, officeholidays.com; checked 1 Dec 2026)", () => {
  const all = festivalsForYears([2026, 2027, 2028]);
  const years = ["2026", "2027", "2028"];
  let expected = 0;
  for (const [name, religions, ...dates] of PINNED) {
    dates.forEach((want, i) => {
      const got = all.filter((f) => f.name === name && f.date.startsWith(years[i]));
      if (want === "-") { assert.equal(got.length, 0, `${name} ${years[i]} must stay out until verified`); return; }
      expected++;
      assert.equal(got.length, 1, `${name} ${years[i]}`);
      assert.equal(got[0].date, want, `${name} ${years[i]}`);
      assert.deepEqual(got[0].religions ?? [], religions, `${name} religions`);
    });
  }
  // Nothing in the calendar that is not pinned here (no stray or duplicate entries) apart from the secular days not listed above.
  const secular = ["Valentine's Day", "Women's Day", "Teachers' Day", "Children's Day"];
  assert.equal(all.filter((f) => !secular.includes(f.name)).length, expected);
});

test("Muharram / Ashura and Good Friday are never greeted (days of mourning)", () => {
  const names = festivalsForYears([2026, 2027, 2028]).map((f) => f.name.toLowerCase());
  for (const bad of ["muharram", "ashura", "good friday"]) assert.ok(!names.some((n) => n.includes(bad)), bad);
});

test("religious festivals only show for the matching religions", () => {
  assert.equal(upcomingFestival("2028-08-01", ["hindu"])?.name, "Raksha Bandhan");
  assert.equal(upcomingFestival("2026-08-20", ["muslim"])?.name, "Eid-e-Milad");
  assert.equal(upcomingFestival("2027-03-22", ["muslim"]), null);
  assert.equal(upcomingFestival("2027-03-22", ["christian"])?.name, "Easter");
  assert.equal(upcomingFestival("2027-09-27", ["hindu"])?.name, "Navratri");
  assert.equal(upcomingFestival("2027-07-12", ["buddhist"])?.name, "Guru Purnima");
  assert.equal(upcomingFestival("2027-07-12", ["christian"]), null);
  assert.equal(upcomingFestival("2027-08-18", ["hindu"])?.name, "Janmashtami");
  assert.equal(upcomingFestival("2027-09-07", ["hindu"])?.name, "Onam");
  // The Sankranti / Pongal date moves with the year; other years keep 14 Jan.
  assert.equal(festivalsForYears([2029]).find((f) => f.name.startsWith("Makar"))?.date, "2029-01-14");
});

test("a moon-sighting day of error (+/- 1) is still inside the 10-day greeting window and the same weekly row", () => {
  const moonDependent = new Set(["Eid ul-Fitr", "Eid al-Adha", "Eid-e-Milad"]);
  const shift = (iso: string, n: number) => new Date(Date.parse(`${iso}T00:00:00Z`) + n * 86400_000).toISOString().slice(0, 10);
  let n = 0;
  for (const f of festivalsForYears([2026, 2027, 2028]).filter((x) => moonDependent.has(x.name))) {
    // The Monday this festival's weekly row opens on is the first greeting day; the festival is 3 to 9 days after it.
    const monday = weekStart(at(shift(f.date, -3)));
    const lead = (Date.parse(`${f.date}T00:00:00Z`) - Date.parse(`${monday}T00:00:00Z`)) / 86400_000;
    assert.ok(lead >= 3 && lead <= 9, `${f.name} ${f.date} lead ${lead}`);
    // One day earlier or later than listed: still ahead on that Monday and still within the window.
    assert.ok(lead - 1 >= 1 && lead + 1 <= 10, `${f.name} +/-1 day`);
    n++;
  }
  assert.equal(n, 8);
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
  // Walk every day of 2026 to 2028: no festival name appears in two different weeks of the same year.
  const weeksByFestival = new Map<string, Set<string>>();
  for (let d = Date.parse("2026-01-01T00:00:00Z"); d < Date.parse("2029-01-01T00:00:00Z"); d += 86400_000) {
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

// ── Collisions: two festivals in one weekly row ──────────────────────────────────────────────────────────────
// The owner's chosen religion beats a secular day, and the loser moves to the week before if that is free.
const DAY_MS_T = 86400_000;
const isoOf = (n: number) => new Date(n * DAY_MS_T).toISOString().slice(0, 10);
const numOf = (s: string) => Math.floor(Date.parse(`${s}T00:00:00Z`) / DAY_MS_T);
function neverGreeted(religions: string[]): string[] {
  const missed: string[] = [];
  for (const f of festivalsForYears([2026, 2027, 2028]).filter((x) => !x.religions || x.religions.some((r) => religions.includes(r)))) {
    let seen = false;
    for (let d = numOf(f.date) - 10; d <= numOf(f.date) && !seen; d++) seen = upcomingFestival(isoOf(d), religions)?.name === f.name;
    if (!seen) missed.push(`${f.date} ${f.name}`);
  }
  return missed;
}

test("a chosen religion's festival beats a secular day in the same week", () => {
  // 2027: Women's Day (Mar 8) and Eid ul-Fitr (Mar 10) share a row.
  assert.equal(upcomingFestival("2027-03-03", ["muslim"])?.name, "Eid ul-Fitr");
  // Owners without the religion still get the secular day.
  assert.equal(upcomingFestival("2027-03-03", [])?.name, "Women's Day");
  // 2027: Ganesh Chaturthi (Sep 4) beats Teachers' Day (Sep 5) for Hindu owners.
  assert.equal(upcomingFestival("2027-09-01", ["hindu"])?.name, "Ganesh Chaturthi");
});

test("a festival that loses its week is greeted in the week before when that is free", () => {
  // Women's Day moves to the week of Feb 22 (only the days still within 10 days of Mar 8).
  assert.equal(upcomingFestival("2027-02-26", ["muslim"])?.name, "Women's Day");
  assert.equal(upcomingFestival("2027-02-24", ["muslim"]), null);
  // Independence Day (Aug 15 2027) moves ahead of Raksha Bandhan (Aug 17) for Hindu owners.
  assert.equal(upcomingFestival("2027-08-10", ["hindu"])?.name, "Raksha Bandhan");
  assert.equal(upcomingFestival("2027-08-07", ["hindu"])?.name, "Independence Day");
});

test("with no religion or one religion on, every festival is greeted at least once (2026 to 2028)", () => {
  assert.deepEqual(neverGreeted([]), []);
  for (const r of RELIGIONS) {
    if (r !== "hindu") assert.deepEqual(neverGreeted([r]), [], r);
  }
});

test("known gaps when many festivals crowd one week (pinned so a change is noticed)", () => {
  assert.deepEqual(neverGreeted(["hindu"]), ["2026-09-05 Teachers' Day", "2028-08-15 Independence Day"]);
  assert.deepEqual(
    neverGreeted([...RELIGIONS]).sort(),
    ["2026-08-26 Onam", "2026-09-05 Teachers' Day", "2027-08-15 Independence Day", "2028-04-16 Easter", "2028-08-15 Independence Day"],
  );
});
