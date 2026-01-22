-- Migration: batch_ensure_occurrences
-- Creates a function to batch-create habit occurrences for multiple days.
-- This dramatically improves cold-start performance by reducing N network calls to 1.

-- Function: ensure_habit_occurrences
-- Creates missing occurrences for all habits for a date range in a single call.
-- Returns the number of occurrences created.
CREATE OR REPLACE FUNCTION public.ensure_habit_occurrences(
    p_start_date DATE,
    p_end_date DATE
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    created_count INTEGER := 0;
    user_id UUID;
BEGIN
    -- Get the current user
    user_id := auth.uid();
    IF user_id IS NULL THEN
        RAISE EXCEPTION 'not authenticated' USING errcode = '42501';
    END IF;
    
    -- Batch insert missing occurrences for all user habits and all days in range.
    -- Uses ON CONFLICT DO NOTHING to skip existing occurrences.
    -- This is much faster than individual inserts from the client.
    WITH date_range AS (
        SELECT generate_series(p_start_date, p_end_date, '1 day'::interval)::date AS day_key
    ),
    user_habits AS (
        SELECT h.id AS habit_id
        FROM habits h
        WHERE h.user_id = user_id
    ),
    to_insert AS (
        SELECT uh.habit_id, dr.day_key
        FROM user_habits uh
        CROSS JOIN date_range dr
        WHERE NOT EXISTS (
            SELECT 1 FROM habit_occurrences ho
            WHERE ho.habit_id = uh.habit_id AND ho.day_key = dr.day_key
        )
    )
    INSERT INTO habit_occurrences (habit_id, day_key)
    SELECT habit_id, day_key FROM to_insert
    ON CONFLICT (habit_id, day_key) DO NOTHING;
    
    GET DIAGNOSTICS created_count = ROW_COUNT;
    
    RETURN created_count;
END;
$$;

-- Grant execute to authenticated users
GRANT EXECUTE ON FUNCTION public.ensure_habit_occurrences(DATE, DATE) TO authenticated;

-- Add comment for documentation
COMMENT ON FUNCTION public.ensure_habit_occurrences IS 
'Batch-creates missing habit occurrences for all user habits within a date range. 
Returns the number of occurrences created. Used for cold-start optimization.';
