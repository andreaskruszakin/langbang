// supabase/functions/sendFriendRequestNotification/index.ts
// Sends push notifications when a user receives a friend request
import { createClient } from "npm:@supabase/supabase-js@2.46.1";
import { SignJWT, importPKCS8 } from "npm:jose@5.2.0";

function getEnv(name: string): string {
  const v = Deno.env.get(name);
  if (!v) throw new Error(`Missing env: ${name}`);
  return v;
}

const SUPABASE_URL = getEnv('SUPABASE_URL');
const SERVICE_ROLE_KEY = getEnv('SUPABASE_SERVICE_ROLE_KEY');

const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
  auth: { autoRefreshToken: false, persistSession: false }
});

const APNS_HOST_PRODUCTION = 'api.push.apple.com';
const APNS_HOST_SANDBOX = 'api.sandbox.push.apple.com';

async function getApnsConfig() {
  const { data: secrets, error: rpcError } = await admin.rpc('get_secrets', {
    secret_names: ['APNS_BUNDLE_ID', 'APNS_TEAM_ID', 'APNS_KEY_ID', 'APNS_PRIVATE_KEY', 'APNS_ENVIRONMENT']
  });

  if (rpcError) {
    throw new Error(`Failed to fetch secrets from Vault: ${rpcError.message}`);
  }

  if (!secrets || typeof secrets !== 'object') {
    throw new Error('get_secrets returned empty or invalid response');
  }

  const bundleId = secrets['APNS_BUNDLE_ID'];
  const teamId = secrets['APNS_TEAM_ID'];
  const keyId = secrets['APNS_KEY_ID'];
  const privateKey = secrets['APNS_PRIVATE_KEY'];
  const environment = secrets['APNS_ENVIRONMENT'] || 'sandbox';

  if (!bundleId || !teamId || !keyId || !privateKey) {
    throw new Error('Missing one or more APNs secrets in Vault (APNS_BUNDLE_ID, APNS_TEAM_ID, APNS_KEY_ID, APNS_PRIVATE_KEY)');
  }

  const isSandbox = environment.toLowerCase() === 'sandbox';
  const apnsHost = isSandbox ? APNS_HOST_SANDBOX : APNS_HOST_PRODUCTION;

  return { bundleId, teamId, keyId, privateKey, apnsHost };
}

async function createApnsToken(teamId: string, keyId: string, privateKey: string): Promise<string> {
  const key = await importPKCS8(privateKey, 'ES256');
  const token = await new SignJWT({})
    .setProtectedHeader({ alg: 'ES256', kid: keyId })
    .setIssuer(teamId)
    .setIssuedAt()
    .sign(key);
  return token;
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
        sound: 'default',
        badge
      }
    };

    const response = await fetch(apnsUrl, {
      method: 'POST',
      headers: {
        'authorization': `bearer ${jwt}`,
        'apns-topic': apnsConfig.bundleId,
        'apns-push-type': 'alert',
        'apns-priority': '10',
        'content-type': 'application/json'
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
    console.error(`APNs exception for token ${deviceToken.substring(0, 10)}...:`, error);
    return { success: false, error: error.message };
  }
}

function buildMessage(requesterName: string): { title: string; body: string } {
  return {
    title: 'Friend request',
    body: `${requesterName} wants to add you on TunnelVision.`
  };
}

async function loadContext(friendId: string) {
  const { data: friend, error: friendErr } = await admin
    .from('friends')
    .select('id, requester_id, addressee_id, status')
    .eq('id', friendId)
    .single();

  if (friendErr || !friend) {
    throw new Error(`Friend request not found: ${friendErr?.message}`);
  }

  if (friend.status !== 'pending') {
    return { skip: true };
  }

  const { data: requester } = await admin
    .from('user_profiles')
    .select('id, "displayName", username')
    .eq('id', friend.requester_id)
    .single();

  const { count } = await admin
    .from('friends')
    .select('id', { count: 'exact', head: true })
    .eq('addressee_id', friend.addressee_id)
    .eq('status', 'pending');

  const { data: tokens } = await admin
    .from('device_tokens')
    .select('token')
    .eq('user_id', friend.addressee_id);

  const requesterName = requester?.displayName || requester?.username || 'Someone';

  return {
    requesterName,
    deviceTokens: tokens?.map(t => t.token) || [],
    pendingCount: Math.max(1, count || 1)
  };
}

Deno.serve(async (req) => {
  try {
    const url = new URL(req.url);
    let friendId = url.searchParams.get('friend_id');

    if (!friendId) {
      try {
        const body = await req.json();
        friendId = body.friend_id;
      } catch {
        // ignore
      }
    }

    if (!friendId) {
      return new Response(JSON.stringify({ error: 'Missing friend_id' }), {
        status: 400,
        headers: { 'Content-Type': 'application/json' }
      });
    }

    const ctx = await loadContext(friendId);
    if ((ctx as { skip?: boolean }).skip) {
      return new Response(JSON.stringify({ success: true, skipped: true }), {
        headers: { 'Content-Type': 'application/json' }
      });
    }

    const { requesterName, deviceTokens, pendingCount } = ctx as {
      requesterName: string; deviceTokens: string[]; pendingCount: number;
    };

    const { title, body } = buildMessage(requesterName);

    if (deviceTokens.length === 0) {
      return new Response(JSON.stringify({
        success: true,
        message: 'No device tokens for user',
        title,
        body
      }), { headers: { 'Content-Type': 'application/json' } });
    }

    const apnsConfig = await getApnsConfig();

    const results = await Promise.all(
      deviceTokens.map(token => sendApnsPush(token, title, body, pendingCount, apnsConfig))
    );

    const successCount = results.filter(r => r.success).length;
    const failCount = results.filter(r => !r.success).length;

    return new Response(JSON.stringify({
      success: true,
      title,
      body,
      badge: pendingCount,
      sent: successCount,
      failed: failCount
    }), { headers: { 'Content-Type': 'application/json' } });
  } catch (error) {
    console.error('Error in sendFriendRequestNotification:', error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { 'Content-Type': 'application/json' }
    });
  }
});
