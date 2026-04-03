create or replace function public.delete_expired_posts()
returns void
language plpgsql
security definer
set search_path = 'public', 'pg_temp'
as $$
begin
  return;
end;
$$;

create or replace function public.get_day_streak(user_uuid uuid)
returns table(day_streak integer)
language plpgsql
security definer
set search_path = 'public'
as $$
declare
  d date := (now() at time zone 'utc')::date;
  streak integer := 0;
begin
  loop
    exit when not exists (
      select 1
      from public.habit_occurrences o
      join public.habit_progress hp on hp.occurrence_id = o.id
      join public.habits h on h.id = o.habit_id
      where h.user_id = user_uuid
        and o.day_key = d
        and hp.completed = true
        and coalesce(hp.is_skipped, false) = false
    );

    streak := streak + 1;
    d := d - 1;
  end loop;

  return query select streak;
end;
$$;

create or replace function public.habits_done_today(user_uuid uuid)
returns table(habits_done_today integer)
language sql
security definer
set search_path = 'public'
as $$
with today as (
  select (now() at time zone 'utc')::date as d
)
select count(distinct o.habit_id)::int as habits_done_today
from public.habit_occurrences o
join public.habit_progress hp on hp.occurrence_id = o.id
join public.habits h on h.id = o.habit_id
join today t on o.day_key = t.d
where h.user_id = user_uuid
  and hp.completed = true
  and coalesce(hp.is_skipped, false) = false;
$$;

drop table if exists public.comments;
drop table if exists public.likes;
drop table if exists public.posts;
