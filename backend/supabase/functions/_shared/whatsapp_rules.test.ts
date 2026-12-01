// Run: node --experimental-strip-types --test whatsapp_rules.test.ts
import { test } from "node:test";
import assert from "node:assert/strict";
import { buildTemplatePayload, DAILY_CAP, excerpt, normalisePhone, optedIn, rateDecision, TEMPLATES, templateParams } from "./whatsapp_rules.ts";

test("normalisePhone", () => {
  assert.equal(normalisePhone("98765 43210"), "+919876543210");
  assert.equal(normalisePhone("09876543210"), "+919876543210");
  assert.equal(normalisePhone("+91 98765-43210"), "+919876543210");
  assert.equal(normalisePhone("0044 7911 123456"), "+447911123456");
  assert.equal(normalisePhone("12345"), null);
  assert.equal(normalisePhone("abc"), null);
  assert.equal(normalisePhone(""), null);
  assert.equal(normalisePhone(null), null);
});

test("excerpt is one short line", () => {
  assert.equal(excerpt("a\n\nb\tc"), "a b c");
  assert.equal(excerpt(""), "-");
  const e = excerpt("x".repeat(300));
  assert.equal(e.length, 100);
  assert.ok(e.endsWith("…"));
});

test("template params match the template table and never ask for stars", () => {
  for (const kind of Object.keys(TEMPLATES) as (keyof typeof TEMPLATES)[]) {
    const p = templateParams(kind, { businessName: "Sharma Sweets", rating: 2, text: "Slow service" });
    assert.equal(p.length, TEMPLATES[kind].params);
    assert.ok(p.every((x) => x.length > 0 && !/[\n\t]/.test(x)));
    assert.ok(!/5 stars|five stars|rate us|leave a review/i.test(p.join(" ")));
  }
  assert.deepEqual(templateParams("new_review", { businessName: "S", rating: 2, text: "t" }, "L"), ["S", "2 of 5", "t", "L"]);
  // Same alert regardless of rating: no gating.
  assert.equal(templateParams("new_review", { businessName: "S", rating: 5 }).length, 4);
});

test("payload shape", () => {
  const p = buildTemplatePayload("+919876543210", "revyne_reconnect", "en", ["S", "L"]);
  assert.equal(p.to, "919876543210");
  assert.equal(p.type, "template");
  assert.equal(p.template.components[0].parameters.length, 2);
});

const now = Date.parse("2026-12-01T12:00:00Z");
const row = (kind: string, minsAgo: number, status = "sent") => ({ kind, status, created_at: new Date(now - minsAgo * 60_000).toISOString() });

test("rate limit per kind, 10 minutes", () => {
  assert.deepEqual(rateDecision([], "new_review", now), { allow: true });
  assert.deepEqual(rateDecision([row("new_review", 5)], "new_review", now), { allow: false, reason: "rate_limited" });
  assert.deepEqual(rateDecision([row("new_review", 11)], "new_review", now), { allow: true });
  assert.deepEqual(rateDecision([row("new_review", 5)], "failed_post", now), { allow: true });
  assert.deepEqual(rateDecision([row("new_review", 1, "failed")], "new_review", now), { allow: true });
});

test("daily cap", () => {
  const many = Array.from({ length: DAILY_CAP }, (_, i) => row("new_review", 30 + i * 20));
  assert.deepEqual(rateDecision(many, "failed_post", now), { allow: false, reason: "daily_cap" });
  assert.deepEqual(rateDecision(many.slice(1), "failed_post", now), { allow: true });
});

test("opt-in fails closed", () => {
  const ok = { whatsapp_alerts_enabled: true, whatsapp_alert_phone: "+919876543210", whatsapp_alerts_consent_at: "2026-12-01T00:00:00Z" };
  assert.equal(optedIn(ok), true);
  assert.equal(optedIn({ ...ok, whatsapp_alerts_enabled: false }), false);
  assert.equal(optedIn({ ...ok, whatsapp_alerts_consent_at: null }), false);
  assert.equal(optedIn({ ...ok, whatsapp_alert_phone: "x" }), false);
  assert.equal(optedIn(undefined), false);
});
