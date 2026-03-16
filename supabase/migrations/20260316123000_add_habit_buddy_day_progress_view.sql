CREATE OR REPLACE VIEW public.v_habit_buddy_day_progress
WITH (security_invoker = true)
AS
WITH actor_habits AS (
    SELECT h.id AS habit_id, h.user_id AS owner_user_id
    FROM public.habits h
    LEFT JOIN public.habit_buddies hb
      ON hb.habit_id = h.id
    WHERE h.user_id = auth.uid()
       OR hb.buddy_user_id = auth.uid()
), owner_rows AS (
    SELECT
        o.habit_id,
        ah.owner_user_id AS user_id,
        o.day_key,
        COALESCE(hp.completed, false) AS completed,
        COALESCE(hp.is_skipped, false) AS is_skipped
    FROM actor_habits ah
    JOIN public.habit_occurrences o
      ON o.habit_id = ah.habit_id
    LEFT JOIN public.habit_progress hp
      ON hp.occurrence_id = o.id
), buddy_rows AS (
    SELECT
        bp.habit_id,
        bp.user_id,
        bp.day_key,
        bp.completed,
        bp.is_skipped
    FROM public.habit_buddy_progress bp
    JOIN actor_habits ah
      ON ah.habit_id = bp.habit_id
)
SELECT habit_id, user_id, day_key, completed, is_skipped
FROM owner_rows
UNION ALL
SELECT habit_id, user_id, day_key, completed, is_skipped
FROM buddy_rows;

GRANT SELECT ON TABLE public.v_habit_buddy_day_progress TO anon;
GRANT SELECT ON TABLE public.v_habit_buddy_day_progress TO authenticated;
GRANT SELECT ON TABLE public.v_habit_buddy_day_progress TO service_role;
