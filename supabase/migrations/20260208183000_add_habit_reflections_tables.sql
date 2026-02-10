create table if not exists public.habit_reflections (
  id uuid primary key default gen_random_uuid(),
  habit_id uuid not null references public.habits(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  question text not null,
  headline text not null,
  note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.habit_reflection_messages (
  id uuid primary key default gen_random_uuid(),
  reflection_id uuid not null references public.habit_reflections(id) on delete cascade,
  role text not null check (role in ('user', 'coach')),
  body text not null,
  order_index integer not null check (order_index >= 0),
  created_at timestamptz not null default now(),
  unique (reflection_id, order_index)
);

create index if not exists idx_habit_reflections_user_habit_created
  on public.habit_reflections (user_id, habit_id, created_at desc);

create index if not exists idx_habit_reflections_habit_created
  on public.habit_reflections (habit_id, created_at desc);

create index if not exists idx_habit_reflection_messages_reflection
  on public.habit_reflection_messages (reflection_id);

alter table public.habit_reflections enable row level security;
alter table public.habit_reflection_messages enable row level security;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_reflections'
      and policyname = 'habit_reflections_select_owner'
  ) then
    create policy habit_reflections_select_owner
      on public.habit_reflections
      for select
      to authenticated
      using ((select auth.uid()) = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_reflections'
      and policyname = 'habit_reflections_insert_owner'
  ) then
    create policy habit_reflections_insert_owner
      on public.habit_reflections
      for insert
      to authenticated
      with check (
        (select auth.uid()) = user_id
        and exists (
          select 1
          from public.habits h
          where h.id = habit_reflections.habit_id
            and h.user_id = (select auth.uid())
        )
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_reflections'
      and policyname = 'habit_reflections_update_owner'
  ) then
    create policy habit_reflections_update_owner
      on public.habit_reflections
      for update
      to authenticated
      using ((select auth.uid()) = user_id)
      with check (
        (select auth.uid()) = user_id
        and exists (
          select 1
          from public.habits h
          where h.id = habit_reflections.habit_id
            and h.user_id = (select auth.uid())
        )
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_reflections'
      and policyname = 'habit_reflections_delete_owner'
  ) then
    create policy habit_reflections_delete_owner
      on public.habit_reflections
      for delete
      to authenticated
      using ((select auth.uid()) = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_reflection_messages'
      and policyname = 'habit_reflection_messages_select_owner'
  ) then
    create policy habit_reflection_messages_select_owner
      on public.habit_reflection_messages
      for select
      to authenticated
      using (
        exists (
          select 1
          from public.habit_reflections r
          where r.id = habit_reflection_messages.reflection_id
            and r.user_id = (select auth.uid())
        )
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_reflection_messages'
      and policyname = 'habit_reflection_messages_insert_owner'
  ) then
    create policy habit_reflection_messages_insert_owner
      on public.habit_reflection_messages
      for insert
      to authenticated
      with check (
        exists (
          select 1
          from public.habit_reflections r
          where r.id = habit_reflection_messages.reflection_id
            and r.user_id = (select auth.uid())
        )
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_reflection_messages'
      and policyname = 'habit_reflection_messages_update_owner'
  ) then
    create policy habit_reflection_messages_update_owner
      on public.habit_reflection_messages
      for update
      to authenticated
      using (
        exists (
          select 1
          from public.habit_reflections r
          where r.id = habit_reflection_messages.reflection_id
            and r.user_id = (select auth.uid())
        )
      )
      with check (
        exists (
          select 1
          from public.habit_reflections r
          where r.id = habit_reflection_messages.reflection_id
            and r.user_id = (select auth.uid())
        )
      );
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'habit_reflection_messages'
      and policyname = 'habit_reflection_messages_delete_owner'
  ) then
    create policy habit_reflection_messages_delete_owner
      on public.habit_reflection_messages
      for delete
      to authenticated
      using (
        exists (
          select 1
          from public.habit_reflections r
          where r.id = habit_reflection_messages.reflection_id
            and r.user_id = (select auth.uid())
        )
      );
  end if;
end
$$;

drop trigger if exists set_updated_at_habit_reflections on public.habit_reflections;
create trigger set_updated_at_habit_reflections
before update on public.habit_reflections
for each row execute function public.set_updated_at();
