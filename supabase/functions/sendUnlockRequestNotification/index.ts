// supabase/functions/sendUnlockRequestNotification/index.ts
// Sends push notifications for unlock request events:
// - New request: notifies the approver
// - Approved/Denied: notifies the requester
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
    throw new Error('Missing one or more APNs secrets in Vault');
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
  requestId: string,
  status: string,
  title: string,
  body: string,
  badge: number,
  apnsConfig: { bundleId: string; teamId: string; keyId: string; privateKey: string; apnsHost: string }
): Promise<{ success: boolean; error?: string }> {
  const deepLink = `tunnelvision://limits/request?id=${requestId}`;

  async function sendToHost(
    host: string,
    payload: Record<string, unknown>,
    pushType: 'alert' | 'background',
    priority: '10' | '5'
  ): Promise<{ success: boolean; error?: string; shouldRetryAlternateHost?: boolean }> {
    try {
      const jwt = await createApnsToken(apnsConfig.teamId, apnsConfig.keyId, apnsConfig.privateKey);
      const apnsUrl = `https://${host}/3/device/${deviceToken}`;

      const response = await fetch(apnsUrl, {
        method: 'POST',
        headers: {
          'authorization': `bearer ${jwt}`,
          'apns-topic': apnsConfig.bundleId,
          'apns-push-type': pushType,
          'apns-priority': priority,
          'content-type': 'application/json'
        },
        body: JSON.stringify(payload)
      });

      if (response.ok) {
        return { success: true };
      }

      const errorBody = await response.text();
      console.error(`APNs error for token ${deviceToken.substring(0, 10)}... on ${host}: ${response.status} ${errorBody}`);
      return {
        success: false,
        error: `${response.status}: ${errorBody}`,
        shouldRetryAlternateHost: response.status === 400 && errorBody.includes("BadDeviceToken")
      };
    } catch (error) {
      console.error(`APNs exception for token ${deviceToken.substring(0, 10)}... on ${host}:`, error);
      return { success: false, error: error.message };
    }
  }

  async function sendWithFallback(
    payload: Record<string, unknown>,
    pushType: 'alert' | 'background',
    priority: '10' | '5'
  ): Promise<{ success: boolean; error?: string }> {
    const primaryResult = await sendToHost(apnsConfig.apnsHost, payload, pushType, priority);
    if (primaryResult.success || primaryResult.shouldRetryAlternateHost !== true) {
      return { success: primaryResult.success, error: primaryResult.error };
    }

    const alternateHost = apnsConfig.apnsHost === APNS_HOST_PRODUCTION
      ? APNS_HOST_SANDBOX
      : APNS_HOST_PRODUCTION;
    return await sendToHost(alternateHost, payload, pushType, priority);
  }

  const alertPayload = {
    aps: {
      alert: { title, body },
      sound: 'default',
      badge
    },
    type: "unlock_request",
    unlock_request_id: requestId,
    unlock_request_status: status,
    deepLink
  };

  const primaryResult = await sendWithFallback(alertPayload, 'alert', '10');
  if (status === 'approved' && primaryResult.success) {
    const backgroundPayload = {
      aps: {
        "content-available": 1
      },
      type: "unlock_request",
      unlock_request_id: requestId,
      unlock_request_status: status,
      deepLink
    };
    const backgroundResult = await sendWithFallback(backgroundPayload, 'background', '5');
    if (!backgroundResult.success) {
      return {
        success: true,
        error: `Visible notification delivered, but background unlock wake failed: ${backgroundResult.error ?? 'unknown error'}`
      };
    }
  }

  return { success: primaryResult.success, error: primaryResult.error };
}

interface UnlockRequestContext {
  targetUserId: string;
  senderName: string;
  status: string;
  timeMinutes: number;
  plea: string;
  deviceTokens: string[];
}

