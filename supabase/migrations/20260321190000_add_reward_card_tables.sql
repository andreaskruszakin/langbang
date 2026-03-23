create table if not exists public.reward_card_states (
  user_id uuid primary key references auth.users(id) on delete cascade,
  progress_value integer not null default 0 check (progress_value >= 0),
  cooldown_until timestamptz,
  pending_quote_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.reward_quote_unlocks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  quote_id text not null,
  quote_text text not null,
  author text not null,
  field text not null,
  era text not null,
  rarity text not null check (rarity in ('common', 'rare', 'epic', 'legendary')),
  unlocked_at timestamptz not null default now(),
  unique (user_id, quote_id)
);

create index if not exists idx_reward_quote_unlocks_user_unlocked
  on public.reward_quote_unlocks (user_id, unlocked_at desc);

alter table public.reward_card_states enable row level security;
alter table public.reward_quote_unlocks enable row level security;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'reward_card_states'
      and policyname = 'reward_card_states_select_owner'
  ) then
    create policy reward_card_states_select_owner
      on public.reward_card_states
      for select
      to authenticated
      using ((select auth.uid()) = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'reward_card_states'
      and policyname = 'reward_card_states_insert_owner'
  ) then
    create policy reward_card_states_insert_owner
      on public.reward_card_states
      for insert
      to authenticated
      with check ((select auth.uid()) = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'reward_card_states'
      and policyname = 'reward_card_states_update_owner'
  ) then
    create policy reward_card_states_update_owner
      on public.reward_card_states
      for update
      to authenticated
      using ((select auth.uid()) = user_id)
      with check ((select auth.uid()) = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'reward_card_states'
      and policyname = 'reward_card_states_delete_owner'
  ) then
    create policy reward_card_states_delete_owner
      on public.reward_card_states
      for delete
      to authenticated
      using ((select auth.uid()) = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'reward_quote_unlocks'
      and policyname = 'reward_quote_unlocks_select_owner'
  ) then
    create policy reward_quote_unlocks_select_owner
      on public.reward_quote_unlocks
      for select
      to authenticated
      using ((select auth.uid()) = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'reward_quote_unlocks'
      and policyname = 'reward_quote_unlocks_insert_owner'
  ) then
    create policy reward_quote_unlocks_insert_owner
      on public.reward_quote_unlocks
      for insert
      to authenticated
      with check ((select auth.uid()) = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'reward_quote_unlocks'
      and policyname = 'reward_quote_unlocks_update_owner'
  ) then
    create policy reward_quote_unlocks_update_owner
      on public.reward_quote_unlocks
      for update
      to authenticated
      using ((select auth.uid()) = user_id)
      with check ((select auth.uid()) = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'reward_quote_unlocks'
      and policyname = 'reward_quote_unlocks_delete_owner'
  ) then
    create policy reward_quote_unlocks_delete_owner
      on public.reward_quote_unlocks
      for delete
      to authenticated
      using ((select auth.uid()) = user_id);
  end if;
end
$$;

drop trigger if exists set_updated_at_reward_card_states on public.reward_card_states;
create trigger set_updated_at_reward_card_states
before update on public.reward_card_states
for each row execute function public.set_updated_at();
