// Pure rules for WhatsApp owner alerts (no network, no Deno APIs). Unit-tested.
// Policy: alert text only carries what the owner already sees in the app. It never asks
// for stars and never depends on a rating to decide whether the owner is told.

export type AlertKind = "new_review" | "private_feedback" | "failed_post" | "google_reconnect_needed";
export const ALERT_KINDS: AlertKind[] = ["new_review", "private_feedback", "failed_post", "google_reconnect_needed"];

/**
 * Template names. They must be created and approved (category UTILITY) in Meta Business Manager
 * (WhatsApp Manager > Message templates) BEFORE alerts are turned on, with exactly this many
 * {{n}} body variables, in this order, and language code "en" (add "hi" later if wanted).
 *   revyne_new_review      {{1}} business name, {{2}} rating "4 of 5", {{3}} excerpt, {{4}} link
 *   revyne_private_message {{1}} business name, {{2}} excerpt, {{3}} link
 *   revyne_post_failed     {{1}} business name, {{2}} link
 *   revyne_reconnect       {{1}} business name, {{2}} link
 */
export const TEMPLATES: Record<AlertKind, { name: string; language: string; params: number }> = {
  new_review: { name: "revyne_new_review", language: "en", params: 4 },
  private_feedback: { name: "revyne_private_message", language: "en", params: 3 },
  failed_post: { name: "revyne_post_failed", language: "en", params: 2 },
  google_reconnect_needed: { name: "revyne_reconnect", language: "en", params: 2 },
};

export const APP_LINK = "https://app.revyneai.com";
export const RATE_WINDOW_MS = 10 * 60 * 1000; // max 1 alert per kind per business per 10 minutes
export const DAILY_CAP = 20; // max alerts per business per rolling 24 hours (all kinds)

/** Normalises an Indian-style or international number to E.164, or null. Default country code 91. */
export function normalisePhone(input: string | null | undefined, defaultCountry = "91"): string | null {
  if (!input) return null;
  const raw = input.trim();
  if (/[^\d\s+()\-.]/.test(raw)) return null;
  let digits = raw.replace(/\D/g, "");
  if (raw.startsWith("+")) {
    // already international
  } else if (digits.startsWith("00")) {
    digits = digits.slice(2);
  } else if (digits.length === 11 && digits.startsWith("0")) {
    digits = defaultCountry + digits.slice(1);
  } else if (digits.length === 10) {
    digits = defaultCountry + digits;
  }
  const e164 = `+${digits}`;
  return /^\+[1-9][0-9]{7,14}$/.test(e164) ? e164 : null;
}

/** Single line, no control characters, at most `max` characters (with an ellipsis). WhatsApp params may not contain newlines or tabs. */
export function excerpt(text: string | null | undefined, max = 100): string {
  const t = (text ?? "").replace(/\s+/g, " ").trim();
  if (!t) return "-";
  return t.length > max ? `${t.slice(0, max - 1)}…` : t;
}

export type AlertData = { businessName: string; rating?: number | null; text?: string | null };

/** Template variables for one alert kind, in template order. */
export function templateParams(kind: AlertKind, d: AlertData, link = APP_LINK): string[] {
  const name = excerpt(d.businessName, 60);
  switch (kind) {
    case "new_review": {
      const r = d.rating && d.rating >= 1 && d.rating <= 5 ? `${Math.round(d.rating)} of 5` : "-";
      return [name, r, excerpt(d.text), link];
    }
    case "private_feedback":
      return [name, excerpt(d.text), link];
    case "failed_post":
    case "google_reconnect_needed":
      return [name, link];
  }
}

/** Cloud API request body for a template message. `to` is E.164; the API wants digits only. */
export function buildTemplatePayload(to: string, template: string, language: string, params: string[]) {
  return {
    messaging_product: "whatsapp",
    to: to.replace(/^\+/, ""),
    type: "template",
    template: {
      name: template,
      language: { code: language },
      components: params.length
        ? [{ type: "body", parameters: params.map((text) => ({ type: "text", text })) }]
        : [],
    },
  };
}

export type RecentAlert = { kind: string; status: string; created_at: string };

/** Decides from the business's recent log rows (last 24h is enough) whether to send now. Only 'sent' rows count. */
export function rateDecision(
  recent: RecentAlert[],
  kind: AlertKind,
  now: number = Date.now(),
): { allow: true } | { allow: false; reason: "rate_limited" | "daily_cap" } {
  const sent = recent.filter((r) => r.status === "sent");
  const t = (r: RecentAlert) => Date.parse(r.created_at.replace(" ", "T").replace(/\+00$/, "Z"));
  const day = sent.filter((r) => now - t(r) < 24 * 3600_000);
  if (day.length >= DAILY_CAP) return { allow: false, reason: "daily_cap" };
  if (sent.some((r) => r.kind === kind && now - t(r) < RATE_WINDOW_MS)) return { allow: false, reason: "rate_limited" };
  return { allow: true };
}

/** Opt-in gate: enabled, has a valid number and a recorded consent time. Anything else fails closed. */
export function optedIn(b: { whatsapp_alerts_enabled?: boolean | null; whatsapp_alert_phone?: string | null; whatsapp_alerts_consent_at?: string | null } | null | undefined): boolean {
  return !!b && b.whatsapp_alerts_enabled === true && !!b.whatsapp_alerts_consent_at && normalisePhone(b.whatsapp_alert_phone) !== null;
}
