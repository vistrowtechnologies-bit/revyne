// ─────────────────────────────────────────────────────────────────────────────
// gbp-keywords — which of the business's real top Google search keywords are
// missing from its Google description and recent posts. Signed-in owners of a
// linked business only. Read-only: nothing is changed on Google, nothing stored.
//
// Action (POST JSON):
//   gaps                 keyword gaps from Google's own keyword data (no volumes are invented)
//
// Expected outcomes come back as 200 { status }: ok | not_linked | reconnect |
// api_not_approved | invalid.
// ─────────────────────────────────────────────────────────────────────────────

import { accessTokenFor } from "../_shared/gbp_auth.ts";
import { getLocation, GoogleApiError, listPosts, monthlyKeywords } from "../_shared/google.ts";
import { db, getUserId, json, serveOwner, str } from "../_shared/http.ts";
import { keywords } from "../_shared/insights.ts";
import { keywordGaps } from "../_shared/keyword_gaps.ts";

type LinkedBusiness = { id: string; name: string; gbp_account: string; gbp_location: string };

async function linkedBusiness(userId: string): Promise<LinkedBusiness | null> {
  const res = await db(`businesses?owner_id=eq.${userId}&gbp_location=not.is.null&select=id,name,gbp_account,gbp_location&limit=1`);
  const rows = res.ok ? await res.json() as LinkedBusiness[] : [];
  return rows[0] ?? null;
}

/** The three whole months before the current one (same window as gbp-insights). */
function lastThreeMonths(today = new Date()) {
  const m = (offset: number) => {
    const d = new Date(Date.UTC(today.getUTCFullYear(), today.getUTCMonth() - offset, 1));
    return { year: d.getUTCFullYear(), month: d.getUTCMonth() + 1 };
  };
  return { start: m(3), end: m(1) };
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
  if (str(body.action, 16) !== "gaps") return json({ status: "invalid", message: "Unknown action" }, 400);

  const b = await linkedBusiness(userId);
  if (!b) return json({ status: "not_linked" });

  try {
    const token = await accessTokenFor(userId);
    if (!token) return json({ status: "reconnect" });

    const months = lastThreeMonths();
    const [kw, loc, posts] = await Promise.all([
      monthlyKeywords(b.gbp_location, months.start, months.end, token),
      getLocation(b.gbp_location, token),
      // Posts are a bonus signal: if they cannot be read, say so rather than claim "none".
      listPosts(b.gbp_account, b.gbp_location, token).then((p) => p).catch((e) => {
        console.error("gbp-keywords posts failed", e instanceof Error ? e.message.slice(0, 300) : e);
        return null;
      }),
    ]);

    const top = keywords(kw, 20);
    const description = String(loc.profile?.description ?? "");
    // Live posts only (a rejected post is not shown to customers).
    const live = (posts ?? []).filter((p) => p.state !== "REJECTED");
    const texts = live.map((p) => [p.title, p.summary].filter(Boolean).join(" "));
    const result = keywordGaps(top, description, texts, String(loc.title ?? b.name));

    return json({
      ...result,
      status: "ok",
      keywordMonths: months,
      keywordsSeen: top.length,
      postsChecked: posts === null ? null : texts.length, // null = posts could not be read
    });
  } catch (e) {
    if (e instanceof GoogleApiError) {
      if (e.kind === "api_not_approved") {
        console.error("gbp-keywords not approved", e.message.slice(0, 500));
        return json({ status: "api_not_approved" });
      }
      if (e.kind === "unauthorized") return json({ status: "reconnect" });
    }
    console.error("gbp-keywords failed", e);
    return json({ error: "Could not reach Google right now. Please try again." }, 502);
  }
});
