create table if not exists public.revenuecat_premium_sync_state (
  user_id uuid primary key,
  last_event_id text,
  last_event_at_ms bigint not null default 0,
  is_premium boolean not null default false,
  updated_at timestamptz not null default now()
);

revoke all on public.revenuecat_premium_sync_state from anon, authenticated;

drop trigger if exists set_updated_at_revenuecat_premium_sync_state on public.revenuecat_premium_sync_state;
create trigger set_updated_at_revenuecat_premium_sync_state
before update on public.revenuecat_premium_sync_state
for each row execute function public.set_updated_at();

create or replace function public.apply_revenuecat_premium_status(
  p_user_id uuid,
  p_is_premium boolean,
  p_event_id text,
  p_event_at_ms bigint
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing public.revenuecat_premium_sync_state%rowtype;
  v_event_at_ms bigint := greatest(coalesce(p_event_at_ms, 0), 0);
begin
  if p_user_id is null then
    return false;
  end if;

  select *
  into v_existing
  from public.revenuecat_premium_sync_state
  where user_id = p_user_id
  for update;

  if found then
    if p_event_id is not null and v_existing.last_event_id = p_event_id then
      return false;
    end if;

    if v_event_at_ms < v_existing.last_event_at_ms then
      return false;
    end if;

    if v_event_at_ms = v_existing.last_event_at_ms
       and v_existing.is_premium = p_is_premium then
      return false;
    end if;

    update public.revenuecat_premium_sync_state
    set last_event_id = p_event_id,
        last_event_at_ms = v_event_at_ms,
        is_premium = p_is_premium
    where user_id = p_user_id;
  else
    insert into public.revenuecat_premium_sync_state (
      user_id,
      last_event_id,
      last_event_at_ms,
      is_premium
    ) values (
      p_user_id,
      p_event_id,
      v_event_at_ms,
      p_is_premium
    );
  end if;

  update public.user_profiles
  set is_premium = p_is_premium
  where id = p_user_id;

  return true;
end;
$$;

revoke all on function public.apply_revenuecat_premium_status(uuid, boolean, text, bigint) from public, anon, authenticated;
grant execute on function public.apply_revenuecat_premium_status(uuid, boolean, text, bigint) to service_role;
