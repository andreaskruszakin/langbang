create table if not exists public.habit_health_links (
  habit_id uuid primary key references public.habits(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  metric text not null check (
    metric in (
      'step_count',
      'distance_walking_running',
      'distance_cycling',
      'distance_swimming',
      'distance_rowing',
      'flights_climbed',
      'active_energy_burned',
      'exercise_minutes',
      'mindful_minutes',
      'sleep_hours',
      'dietary_water'
    )
  ),
  source text not null default 'apple_health',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_habit_health_links_user_id
  on public.habit_health_links (user_id);

create index if not exists idx_habit_health_links_metric
  on public.habit_health_links (metric);

alter table public.habit_health_links enable row level security;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_health_links'
      and policyname = 'habit_health_links_select_owner'
  ) then
    create policy habit_health_links_select_owner
      on public.habit_health_links
      for select
      to authenticated
      using (
        (select auth.uid()) = user_id
        and exists (
          select 1
          from public.habits h
          where h.id = habit_health_links.habit_id
            and h.user_id = (select auth.uid())
        )
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_health_links'
      and policyname = 'habit_health_links_insert_owner'
  ) then
    create policy habit_health_links_insert_owner
      on public.habit_health_links
      for insert
      to authenticated
      with check (
        (select auth.uid()) = user_id
        and exists (
          select 1
          from public.habits h
          where h.id = habit_health_links.habit_id
            and h.user_id = (select auth.uid())
        )
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_health_links'
      and policyname = 'habit_health_links_update_owner'
  ) then
    create policy habit_health_links_update_owner
      on public.habit_health_links
      for update
      to authenticated
      using (
        (select auth.uid()) = user_id
      )
      with check (
        (select auth.uid()) = user_id
        and exists (
          select 1
          from public.habits h
          where h.id = habit_health_links.habit_id
            and h.user_id = (select auth.uid())
        )
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_health_links'
      and policyname = 'habit_health_links_delete_owner'
  ) then
    create policy habit_health_links_delete_owner
      on public.habit_health_links
      for delete
      to authenticated
      using ((select auth.uid()) = user_id);
  end if;
end
$$;

drop trigger if exists set_updated_at_habit_health_links on public.habit_health_links;
create trigger set_updated_at_habit_health_links
before update on public.habit_health_links
for each row execute function public.set_updated_at();

