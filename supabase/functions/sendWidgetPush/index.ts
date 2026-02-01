// supabase/functions/sendWidgetPush/index.ts
// Sends WidgetKit push notifications to trigger widget refreshes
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

async function getApnsConfig() {
  const { data: secrets, error } = await admin.rpc("get_secrets", {
    secret_names: [
      "APNS_WIDGET_BUNDLE_ID",
      "APNS_BUNDLE_ID",
      "APNS_TEAM_ID",
      "APNS_KEY_ID",
      "APNS_PRIVATE_KEY",
      "APNS_ENVIRONMENT"
    ]
  });

  if (error) {
    throw new Error(`Failed to fetch secrets from Vault: ${error.message}`);
  }
  if (!secrets || typeof secrets !== "object") {
    throw new Error("get_secrets returned empty or invalid response");
  }

  const bundleId = secrets["APNS_BUNDLE_ID"] || secrets["APNS_WIDGET_BUNDLE_ID"];
  const teamId = secrets["APNS_TEAM_ID"];
  const keyId = secrets["APNS_KEY_ID"];
  const privateKey = secrets["APNS_PRIVATE_KEY"];
  const environment = (secrets["APNS_ENVIRONMENT"] || "sandbox").toLowerCase();

  if (!bundleId || !teamId || !keyId || !privateKey) {
    throw new Error("Missing APNs secrets in Vault");
  }

  const apnsHost = environment === "production"
    ? APNS_HOST_PRODUCTION
    : APNS_HOST_SANDBOX;

  let topic = bundleId;
  if (topic.endsWith(".push-type.widget")) {
    topic = topic.replace(".push-type.widget", ".push-type.widgets");
  } else if (!topic.includes(".push-type.")) {
    topic = `${topic}.push-type.widgets`;
  }

  return { bundleId: topic, teamId, keyId, privateKey, apnsHost };
}

async function createApnsToken(teamId: string, keyId: string, privateKey: string): Promise<string> {
  const key = await importPKCS8(privateKey, "ES256");
  return await new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: keyId })
    .setIssuer(teamId)
    .setIssuedAt()
    .sign(key);
}

async function sendWidgetPush(
  deviceToken: string,
  apnsConfig: { bundleId: string; teamId: string; keyId: string; privateKey: string; apnsHost: string },
  pushType: string
): Promise<{ success: boolean; error?: string }> {
  try {
    const jwt = await createApnsToken(apnsConfig.teamId, apnsConfig.keyId, apnsConfig.privateKey);
    const apnsUrl = `https://${apnsConfig.apnsHost}/3/device/${deviceToken}`;

    const payload = {
      aps: { "content-available": 1 }
    };

    const response = await fetch(apnsUrl, {
      method: "POST",
      headers: {
        "authorization": `bearer ${jwt}`,
        "apns-topic": apnsConfig.bundleId,
        "apns-push-type": pushType,
        "apns-priority": "5",
        "content-type": "application/json"
      },
      body: JSON.stringify(payload)
    });

    if (response.ok) {
      return { success: true };
    }

    const errorBody = await response.text();
    return { success: false, error: `${response.status}: ${errorBody}` };
  } catch (error) {
    return { success: false, error: error.message };
  }
}

Deno.serve(async (req) => {
  try {
    const url = new URL(req.url);
    const body = await req.json().catch(() => ({} as Record<string, unknown>));

    const userId = (body.user_id as string | undefined) || url.searchParams.get("user_id");
    const explicitTokens = body.tokens as string[] | undefined;
    const sendAll = body.all === true || url.searchParams.get("all") === "true";
    const pushType = (body.push_type as string | undefined) || url.searchParams.get("push_type") || "widgets";

    let tokens: string[] = [];

    if (explicitTokens?.length) {
      tokens = explicitTokens;
    } else if (userId) {
      const { data, error } = await admin
        .from("widget_push_tokens")
        .select("token")
        .eq("user_id", userId);
      if (error) throw error;
      tokens = (data || []).map((row) => row.token);
    } else if (sendAll) {
      const { data, error } = await admin
        .from("widget_push_tokens")
        .select("token");
      if (error) throw error;
      tokens = (data || []).map((row) => row.token);
    } else {
      return new Response(JSON.stringify({ error: "Missing user_id or tokens" }), {
        status: 400,
        headers: { "Content-Type": "application/json" }
      });
    }

    if (tokens.length === 0) {
      return new Response(JSON.stringify({ ok: true, sent: 0 }), {
        headers: { "Content-Type": "application/json" }
      });
    }

    const apnsConfig = await getApnsConfig();
    const results = await Promise.all(tokens.map((token) => sendWidgetPush(token, apnsConfig, pushType)));
    const sent = results.filter((r) => r.success).length;
    const failed = results.length - sent;
    const errors = results.filter((r) => !r.success).map((r) => r.error);

    return new Response(JSON.stringify({ ok: true, sent, failed, errors, apns_host: apnsConfig.apnsHost, apns_topic: apnsConfig.bundleId, push_type: pushType }), {
      headers: { "Content-Type": "application/json" }
    });
  } catch (error) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" }
    });
  }
});
