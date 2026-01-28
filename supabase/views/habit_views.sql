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
  coalesce(array_agg(hrd.dow order by hrd.dow) filter (where hrd.dow is not null), '{}'::int2[]) as recurrence_days,
  htg.goal_value,
  htg.goal_unit
from public.habits h
left join public.habit_recurrences hr on hr.habit_id = h.id
left join public.habit_recurrence_days hrd on hrd.habit_id = h.id
left join public.habit_track_goal htg on htg.habit_id = h.id
group by h.id, h.user_id, h.habit_type, h.timezone, h.created_at, hr.frequency, htg.goal_value, htg.goal_unit;

create or replace view public.v_habits_full
with (security_invoker = true) as
select
  h.id,
  h.user_id,
  h.title,
  h.emoji,
  h.habit_type,
  h.timezone,
  h.visibility,
  h.vision_group_id,
  h.created_at,
  h.updated_at,
  hs.from_time as schedule_from_time,
  hs.to_time as schedule_to_time,
  ht.duration_seconds as timer_duration_seconds,
  htg.goal_value as track_goal_value,
  htg.goal_unit as track_goal_unit,
  hr.frequency as recurrence_frequency,
  coalesce(
    (select array_agg(dow order by dow) from public.habit_recurrence_days d where d.habit_id = h.id),
    '{}'::int2[]
  ) as recurrence_days,
  coalesce(
    (select jsonb_agg(jsonb_build_object('id', r.id, 'at_time', r.at_time, 'enabled', r.enabled) order by r.at_time)
     from public.habit_reminders r where r.habit_id = h.id),
    '[]'::jsonb
  ) as reminders
from public.habits h
left join public.habit_schedule hs on hs.habit_id = h.id
left join public.habit_timer ht on ht.habit_id = h.id
left join public.habit_track_goal htg on htg.habit_id = h.id
left join public.habit_recurrences hr on hr.habit_id = h.id;

create or replace view public.v_habits_full_with_blocks
with (security_invoker = true) as
select
  vf.*,
  coalesce(
    (select jsonb_agg(
        jsonb_build_object(
          'id', b.id,
          'habit_id', b.habit_id,
          'item_type', b.item_type,
          'identifiers', b.identifiers,
          'active', b.active,
          'created_at', b.created_at,
          'updated_at', b.updated_at
        )
     )
     from public.habit_blocks b
     where b.habit_id = vf.id),
    '[]'::jsonb
  ) as blocks
from public.v_habits_full vf;
