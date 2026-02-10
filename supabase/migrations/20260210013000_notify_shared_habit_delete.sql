-- Notify buddy participant when a shared habit is deleted by the owner.
-- This trigger is best-effort and must never block habit deletion.

CREATE OR REPLACE FUNCTION public.notify_shared_habit_deleted()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_catalog', 'extensions'
AS $$
declare
  fn_url text;
  svc_key text;
  buddy_user_id uuid;
  full_url text;
  payload text;
  resp json;
begin
  select hb.buddy_user_id
    into buddy_user_id
  from public.habit_buddies hb
  where hb.habit_id = old.id
  limit 1;

  if buddy_user_id is null then
    return old;
  end if;

  fn_url := current_setting('supabase.functions.url', true);
  svc_key := current_setting('supabase.functions.service_role_key', true);

  if fn_url is null or fn_url = '' then
    raise warning 'supabase.functions.url is not set; skipping shared habit delete notification';
    return old;
  end if;

  full_url := fn_url || '/sendSharedHabitEndedNotification';
  payload := json_build_object(
    'habit_id', old.id::text,
    'owner_user_id', old.user_id::text,
    'buddy_user_id', buddy_user_id::text,
    'habit_title', old.title
  )::text;

  begin
    select extensions.http_request(
      'POST',
      full_url,
      json_build_object(
        'Authorization', 'Bearer ' || coalesce(svc_key, ''),
        'Content-Type', 'application/json'
      ),
      payload
    )
    into resp;
  exception
    when others then
      raise warning 'shared habit delete notification failed for habit %: %', old.id, SQLERRM;
  end;

  return old;
end;
$$;

ALTER FUNCTION public.notify_shared_habit_deleted() OWNER TO postgres;

DROP TRIGGER IF EXISTS on_shared_habit_delete_notify ON public.habits;
CREATE TRIGGER on_shared_habit_delete_notify
BEFORE DELETE ON public.habits
FOR EACH ROW
EXECUTE FUNCTION public.notify_shared_habit_deleted();

REVOKE ALL ON FUNCTION public.notify_shared_habit_deleted() FROM PUBLIC;
GRANT ALL ON FUNCTION public.notify_shared_habit_deleted() TO anon;
GRANT ALL ON FUNCTION public.notify_shared_habit_deleted() TO authenticated;
GRANT ALL ON FUNCTION public.notify_shared_habit_deleted() TO service_role;
