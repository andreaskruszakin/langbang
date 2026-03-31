import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.46.1";

type RevenueCatWebhookBody = {
  api_version?: string;
  event?: RevenueCatEvent;
};

type RevenueCatEvent = {
  id?: string;
  type?: string;
  app_user_id?: string | null;
  original_app_user_id?: string | null;
  aliases?: string[] | null;
  transferred_from?: string[] | null;
  transferred_to?: string[] | null;
  entitlement_id?: string | null;
  entitlement_ids?: string[] | null;
  product_id?: string | null;
  expiration_at_ms?: number | null;
  purchased_at_ms?: number | null;
};

const SUPABASE_URL = requiredEnv("SUPABASE_URL");
const SERVICE_ROLE_KEY = requiredEnv("SUPABASE_SERVICE_ROLE_KEY");
const WEBHOOK_AUTH = requiredEnv("REVENUECAT_WEBHOOK_AUTH");

const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
  auth: { autoRefreshToken: false, persistSession: false },
});

const PREMIUM_ENTITLEMENT_IDS = new Set(["Tunnelvision Pro", "premium"]);
const PREMIUM_PRODUCT_IDS = new Set([
  "com.davidpukha.TunnelVision.premium.monthly",
  "com.davidpukha.TunnelVision.premium.annual",
  "com.davidpukha.TunnelVision.premium.annual.intro",
]);
const DEACTIVATING_EVENT_TYPES = new Set(["EXPIRATION"]);

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing env: ${name}`);
  return value;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function isUuid(value: string): boolean {
  return /^[0-9a-fA-F-]{36}$/.test(value);
}

function normalizeUuid(value: string): string | null {
  const candidate = value.trim().toLowerCase();
  return isUuid(candidate) ? candidate : null;
}

function resolveUserId(event: RevenueCatEvent): string | null {
  const candidates = [
    event.app_user_id ?? null,
    event.original_app_user_id ?? null,
    ...(event.aliases ?? []),
  ].filter((value): value is string => typeof value === "string" && value.length > 0);

  for (const candidate of candidates) {
    const normalized = normalizeUuid(candidate);
    if (normalized) return normalized;
  }

  return null;
}

function isPremiumEvent(event: RevenueCatEvent): boolean {
  if (event.entitlement_id && PREMIUM_ENTITLEMENT_IDS.has(event.entitlement_id)) {
    return true;
  }

  const entitlementIds = event.entitlement_ids ?? [];
  for (const id of entitlementIds) {
    if (PREMIUM_ENTITLEMENT_IDS.has(id)) {
      return true;
    }
  }

  if (event.product_id && PREMIUM_PRODUCT_IDS.has(event.product_id)) {
    return true;
  }

  return false;
}

function isPremiumActiveNow(event: RevenueCatEvent, nowMs: number): boolean {
  const type = event.type ?? "";
  if (DEACTIVATING_EVENT_TYPES.has(type)) {
    return false;
  }

  if (typeof event.expiration_at_ms === "number") {
    return event.expiration_at_ms > nowMs;
  }

  // For purchase/renewal-like events without expiration, assume active.
  return true;
}

function eventOccurredAtMs(event: RevenueCatEvent, nowMs: number): number {
  const timestamps = [event.expiration_at_ms, event.purchased_at_ms]
    .filter((value): value is number => typeof value === "number" && value > 0);

  if (timestamps.length > 0) {
    return Math.max(...timestamps);
  }

  return nowMs;
}

async function applyPremiumFlag(
  userId: string,
  isPremium: boolean,
  event: RevenueCatEvent,
  nowMs: number,
): Promise<boolean> {
  const { data, error } = await admin.rpc("apply_revenuecat_premium_status", {
    p_user_id: userId,
    p_is_premium: isPremium,
    p_event_id: event.id ?? null,
    p_event_at_ms: eventOccurredAtMs(event, nowMs),
  });

  if (error) {
    throw new Error(error.message);
  }

  return Boolean(data);
}

function extractUuidList(values: string[] | null | undefined): string[] {
  if (!values || values.length === 0) return [];
  const normalized = values
    .map((value) => normalizeUuid(value))
    .filter((value): value is string => value !== null);
  return [...new Set(normalized)];
}

function assertAuthorized(req: Request): Response | null {
  const authHeader = req.headers.get("Authorization");
  const expectedHeader = `Bearer ${WEBHOOK_AUTH}`;
  if (authHeader !== expectedHeader) {
    return json({ error: "Unauthorized" }, 401);
  }
  return null;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }

  const authError = assertAuthorized(req);
  if (authError) return authError;

  let body: RevenueCatWebhookBody;
  try {
    body = await req.json();
  } catch {
    return json({ error: "Invalid JSON payload" }, 400);
  }

  const event = body.event;
  if (!event || typeof event !== "object") {
    return json({ error: "Missing event payload" }, 400);
  }

  const nowMs = Date.now();

  if (event.type === "TEST") {
    return json({ received: true, test: true });
  }

  if (event.type === "TRANSFER") {
    // TRANSFER events do not include app_user_id. RevenueCat sends transferred_from/transferred_to ids.
    // This app currently uses monetization products that all map to premium.
    const fromIds = extractUuidList(event.transferred_from);
    const toIds = extractUuidList(event.transferred_to);

    try {
      await Promise.all([
        ...fromIds.map((id) => applyPremiumFlag(id, false, event, nowMs)),
        ...toIds.map((id) => applyPremiumFlag(id, true, event, nowMs)),
      ]);
    } catch (error) {
      const message = error instanceof Error ? error.message : "unknown";
      console.error("[revenuecatWebhook] Failed TRANSFER update", {
        event_id: event.id ?? null,
        transferred_from: fromIds,
        transferred_to: toIds,
        error: message,
      });
      return json({ error: "Failed to update premium status on transfer" }, 500);
    }

    return json({
      received: true,
      updated: true,
      event_type: "TRANSFER",
      transferred_from: fromIds,
      transferred_to: toIds,
    });
  }

  if (!isPremiumEvent(event)) {
    return json({ received: true, ignored: true, reason: "non-premium event" });
  }

  const userId = resolveUserId(event);
  if (!userId) {
    return json({
      received: true,
      ignored: true,
      reason: "no_uuid_app_user_id",
      app_user_id: event.app_user_id ?? null,
      original_app_user_id: event.original_app_user_id ?? null,
    });
  }

  const premiumActive = isPremiumActiveNow(event, nowMs);
  try {
    const applied = await applyPremiumFlag(userId, premiumActive, event, nowMs);
    if (!applied) {
      return json({
        received: true,
        ignored: true,
        reason: "stale_or_duplicate_event",
        user_id: userId,
        event_type: event.type ?? null,
        event_id: event.id ?? null,
      });
    }
  } catch (error) {
    const message = error instanceof Error ? error.message : "unknown";
    console.error("[revenuecatWebhook] Failed to update user profile", {
      event_id: event.id ?? null,
      user_id: userId,
      is_premium: premiumActive,
      error: message,
    });
    return json({ error: "Failed to update premium status" }, 500);
  }

  return json({
    received: true,
    updated: true,
    user_id: userId,
    is_premium: premiumActive,
    event_type: event.type ?? null,
    event_id: event.id ?? null,
  });
});
