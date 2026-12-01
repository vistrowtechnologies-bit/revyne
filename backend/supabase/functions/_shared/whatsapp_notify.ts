// Optional WhatsApp copy of an owner alert. Mirrors notifyUser: never throws, and does
// nothing unless the owner opted in AND the WhatsApp secrets are set. Logs status only.

import { db } from "./http.ts";
import { sendWhatsAppTemplate } from "./whatsapp.ts";
import { type AlertData, type AlertKind, normalisePhone, optedIn, rateDecision, TEMPLATES, templateParams } from "./whatsapp_rules.ts";

type Row = {
  name: string;
  whatsapp_alerts_enabled: boolean | null;
  whatsapp_alert_phone: string | null;
  whatsapp_alerts_consent_at: string | null;
};

async function log(businessId: string, kind: AlertKind, status: "sent" | "failed" | "skipped", error?: string) {
  try {
    await db("whatsapp_alert_log", {
      method: "POST",
      body: JSON.stringify({ business_id: businessId, kind, status, error: error ? error.slice(0, 300) : null }),
    });
  } catch { /* logging must never break the caller */ }
}

/** `data` carries only what the owner already sees in the app (rating, short excerpt). Returns true if a message was sent. */
export async function notifyOwnerWhatsApp(
  businessId: string,
  kind: AlertKind,
  data: Omit<AlertData, "businessName"> = {},
): Promise<boolean> {
  try {
    // Cheap exit when the integration is not configured: no database traffic at all.
    if (!Deno.env.get("WHATSAPP_ACCESS_TOKEN") || !Deno.env.get("WHATSAPP_PHONE_NUMBER_ID")) return false;
    const bRes = await db(
      `businesses?id=eq.${encodeURIComponent(businessId)}&select=name,whatsapp_alerts_enabled,whatsapp_alert_phone,whatsapp_alerts_consent_at&limit=1`,
    );
    const [b] = bRes.ok ? await bRes.json() as Row[] : [];
    if (!optedIn(b)) return false; // fails closed: missing row, columns or consent
    const to = normalisePhone(b.whatsapp_alert_phone)!;

    const since = new Date(Date.now() - 24 * 3600_000).toISOString();
    const lRes = await db(`whatsapp_alert_log?business_id=eq.${encodeURIComponent(businessId)}&status=eq.sent&created_at=gte.${since}&select=kind,status,created_at`);
    const recent = lRes.ok ? await lRes.json() as { kind: string; status: string; created_at: string }[] : null;
    if (!recent) return false; // can't check the limit: do not send
    const decision = rateDecision(recent, kind);
    if (!decision.allow) {
      await log(businessId, kind, "skipped", decision.reason);
      return false;
    }

    const t = TEMPLATES[kind];
    const r = await sendWhatsAppTemplate({ to, template: t.name, language: t.language, params: templateParams(kind, { ...data, businessName: b.name }) });
    if ("skipped" in r) return false;
    if (r.ok) {
      await log(businessId, kind, "sent");
      return true;
    }
    await log(businessId, kind, "failed", r.error);
    return false;
  } catch (e) {
    console.error("whatsapp notify failed", e instanceof Error ? e.message.slice(0, 200) : e);
    return false;
  }
}
