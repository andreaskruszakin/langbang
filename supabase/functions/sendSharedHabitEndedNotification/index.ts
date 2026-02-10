// supabase/functions/sendSharedHabitEndedNotification/index.ts
// Sends a push notification when a shared habit is deleted by its owner.
import { createClient } from "npm:@supabase/supabase-js@2.46.1";
import { SignJWT, importPKCS8 } from "npm:jose@5.2.0";

function getEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing env: ${name}`);
  return value;
}

const SUPABASE_URL = getEnv("SUPABASE_URL");
const SERVICE_ROLE_KEY = getEnv("SUPABASE_SERVICE_ROLE_KEY");

const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
  auth: { autoRefreshToken: false, persistSession: false }
});

const APNS_HOST_PRODUCTION = "api.push.apple.com";
const APNS_HOST_SANDBOX = "api.sandbox.push.apple.com";

type ApnsConfig = {
  bundleId: string;
  teamId: string;
  keyId: string;
  privateKey: string;
  apnsHost: string;
};

async function getApnsConfig(): Promise<ApnsConfig> {
  const { data: secrets, error: rpcError } = await admin.rpc("get_secrets", {
    secret_names: ["APNS_BUNDLE_ID", "APNS_TEAM_ID", "APNS_KEY_ID", "APNS_PRIVATE_KEY", "APNS_ENVIRONMENT"]
  });

  if (rpcError) {
    throw new Error(`Failed to fetch secrets from Vault: ${rpcError.message}`);
  }
  if (!secrets || typeof secrets !== "object") {
    throw new Error("get_secrets returned empty or invalid response");
  }

  const bundleId = secrets["APNS_BUNDLE_ID"];
  const teamId = secrets["APNS_TEAM_ID"];
  const keyId = secrets["APNS_KEY_ID"];
  const privateKey = secrets["APNS_PRIVATE_KEY"];
  const environment = (secrets["APNS_ENVIRONMENT"] || "sandbox").toLowerCase();

  if (!bundleId || !teamId || !keyId || !privateKey) {
    throw new Error("Missing one or more APNs secrets in Vault.");
  }

  return {
    bundleId,
    teamId,
    keyId,
    privateKey,
    apnsHost: environment === "sandbox" ? APNS_HOST_SANDBOX : APNS_HOST_PRODUCTION
  };
}

async function createApnsToken(teamId: string, keyId: string, privateKey: string): Promise<string> {
  const key = await importPKCS8(privateKey, "ES256");
  return new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: keyId })
    .setIssuer(teamId)
    .setIssuedAt()
    .sign(key);
}

async function sendApnsPush(
  deviceToken: string,
  title: string,
  body: string,
  badge: number,
  apnsConfig: ApnsConfig
): Promise<{ success: boolean; error?: string }> {
  try {
    const jwt = await createApnsToken(apnsConfig.teamId, apnsConfig.keyId, apnsConfig.privateKey);
    const response = await fetch(`https://${apnsConfig.apnsHost}/3/device/${deviceToken}`, {
      method: "POST",
      headers: {
        authorization: `bearer ${jwt}`,
        "apns-topic": apnsConfig.bundleId,
        "apns-push-type": "alert",
        "apns-priority": "10",
        "content-type": "application/json"
      },
      body: JSON.stringify({
        aps: {
          alert: { title, body },
          sound: "default",
          badge
        }
      })
    });

    if (response.ok) return { success: true };
    return { success: false, error: `${response.status}: ${await response.text()}` };
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    return { success: false, error: message };
  }
}

function buildMessage(ownerName: string, habitTitle: string): { title: string; body: string } {
  return {
    title: "Buddy habit ended",
    body: `${ownerName} ended your shared habit${habitTitle ? `: ${habitTitle}` : "."}`
  };
}

async function loadPayload(req: Request): Promise<{
  ownerUserId: string;
  buddyUserId: string;
  habitTitle: string;
}> {
  let body: Record<string, unknown> = {};
  try {
    body = await req.json();
  } catch {
    // Keep empty body so we can fail with a clear validation error below.
  }

  const ownerUserId = String(body.owner_user_id ?? "");
  const buddyUserId = String(body.buddy_user_id ?? "");
  const habitTitle = String(body.habit_title ?? "Shared habit");

  if (!ownerUserId || !buddyUserId) {
    throw new Error("Missing owner_user_id or buddy_user_id");
  }

  return { ownerUserId, buddyUserId, habitTitle };
}

Deno.serve(async (req) => {
  try {
    const { ownerUserId, buddyUserId, habitTitle } = await loadPayload(req);
    if (ownerUserId === buddyUserId) {
      return new Response(JSON.stringify({ success: true, skipped: true, reason: "owner equals buddy" }), {
        headers: { "Content-Type": "application/json" }
      });
    }

    const [{ data: owner }, { data: tokens }] = await Promise.all([
      admin
        .from("user_profiles")
        .select('id, "displayName", username')
        .eq("id", ownerUserId)
        .single(),
      admin
        .from("device_tokens")
        .select("token")
        .eq("user_id", buddyUserId)
    ]);

    const ownerName = owner?.displayName || owner?.username || "Your buddy";
    const { title, body } = buildMessage(ownerName, habitTitle);
    const deviceTokens = tokens?.map((row) => row.token).filter(Boolean) ?? [];

    if (deviceTokens.length == 0) {
      return new Response(JSON.stringify({ success: true, sent: 0, title, body }), {
        headers: { "Content-Type": "application/json" }
      });
    }

    const apnsConfig = await getApnsConfig();
    const results = await Promise.all(
      deviceTokens.map((token) => sendApnsPush(token, title, body, 1, apnsConfig))
    );

    const sent = results.filter((result) => result.success).length;
    const failed = results.length - sent;
    return new Response(JSON.stringify({ success: true, sent, failed, title, body }), {
      headers: { "Content-Type": "application/json" }
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error("Error in sendSharedHabitEndedNotification:", message);
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { "Content-Type": "application/json" }
    });
  }
});
