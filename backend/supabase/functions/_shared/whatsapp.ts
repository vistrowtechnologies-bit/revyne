// WhatsApp Business Cloud API sender (Meta Graph API), server only. OFF unless configured.
// Secrets: WHATSAPP_ACCESS_TOKEN, WHATSAPP_PHONE_NUMBER_ID, optional WHATSAPP_API_VERSION (default v21.0).
// Template messages only (the only kind allowed to start a conversation). Nothing is logged except status codes.

import { buildTemplatePayload } from "./whatsapp_rules.ts";

export type WhatsAppResult =
  | { skipped: "not_configured" }
  | { ok: true }
  | { ok: false; error: string };

export async function sendWhatsAppTemplate(
  args: { to: string; template: string; language: string; params: string[] },
): Promise<WhatsAppResult> {
  const token = Deno.env.get("WHATSAPP_ACCESS_TOKEN");
  const phoneId = Deno.env.get("WHATSAPP_PHONE_NUMBER_ID");
  if (!token || !phoneId) return { skipped: "not_configured" };
  const version = Deno.env.get("WHATSAPP_API_VERSION") || "v21.0";
  try {
    const res = await fetch(`https://graph.facebook.com/${encodeURIComponent(version)}/${encodeURIComponent(phoneId)}/messages`, {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
      body: JSON.stringify(buildTemplatePayload(args.to, args.template, args.language, args.params)),
    });
    if (res.ok) return { ok: true };
    // Meta's error body has no secrets, but keep it short and never echo the request.
    const text = (await res.text()).replace(/\s+/g, " ").slice(0, 200);
    return { ok: false, error: `${res.status} ${text}` };
  } catch (e) {
    return { ok: false, error: e instanceof Error ? e.message.slice(0, 200) : "network error" };
  }
}
