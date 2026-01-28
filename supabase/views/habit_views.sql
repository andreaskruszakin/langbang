-- Views to reduce multi-call joins in habit/feed repositories.

create or replace view public.v_habit_occurrences_progress
with (security_invoker = true) as
select
  ho.id,
  ho.habit_id,
  h.user_id,
  ho.day_key,
  ho.start_at,
  ho.end_at,
  ho.updated_at,
  hp.id as progress_id,
  hp.value,
  hp.unit,
  hp.completed,
  hp.is_skipped,
  hp.completed_at,
  hp.updated_at as progress_updated_at
from public.habit_occurrences ho
join public.habits h on h.id = ho.habit_id
left join public.habit_progress hp on hp.occurrence_id = ho.id;

create or replace view public.v_habit_summaries
with (security_invoker = true) as
select
  h.id,
  h.user_id,
  h.habit_type,
  h.timezone,
  h.created_at,
  hr.frequency as recurrence_frequency,
  coalesce(array_agg(hrd.dow order by hrd.dow) filter (where hrd.dow is not null), '{}') as recurrence_days,
  htg.goal_value,
  htg.goal_unit
from public.habits h
left join public.habit_recurrences hr on hr.habit_id = h.id
left join public.habit_recurrence_days hrd on hrd.habit_id = h.id
left join public.habit_track_goal htg on htg.habit_id = h.id
group by h.id, h.user_id, h.habit_type, h.timezone, h.created_at, hr.frequency, htg.goal_value, htg.goal_unit;
