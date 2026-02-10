-- Trigger push notifications for incoming buddy-up invites.

CREATE OR REPLACE FUNCTION public.notify_habit_buddy_invite_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_catalog', 'extensions'
AS $$
declare
  fn_url text;
  svc_key text;
  full_url text;
  resp json;
begin
  fn_url := current_setting('supabase.functions.url', true);
  svc_key := current_setting('supabase.functions.service_role_key', true);

  if fn_url is null or fn_url = '' then
    raise warning 'supabase.functions.url is not set; skipping notification';
    return new;
  end if;

  full_url := fn_url || '/sendBuddyInviteNotification?invite_id=' || new.id::text;

  select extensions.http_request(
    'POST',
    full_url,
    json_build_object(
      'Authorization', 'Bearer ' || coalesce(svc_key, ''),
      'Content-Type', 'application/json'
    ),
    '{}'
  )
  into resp;

  return new;
end;
$$;

ALTER FUNCTION public.notify_habit_buddy_invite_insert() OWNER TO postgres;

DROP TRIGGER IF EXISTS on_habit_buddy_invite_insert ON public.habit_buddy_invites;
CREATE TRIGGER on_habit_buddy_invite_insert
AFTER INSERT ON public.habit_buddy_invites
FOR EACH ROW
WHEN (new.status = 'pending'::text)
EXECUTE FUNCTION public.notify_habit_buddy_invite_insert();

DROP TRIGGER IF EXISTS on_habit_buddy_invite_update_pending ON public.habit_buddy_invites;
CREATE TRIGGER on_habit_buddy_invite_update_pending
AFTER UPDATE ON public.habit_buddy_invites
FOR EACH ROW
WHEN (new.status = 'pending'::text AND old.status IS DISTINCT FROM 'pending'::text)
EXECUTE FUNCTION public.notify_habit_buddy_invite_insert();

REVOKE ALL ON FUNCTION public.notify_habit_buddy_invite_insert() FROM PUBLIC;
GRANT ALL ON FUNCTION public.notify_habit_buddy_invite_insert() TO anon;
GRANT ALL ON FUNCTION public.notify_habit_buddy_invite_insert() TO authenticated;
GRANT ALL ON FUNCTION public.notify_habit_buddy_invite_insert() TO service_role;
