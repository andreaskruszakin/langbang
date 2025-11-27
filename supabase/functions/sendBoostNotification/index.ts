// supabase/functions/sendBoostNotification/index.ts
// Sends push notifications when a user receives a boost
import { createClient } from "npm:@supabase/supabase-js@2.46.1";
import { SignJWT, importPKCS8 } from "npm:jose@5.2.0";

// Helper to get required env vars
function getEnv(name: string): string {
  const v = Deno.env.get(name);
  if (!v) throw new Error(`Missing env: ${name}`);
  return v;
}

const SUPABASE_URL = getEnv('SUPABASE_URL');
const SERVICE_ROLE_KEY = getEnv('SUPABASE_SERVICE_ROLE_KEY');

// Service role client to bypass RLS
const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
  auth: { autoRefreshToken: false, persistSession: false }
});

// APNs hosts
const APNS_HOST_PRODUCTION = 'api.push.apple.com';
const APNS_HOST_SANDBOX = 'api.sandbox.push.apple.com';

// APNs configuration from Vault secrets
async function getApnsConfig() {
  // Fetch secrets from Vault via RPC
  // APNS_ENVIRONMENT should be 'sandbox' or 'production' (defaults to 'sandbox' if not set)
  const { data: secrets, error: rpcError } = await admin.rpc('get_secrets', {
    secret_names: ['APNS_BUNDLE_ID', 'APNS_TEAM_ID', 'APNS_KEY_ID', 'APNS_PRIVATE_KEY', 'APNS_ENVIRONMENT']
  });

  console.log('[getApnsConfig] RPC response:', { secrets: secrets ? 'received' : null, error: rpcError?.message });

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
  // Default to sandbox for safety during development
  const environment = secrets['APNS_ENVIRONMENT'] || 'sandbox';

  if (!bundleId || !teamId || !keyId || !privateKey) {
    console.error('[getApnsConfig] Missing secrets:', {
      hasBundleId: !!bundleId,
      hasTeamId: !!teamId,
      hasKeyId: !!keyId,
      hasPrivateKey: !!privateKey
    });
    throw new Error('Missing one or more APNs secrets in Vault (APNS_BUNDLE_ID, APNS_TEAM_ID, APNS_KEY_ID, APNS_PRIVATE_KEY)');
  }

  const isSandbox = environment.toLowerCase() === 'sandbox';
  const apnsHost = isSandbox ? APNS_HOST_SANDBOX : APNS_HOST_PRODUCTION;

  console.log(`[getApnsConfig] Using APNs ${environment} environment → ${apnsHost}`);

  return { bundleId, teamId, keyId, privateKey, apnsHost };
}

// Create APNs JWT token
async function createApnsToken(teamId: string, keyId: string, privateKey: string): Promise<string> {
  // APNs requires ES256 algorithm
  const key = await importPKCS8(privateKey, 'ES256');

  const token = await new SignJWT({})
    .setProtectedHeader({ alg: 'ES256', kid: keyId })
    .setIssuer(teamId)
    .setIssuedAt()
    .sign(key);

  return token;
}

// Send push notification via APNs
async function sendApnsPush(
  deviceToken: string,
  title: string,
  body: string,
  apnsConfig: { bundleId: string; teamId: string; keyId: string; privateKey: string; apnsHost: string }
): Promise<{ success: boolean; error?: string }> {
  try {
    const jwt = await createApnsToken(apnsConfig.teamId, apnsConfig.keyId, apnsConfig.privateKey);

    // Use the configured APNs host (sandbox or production)
    const apnsUrl = `https://${apnsConfig.apnsHost}/3/device/${deviceToken}`;

    const payload = {
      aps: {
        alert: { title, body },
        sound: 'default',
        badge: 1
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
    } else {
      const errorBody = await response.text();
      console.error(`APNs error for token ${deviceToken.substring(0, 10)}...: ${response.status} ${errorBody}`);
      return { success: false, error: `${response.status}: ${errorBody}` };
    }
  } catch (error) {
    console.error(`APNs exception for token ${deviceToken.substring(0, 10)}...:`, error);
    return { success: false, error: error.message };
  }
}

// Build notification message
function buildMessage(boosterName: string, habitTitle: string, othersCount: number): { title: string; body: string } {
  let title: string;
  if (othersCount > 0) {
    title = `${boosterName} and ${othersCount} other${othersCount > 1 ? 's' : ''} boosted '${habitTitle}'`;
  } else {
    title = `${boosterName} boosted '${habitTitle}'`;
  }
  const body = "Your friends are cheering you on — take a quick photo and keep the streak moving.";
  return { title, body };
}

// Load boost context
async function loadContext(boostId: string) {
  const { data: boost, error: boostErr } = await admin
    .from('boosts')
    .select('id, user_id, booster_id, vision_id, day_key')
    .eq('id', boostId)
    .single();

  if (boostErr || !boost) {
    throw new Error(`Boost not found: ${boostErr?.message}`);
  }

  const [
    { data: booster },
    { data: habit }
  ] = await Promise.all([
    admin.from('user_profiles').select('id, "displayName"').eq('id', boost.booster_id).single(),
    boost.vision_id
      ? admin.from('habits').select('id, title').eq('id', boost.vision_id).single()
      : Promise.resolve({ data: null })
  ]);

  const { count } = await admin
    .from('boosts')
    .select('booster_id', { count: 'exact', head: true })
    .eq('user_id', boost.user_id)
    .eq('day_key', boost.day_key);

  const { data: tokens } = await admin
    .from('device_tokens')
    .select('token')
    .eq('user_id', boost.user_id);

  return {
    boost,
    boosterName: booster?.displayName || 'Someone',
    habitTitle: habit?.title || 'your habit',
    othersCount: Math.max(0, (count || 1) - 1),
    deviceTokens: tokens?.map(t => t.token) || []
  };
}

// Main handler
Deno.serve(async (req) => {
  try {
    const url = new URL(req.url);
    let boostId = url.searchParams.get('boost_id');

    if (!boostId) {
      try {
        const body = await req.json();
        boostId = body.boost_id;
      } catch { /* ignore */ }
    }

    if (!boostId) {
      return new Response(JSON.stringify({ error: 'Missing boost_id' }), {
        status: 400,
        headers: { 'Content-Type': 'application/json' }
      });
    }

    // Load context
    const ctx = await loadContext(boostId);
    const { title, body } = buildMessage(ctx.boosterName, ctx.habitTitle, ctx.othersCount);

    console.log(`[sendBoostNotification] boost=${boostId}`);
    console.log(`  → title: ${title}`);
    console.log(`  → body: ${body}`);
    console.log(`  → tokens: ${ctx.deviceTokens.length}`);

    if (ctx.deviceTokens.length === 0) {
      return new Response(JSON.stringify({
        success: true,
        message: 'No device tokens for user',
        title, body
      }), { headers: { 'Content-Type': 'application/json' } });
    }

    // Get APNs config from Vault
    const apnsConfig = await getApnsConfig();

    // Send to all device tokens
    const results = await Promise.all(
      ctx.deviceTokens.map(token => sendApnsPush(token, title, body, apnsConfig))
    );

    const successCount = results.filter(r => r.success).length;
    const failCount = results.filter(r => !r.success).length;

    console.log(`  → sent: ${successCount} success, ${failCount} failed`);

    return new Response(JSON.stringify({
      success: true,
      title,
      body,
      sent: successCount,
      failed: failCount
    }), { headers: { 'Content-Type': 'application/json' } });

  } catch (error) {
    console.error('Error in sendBoostNotification:', error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { 'Content-Type': 'application/json' }
    });
  }
});
