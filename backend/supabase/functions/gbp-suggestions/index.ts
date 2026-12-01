// ─────────────────────────────────────────────────────────────────────────────
// gbp-suggestions — one suggested Google post per week for the owner's linked
// business (signed-in owners only). Generated lazily the first time the owner
// asks that week. Approve-first: nothing here is ever sent to Google; the owner
// reviews the draft and posts it through the normal post flow (gbp-content).
//
// Actions (POST JSON):
//   current                 this week's suggestion (generated if none yet)
//   another { id }          swap topic + text (max 3 per week)
//   dismiss { id }
//   used    { id }
//
// Responses: 200 { status: "ok", suggestion | null } or
//            { status: "not_linked" | "invalid" | "limit", message? }.
// suggestion = { id, weekStart, topic, kind, festival, summary, imageHint, status }
// ─────────────────────────────────────────────────────────────────────────────

import { db, getUserId, json, str, serveOwner } from "../_shared/http.ts";
import { AiUnavailable, generateText } from "../_shared/openai.ts";
import { buildPostPrompt } from "../_shared/post_edit.ts";
import {
  buildSuggestionBrief, cleanReligions, draftWithRetry, skipTopicsForAnother, suggestTopic, weekStart,
} from "../_shared/post_suggestions.ts";
import { EditError } from "../_shared/profile_edit.ts";

const GENERATIONS_PER_DAY = 6;
const REFRESHES_PER_WEEK = 3;

type LinkedBusiness = { id: string; name: string; category: string | null; city: string | null; religions: string[] };

type Row = {
  id: string; business_id: string; week_start: string; topic: string | null; kind: string | null; festival: string | null;
  summary: string | null; image_hint: string | null; status: string; refresh_count: number;
};

async function linkedBusiness(userId: string): Promise<LinkedBusiness | null> {
  // festival_religions comes from a newer migration: until it is applied, ask without it (no religion = no religious festival).
  let res = await db(`businesses?owner_id=eq.${userId}&gbp_location=not.is.null&select=id,name,category,city,festival_religions&limit=1`);
  if (!res.ok) res = await db(`businesses?owner_id=eq.${userId}&gbp_location=not.is.null&select=id,name,category,city&limit=1`);
  const rows = res.ok ? await res.json() as (Omit<LinkedBusiness, "religions"> & { festival_religions?: unknown })[] : [];
  const r = rows[0];
  return r ? { id: r.id, name: r.name, category: r.category, city: r.city, religions: cleanReligions(r.festival_religions) } : null;
}

async function countToday(businessId: string, kind: string): Promise<number> {
  const since = new Date(Date.now() - 86400_000).toISOString();
  const res = await db(`owner_actions?business_id=eq.${businessId}&kind=eq.${kind}&created_at=gte.${since}&select=id`, {
    method: "HEAD",
    headers: { Prefer: "count=exact" },
  });
  return res.ok ? Number(res.headers.get("content-range")?.split("/")[1] ?? 999) : 999;
}

async function record(businessId: string, kind: string, detail: string | null = null) {
  await db("owner_actions", { method: "POST", body: JSON.stringify({ business_id: businessId, kind, detail }) });
}

function shape(r: Row) {
  return {
    id: r.id,
    weekStart: r.week_start,
    topic: r.topic,
    kind: r.kind,
    festival: r.festival,
    summary: r.summary,
    imageHint: r.image_hint,
    status: r.status,
  };
}

const ok = (r: Row | null) => json({ status: "ok", suggestion: r ? shape(r) : null });

async function rowForWeek(businessId: string, week: string): Promise<Row | null> {
  const res = await db(`post_suggestions?business_id=eq.${businessId}&week_start=eq.${week}&select=*&limit=1`);
  const rows = res.ok ? await res.json() as Row[] : [];
  return rows[0] ?? null;
}

/** AI text that passes postBody (links, phone numbers, length) and our extra Google rules. One retry. */
async function writeDraft(b: LinkedBusiness, brief: string, label: string): Promise<string> {
  const { instructions, input } = buildPostPrompt({
    businessName: b.name, category: b.category, city: b.city, type: "STANDARD", brief,
  });
  // Every OpenAI call is recorded BEFORE it is made, so failures count toward the daily cap too.
  return draftWithRetry(() => generateText(instructions, input, 400), () => record(b.id, "suggestion_generated", label));
}

