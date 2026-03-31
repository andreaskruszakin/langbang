import { createClient } from "npm:@supabase/supabase-js@2.46.1";

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) {
    throw new Error(`Missing env: ${name}`);
  }
  return value;
}

const SUPABASE_URL = requiredEnv("SUPABASE_URL");
const SERVICE_ROLE_KEY = requiredEnv("SUPABASE_SERVICE_ROLE_KEY");

const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
  auth: { autoRefreshToken: false, persistSession: false },
});

type StorageListRow = {
  name: string;
};

async function removeObjectPaths(bucketId: string, paths: string[]): Promise<void> {
  if (paths.length === 0) return;

  for (let i = 0; i < paths.length; i += 100) {
    const chunk = paths.slice(i, i + 100);
    const { error } = await admin.storage.from(bucketId).remove(chunk);
    if (error) {
      throw new Error(`Failed to remove storage objects in bucket ${bucketId}: ${error.message}`);
    }
  }
}

async function removeKnownStorageObjects(userId: string): Promise<void> {
  // Keep cleanup path-based. Avoid querying storage schema via PostgREST.
  const bucketCandidates = ["profiles", "avatars"];
  const folder = `${userId}/avatars`;
  const pageSize = 100;

  for (const bucketId of bucketCandidates) {
    let offset = 0;
    const paths: string[] = [];

    while (true) {
      const { data, error } = await admin.storage.from(bucketId).list(folder, {
        limit: pageSize,
        offset,
        sortBy: { column: "name", order: "asc" },
      });

      if (error) {
        const message = error.message.toLowerCase();
        const missingBucket =
          message.includes("bucket") ||
          message.includes("not found") ||
          message.includes("does not exist");

        if (missingBucket) break;

        throw new Error(`Failed to list storage objects in bucket ${bucketId}: ${error.message}`);
      }

      const rows = (data ?? []) as StorageListRow[];
      if (rows.length === 0) break;

      for (const row of rows) {
        paths.push(`${folder}/${row.name}`);
      }

      if (rows.length < pageSize) break;
      offset += pageSize;
    }

    await removeObjectPaths(bucketId, paths);
  }
}

async function removeNonCascadeRows(userId: string): Promise<void> {
  const { error: friendsError } = await admin
    .from("friends")
    .delete()
    .or(`requester_id.eq.${userId},addressee_id.eq.${userId}`);
  if (friendsError) {
    throw new Error(`Failed to delete friends: ${friendsError.message}`);
  }

  const { error: postsError } = await admin
    .from("posts")
    .delete()
    .eq("user_id", userId);
  if (postsError) {
    throw new Error(`Failed to delete posts: ${postsError.message}`);
  }

  const { error: habitsError } = await admin
    .from("habits")
    .delete()
    .eq("user_id", userId);
  if (habitsError) {
    throw new Error(`Failed to delete habits: ${habitsError.message}`);
  }

  const { error: inventoryError } = await admin
    .from("offer_code_inventory")
    .update({ assigned_user_id: null, assigned_at: null })
    .eq("assigned_user_id", userId);
  if (inventoryError) {
    throw new Error(`Failed to clear assigned offer codes: ${inventoryError.message}`);
  }
}

async function deleteAuthUser(userId: string): Promise<void> {
  let { error: deleteUserError } = await admin.auth.admin.deleteUser(userId);

  // If storage ownership blocks deletion, clean known app paths and retry once.
  if (deleteUserError?.message?.toLowerCase().includes("owner")) {
    await removeKnownStorageObjects(userId);
    ({ error: deleteUserError } = await admin.auth.admin.deleteUser(userId));
  }

  if (deleteUserError) {
    throw new Error(`Failed to delete auth user: ${deleteUserError.message}`);
  }
}

Deno.serve(async (req) => {
  if (req.method !== "DELETE" && req.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) {
    return json({ error: "Missing authorization header" }, 401);
  }

  const bearerPrefix = "Bearer ";
  if (!authHeader.startsWith(bearerPrefix)) {
    return json({ error: "Invalid authorization header" }, 401);
  }

  const accessToken = authHeader.slice(bearerPrefix.length);
  const {
    data: { user },
    error: userError,
  } = await admin.auth.getUser(accessToken);

  if (userError || !user) {
    return json({ error: "Invalid session token" }, 401);
  }

  try {
    await deleteAuthUser(user.id);

    try {
      await removeNonCascadeRows(user.id);
      await removeKnownStorageObjects(user.id);
    } catch (cleanupError) {
      const cleanupMessage =
        cleanupError instanceof Error ? cleanupError.message : "Unknown cleanup error";
      console.error("deleteAccount cleanup failed after auth deletion", {
        userId: user.id,
        message: cleanupMessage,
      });

      return json({
        success: true,
        message: "Account deleted",
        cleanupPending: true,
      });
    }

    return json({ success: true, message: "Account deleted" });
  } catch (error) {
    const message = error instanceof Error ? error.message : "Unknown account deletion error";
    console.error("deleteAccount failed", { userId: user.id, message });
    return json({ success: false, error: "Account deletion failed. Please try again." }, 500);
  }
});