async function loadContext(requestId: string): Promise<UnlockRequestContext | { skip: true }> {
  const { data: unlockRequest, error: reqErr } = await admin
    .from('unlock_requests')
    .select('id, requester_id, approver_id, status, time_requested_minutes, plea_message')
    .eq('id', requestId)
    .single();

  if (reqErr || !unlockRequest) {
    throw new Error(`Unlock request not found: ${reqErr?.message}`);
  }

  const isPending = unlockRequest.status === 'pending';
  const isResolved = unlockRequest.status === 'approved' || unlockRequest.status === 'denied';

  if (!isPending && !isResolved) {
    return { skip: true };
  }

  // For pending: notify approver. For resolved: notify requester.
  const targetUserId = isPending ? unlockRequest.approver_id : unlockRequest.requester_id;
  const senderUserId = isPending ? unlockRequest.requester_id : unlockRequest.approver_id;

  const { data: sender } = await admin
    .from('user_profiles')
    .select('id, "displayName", username')
    .eq('id', senderUserId)
    .single();

  const { data: tokens } = await admin
    .from('device_tokens')
    .select('token')
    .eq('user_id', targetUserId);

  const senderName = sender?.displayName || sender?.username || 'Someone';

  return {
    targetUserId,
    senderName,
    status: unlockRequest.status,
    timeMinutes: unlockRequest.time_requested_minutes,
    plea: unlockRequest.plea_message,
    deviceTokens: [...new Set(
      (tokens ?? [])
        .map((t: { token: string }) => t.token)
        .filter((token: string) => typeof token === 'string' && token.length === 64)
    )]
  };
}

function buildMessage(ctx: UnlockRequestContext): { title: string; body: string } {
  switch (ctx.status) {
    case 'pending': {
      const pleaPreview = ctx.plea && ctx.plea.length > 0
        ? `: "${ctx.plea.substring(0, 60)}"`
        : '';
      return {
        title: 'Unlock request',
        body: `${ctx.senderName} is begging for ${ctx.timeMinutes} min of screen time${pleaPreview}`
      };
    }
    case 'approved':
      return {
        title: 'Request approved',
        body: `${ctx.senderName} approved your request for ${ctx.timeMinutes} min.`
      };
    case 'denied':
      return {
        title: 'Request denied',
        body: `${ctx.senderName} denied your screen time request.`
      };
    default:
      return { title: 'TunnelVision', body: 'You have a new update.' };
  }
}

Deno.serve(async (req) => {
  try {
    const url = new URL(req.url);
    let requestId = url.searchParams.get('unlock_request_id');

    if (!requestId) {
      try {
        const body = await req.json();
        requestId = body.unlock_request_id;
      } catch {
        // ignore
      }
    }

    if (!requestId) {
      return new Response(JSON.stringify({ error: 'Missing unlock_request_id' }), {
        status: 400,
        headers: { 'Content-Type': 'application/json' }
      });
    }

    const ctx = await loadContext(requestId);
    if ('skip' in ctx) {
      return new Response(JSON.stringify({ success: true, skipped: true }), {
        headers: { 'Content-Type': 'application/json' }
      });
    }

    const { title, body } = buildMessage(ctx);

    if (ctx.deviceTokens.length === 0) {
      return new Response(JSON.stringify({
        success: false,
        message: 'No reachable device tokens for the target user',
        title,
        body
      }), {
        status: 503,
        headers: { 'Content-Type': 'application/json' }
      });
    }

    const apnsConfig = await getApnsConfig();

    const results = await Promise.all(
      ctx.deviceTokens.map(token => sendApnsPush(token, requestId!, ctx.status, title, body, 1, apnsConfig))
    );

    const successCount = results.filter(r => r.success).length;
    const failCount = results.filter(r => !r.success).length;

    return new Response(JSON.stringify({
      success: successCount > 0,
      title,
      body,
      sent: successCount,
      failed: failCount,
      errors: results.filter(r => !r.success).map(r => r.error).filter(Boolean)
    }), {
      status: successCount > 0 ? 200 : 502,
      headers: { 'Content-Type': 'application/json' }
    });
  } catch (error) {
    console.error('Error in sendUnlockRequestNotification:', error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { 'Content-Type': 'application/json' }
    });
  }
});