async function generate(b: LinkedBusiness, skipTopics: string[], today: Date) {
  const topic = suggestTopic({ category: b.category, today, skipTopics, religions: b.religions });
  const summary = await writeDraft(b, buildSuggestionBrief(topic, b.category), topic.topic);
  return { topic, summary };
}

serveOwner(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const userId = await getUserId(req);
  if (!userId) return json({ error: "Please sign in again." }, 401);

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }

  const b = await linkedBusiness(userId);
  if (!b) return json({ status: "not_linked" });

  const now = new Date();
  const week = weekStart(now);
  const action = str(body.action, 16);

  try {
    if (action === "current") {
      const existing = await rowForWeek(b.id, week);
      if (existing) return ok(existing);
      if (await countToday(b.id, "suggestion_generated") >= GENERATIONS_PER_DAY) {
        return json({ status: "limit", message: "No suggestion available right now. Please check back tomorrow." });
      }
      const { topic, summary } = await generate(b, [], now);
      const saved = await db("post_suggestions", {
        method: "POST",
        headers: { Prefer: "return=representation" },
        body: JSON.stringify({
          business_id: b.id, week_start: week, topic: topic.topic, kind: topic.kind, festival: topic.festival,
          summary, image_hint: topic.imageHint,
        }),
      });
      if (saved.status === 409) return ok(await rowForWeek(b.id, week)); // opened on two devices at once
      if (!saved.ok) throw new Error(`save suggestion: ${saved.status} ${await saved.text()}`);
      return ok((await saved.json() as Row[])[0]);
    }

    if (action === "list") {
      // Recent ideas with their outcome (new = pending, used = approved, dismissed = rejected).
      const res = await db(`post_suggestions?business_id=eq.${b.id}&select=*&order=week_start.desc&limit=20`);
      if (!res.ok) throw new Error(`list suggestions: ${res.status}`);
      return json({ status: "ok", suggestions: (await res.json() as Row[]).map(shape) });
    }

    if (action === "another" || action === "dismiss" || action === "used") {
      const id = str(body.id, 40);
      if (!/^[0-9a-f-]{36}$/.test(id)) return json({ status: "invalid", message: "That suggestion isn't available." });
      const res = await db(`post_suggestions?id=eq.${id}&business_id=eq.${b.id}&select=*&limit=1`);
      const row = res.ok ? ((await res.json()) as Row[])[0] : undefined;
      if (!row) return json({ status: "invalid", message: "That suggestion isn't available." });

      if (action === "dismiss" || action === "used") {
        const patched = await db(`post_suggestions?id=eq.${id}&business_id=eq.${b.id}`, {
          method: "PATCH",
          headers: { Prefer: "return=representation" },
          body: JSON.stringify({ status: action === "used" ? "used" : "dismissed" }),
        });
        if (!patched.ok) throw new Error(`update suggestion: ${patched.status}`);
        return ok((await patched.json() as Row[])[0] ?? row);
      }

      // another
      if (row.refresh_count >= REFRESHES_PER_WEEK) {
        return json({ status: "limit", message: "You've seen this week's ideas. A new suggestion arrives next week." });
      }
      if (await countToday(b.id, "suggestion_generated") >= GENERATIONS_PER_DAY) {
        return json({ status: "limit", message: "You've used today's AI suggestions. Please check back tomorrow." });
      }
      const skip = skipTopicsForAnother({ currentTopic: row.topic, category: b.category, today: now, refreshCount: row.refresh_count, religions: b.religions });
      const { topic, summary } = await generate(b, skip, now);
      // Only succeeds if nobody else refreshed in between.
      const patched = await db(`post_suggestions?id=eq.${id}&business_id=eq.${b.id}&refresh_count=eq.${row.refresh_count}`, {
        method: "PATCH",
        headers: { Prefer: "return=representation" },
        body: JSON.stringify({
          topic: topic.topic, kind: topic.kind, festival: topic.festival, summary, image_hint: topic.imageHint,
          status: "new", refresh_count: row.refresh_count + 1,
        }),
      });
      const updated = patched.ok ? await patched.json() as Row[] : [];
      if (!updated.length) return ok(await rowForWeek(b.id, row.week_start));
      return ok(updated[0]);
    }

    return json({ error: "Unknown action" }, 400);
  } catch (e) {
    if (e instanceof EditError) return json({ status: "invalid", message: e.message });
    if (e instanceof AiUnavailable) return json({ error: "AI suggestions are unavailable right now. You can write a post yourself." }, 503);
    console.error("gbp-suggestions failed", e);
    return json({ error: "Something went wrong. Please try again." }, 502);
  }
});
