// supabase/functions/sendBuddyInviteNotification/index.ts
// Sends push notifications when a user receives a buddy-up invite
import { createClient } from "npm:@supabase/supabase-js@2.46.1";
import { SignJWT, importPKCS8 } from "npm:jose@5.2.0";

function getEnv(name: string): string {
  const v = Deno.env.get(name);
  if (!v) throw new Error(`Missing env: ${name}`);
  return v;
}

const SUPABASE_URL = getEnv("SUPABASE_URL");
const SERVICE_ROLE_KEY = getEnv("SUPABASE_SERVICE_ROLE_KEY");

const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
  auth: { autoRefreshToken: false, persistSession: false }
});

const APNS_HOST_PRODUCTION = "api.push.apple.com";
const APNS_HOST_SANDBOX = "api.sandbox.push.apple.com";

async function getApnsConfig() {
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
  const environment = secrets["APNS_ENVIRONMENT"] || "sandbox";

  if (!bundleId || !teamId || !keyId || !privateKey) {
    throw new Error("Missing one or more APNs secrets in Vault (APNS_BUNDLE_ID, APNS_TEAM_ID, APNS_KEY_ID, APNS_PRIVATE_KEY)");
  }

  const isSandbox = environment.toLowerCase() === "sandbox";
  const apnsHost = isSandbox ? APNS_HOST_SANDBOX : APNS_HOST_PRODUCTION;

  return { bundleId, teamId, keyId, privateKey, apnsHost };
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
  apnsConfig: { bundleId: string; teamId: string; keyId: string; privateKey: string; apnsHost: string }
): Promise<{ success: boolean; error?: string }> {
  try {
    const jwt = await createApnsToken(apnsConfig.teamId, apnsConfig.keyId, apnsConfig.privateKey);
    const apnsUrl = `https://${apnsConfig.apnsHost}/3/device/${deviceToken}`;

    const payload = {
      aps: {
        alert: { title, body },
        sound: "default",
        badge
      }
    };

    const response = await fetch(apnsUrl, {
      method: "POST",
      headers: {
        authorization: `bearer ${jwt}`,
        "apns-topic": apnsConfig.bundleId,
        "apns-push-type": "alert",
        "apns-priority": "10",
        "content-type": "application/json"
      },
      body: JSON.stringify(payload)
    });

    if (response.ok) {
      return { success: true };
    }

    const errorBody = await response.text();
    console.error(`APNs error for token ${deviceToken.substring(0, 10)}...: ${response.status} ${errorBody}`);
    return { success: false, error: `${response.status}: ${errorBody}` };
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error(`APNs exception for token ${deviceToken.substring(0, 10)}...:`, message);
    return { success: false, error: message };
  }
}

function buildMessage(inviterName: string, habitTitle: string): { title: string; body: string } {
  return {
    title: "Buddy up request",
    body: `${inviterName} invited you to buddy up on ${habitTitle}.`
  };
}

async function loadContext(inviteId: string) {
  const { data: invite, error: inviteErr } = await admin
    .from("habit_buddy_invites")
    .select("id, habit_id, inviter_user_id, invitee_user_id, status")
    .eq("id", inviteId)
    .single();

  if (inviteErr || !invite) {
    throw new Error(`Buddy invite not found: ${inviteErr?.message}`);
  }

  if (invite.status !== "pending") {
    return { skip: true };
  }

  const [{ data: inviter }, { data: habit }, { count: pendingBuddyCount }, { count: pendingFriendCount }, { data: tokens }] = await Promise.all([
    admin
      .from("user_profiles")
      .select('id, "displayName", username')
      .eq("id", invite.inviter_user_id)
      .single(),
    admin
      .from("habits")
      .select("id, title")
      .eq("id", invite.habit_id)
      .single(),
    admin
      .from("habit_buddy_invites")
      .select("id", { count: "exact", head: true })
      .eq("invitee_user_id", invite.invitee_user_id)
      .eq("status", "pending"),
    admin
      .from("friends")
      .select("id", { count: "exact", head: true })
      .eq("addressee_id", invite.invitee_user_id)
      .eq("status", "pending"),
    admin
      .from("device_tokens")
      .select("token")
      .eq("user_id", invite.invitee_user_id)
  ]);

  const inviterName = inviter?.displayName || inviter?.username || "Someone";
  const habitTitle = habit?.title || "your habit";
  const buddyCount = Math.max(1, pendingBuddyCount || 1);
  const friendCount = Math.max(0, pendingFriendCount || 0);

  return {
    inviterName,
    habitTitle,
    deviceTokens: tokens?.map((t) => t.token) || [],
    badgeCount: buddyCount + friendCount
  };
}

Deno.serve(async (req) => {
  try {
    const url = new URL(req.url);
    let inviteId = url.searchParams.get("invite_id");

    if (!inviteId) {
      try {
        const body = await req.json();
        inviteId = body.invite_id;
      } catch {
        // ignore
      }
    }

    if (!inviteId) {
      return new Response(JSON.stringify({ error: "Missing invite_id" }), {
        status: 400,
        headers: { "Content-Type": "application/json" }
      });
    }

    const ctx = await loadContext(inviteId);
    if ((ctx as { skip?: boolean }).skip) {
      return new Response(JSON.stringify({ success: true, skipped: true }), {
        headers: { "Content-Type": "application/json" }
      });
    }

    const { inviterName, habitTitle, deviceTokens, badgeCount } = ctx as {
      inviterName: string;
      habitTitle: string;
      deviceTokens: string[];
      badgeCount: number;
    };

    const { title, body } = buildMessage(inviterName, habitTitle);

    if (deviceTokens.length === 0) {
      return new Response(JSON.stringify({
        success: true,
        message: "No device tokens for user",
        title,
        body,
        badge: badgeCount
      }), {
        headers: { "Content-Type": "application/json" }
      });
    }

    const apnsConfig = await getApnsConfig();

    const results = await Promise.all(
      deviceTokens.map((token) => sendApnsPush(token, title, body, badgeCount, apnsConfig))
    );

    const successCount = results.filter((r) => r.success).length;
    const failCount = results.filter((r) => !r.success).length;

    return new Response(JSON.stringify({
      success: true,
      title,
      body,
      badge: badgeCount,
      sent: successCount,
      failed: failCount
    }), {
      headers: { "Content-Type": "application/json" }
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error("Error in sendBuddyInviteNotification:", message);
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { "Content-Type": "application/json" }
    });
  }
});
