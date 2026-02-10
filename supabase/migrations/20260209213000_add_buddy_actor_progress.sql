-- Buddy progress per participant + actor-scoped occurrence/progress access

CREATE TABLE IF NOT EXISTS public.habit_buddy_progress (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    habit_id uuid NOT NULL,
    user_id uuid NOT NULL,
    day_key date NOT NULL,
    value numeric NOT NULL DEFAULT 0,
    unit public.progress_unit NOT NULL DEFAULT 'percent',
    completed boolean NOT NULL DEFAULT false,
    completed_at timestamptz,
    is_skipped boolean NOT NULL DEFAULT false,
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT habit_buddy_progress_pkey PRIMARY KEY (id),
    CONSTRAINT habit_buddy_progress_habit_user_day_uidx UNIQUE (habit_id, user_id, day_key),
    CONSTRAINT habit_buddy_progress_habit_id_fkey FOREIGN KEY (habit_id) REFERENCES public.habits(id) ON DELETE CASCADE,
    CONSTRAINT habit_buddy_progress_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE,
    CONSTRAINT habit_buddy_progress_value_check CHECK (value >= 0)
);

CREATE INDEX IF NOT EXISTS idx_habit_buddy_progress_habit_day
    ON public.habit_buddy_progress (habit_id, day_key);

CREATE INDEX IF NOT EXISTS idx_habit_buddy_progress_user_day
    ON public.habit_buddy_progress (user_id, day_key);

DROP TRIGGER IF EXISTS set_updated_at_habit_buddy_progress ON public.habit_buddy_progress;
CREATE TRIGGER set_updated_at_habit_buddy_progress
    BEFORE UPDATE ON public.habit_buddy_progress
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.habit_buddy_progress ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS habit_buddy_progress_select_participants ON public.habit_buddy_progress;
CREATE POLICY habit_buddy_progress_select_participants
    ON public.habit_buddy_progress
    FOR SELECT
    TO authenticated
    USING (
        EXISTS (
            SELECT 1
            FROM public.habits h
            WHERE h.id = habit_buddy_progress.habit_id
              AND h.user_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1
            FROM public.habit_buddies hb
            WHERE hb.habit_id = habit_buddy_progress.habit_id
              AND hb.buddy_user_id = auth.uid()
        )
    );

DROP POLICY IF EXISTS habit_buddy_progress_insert_self ON public.habit_buddy_progress;
CREATE POLICY habit_buddy_progress_insert_self
    ON public.habit_buddy_progress
    FOR INSERT
    TO authenticated
    WITH CHECK (
        user_id = auth.uid()
        AND (
            EXISTS (
                SELECT 1
                FROM public.habits h
                WHERE h.id = habit_buddy_progress.habit_id
                  AND h.user_id = auth.uid()
            )
            OR EXISTS (
                SELECT 1
                FROM public.habit_buddies hb
                WHERE hb.habit_id = habit_buddy_progress.habit_id
                  AND hb.buddy_user_id = auth.uid()
            )
        )
    );

DROP POLICY IF EXISTS habit_buddy_progress_update_self ON public.habit_buddy_progress;
CREATE POLICY habit_buddy_progress_update_self
    ON public.habit_buddy_progress
    FOR UPDATE
    TO authenticated
    USING (
        user_id = auth.uid()
        AND (
            EXISTS (
                SELECT 1
                FROM public.habits h
                WHERE h.id = habit_buddy_progress.habit_id
                  AND h.user_id = auth.uid()
            )
            OR EXISTS (
                SELECT 1
                FROM public.habit_buddies hb
                WHERE hb.habit_id = habit_buddy_progress.habit_id
                  AND hb.buddy_user_id = auth.uid()
            )
        )
    )
    WITH CHECK (
        user_id = auth.uid()
        AND (
            EXISTS (
                SELECT 1
                FROM public.habits h
                WHERE h.id = habit_buddy_progress.habit_id
                  AND h.user_id = auth.uid()
            )
            OR EXISTS (
                SELECT 1
                FROM public.habit_buddies hb
                WHERE hb.habit_id = habit_buddy_progress.habit_id
                  AND hb.buddy_user_id = auth.uid()
            )
        )
    );

DROP POLICY IF EXISTS habit_buddy_progress_delete_self ON public.habit_buddy_progress;
CREATE POLICY habit_buddy_progress_delete_self
    ON public.habit_buddy_progress
    FOR DELETE
    TO authenticated
    USING (user_id = auth.uid());

CREATE OR REPLACE FUNCTION public.upsert_habit_progress_actor(
    p_habit_id uuid,
    p_day_key text,
    p_value double precision,
    p_unit text,
    p_completed boolean,
    p_is_skipped boolean DEFAULT false
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
    actor_id uuid := auth.uid();
    dk date := p_day_key::date;
    occ_id uuid;
    actor_is_owner boolean;
    actor_is_buddy boolean;
    completed_at_ts timestamptz := CASE WHEN p_completed THEN now() ELSE NULL END;
BEGIN
    IF actor_id IS NULL THEN
        RAISE EXCEPTION 'not authenticated' USING errcode = '42501';
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.habits h
        WHERE h.id = p_habit_id
          AND h.user_id = actor_id
    )
    INTO actor_is_owner;

    SELECT EXISTS (
        SELECT 1
        FROM public.habit_buddies hb
        WHERE hb.habit_id = p_habit_id
          AND hb.buddy_user_id = actor_id
    )
    INTO actor_is_buddy;

    IF NOT actor_is_owner AND NOT actor_is_buddy THEN
        RAISE EXCEPTION 'not allowed' USING errcode = '42501';
    END IF;

    INSERT INTO public.habit_occurrences (habit_id, day_key)
    VALUES (p_habit_id, dk)
    ON CONFLICT (habit_id, day_key) DO NOTHING;

    SELECT id
    INTO occ_id
    FROM public.habit_occurrences
    WHERE habit_id = p_habit_id
      AND day_key = dk;

    IF actor_is_owner THEN
        INSERT INTO public.habit_progress (occurrence_id, value, unit, completed, completed_at, is_skipped)
        VALUES (occ_id, p_value, p_unit::public.progress_unit, p_completed, completed_at_ts, p_is_skipped)
        ON CONFLICT (occurrence_id)
        DO UPDATE
        SET value = EXCLUDED.value,
            unit = EXCLUDED.unit,
            completed = EXCLUDED.completed,
            completed_at = EXCLUDED.completed_at,
            is_skipped = EXCLUDED.is_skipped;
    ELSE
        INSERT INTO public.habit_buddy_progress (habit_id, user_id, day_key, value, unit, completed, completed_at, is_skipped)
        VALUES (p_habit_id, actor_id, dk, p_value, p_unit::public.progress_unit, p_completed, completed_at_ts, p_is_skipped)
        ON CONFLICT (habit_id, user_id, day_key)
        DO UPDATE
        SET value = EXCLUDED.value,
            unit = EXCLUDED.unit,
            completed = EXCLUDED.completed,
            completed_at = EXCLUDED.completed_at,
            is_skipped = EXCLUDED.is_skipped,
            updated_at = now();
    END IF;
END;
$$;

CREATE OR REPLACE VIEW public.v_habit_occurrences_progress_actor
WITH (security_invoker = true)
AS
SELECT
    o.id,
    o.habit_id,
    auth.uid() AS user_id,
    h.title,
    h.emoji,
    h.habit_type,
    h.timezone,
    o.day_key,
    o.start_at,
    o.end_at,
    o.updated_at,
    CASE WHEN h.user_id = auth.uid() THEN hp.id ELSE bp_row.id END AS progress_id,
    CASE WHEN h.user_id = auth.uid() THEN hp.value::double precision ELSE bp_row.value::double precision END AS value,
    CASE WHEN h.user_id = auth.uid() THEN hp.unit::text ELSE bp_row.unit::text END AS unit,
    CASE WHEN h.user_id = auth.uid() THEN hp.completed ELSE bp_row.completed END AS completed,
    CASE WHEN h.user_id = auth.uid() THEN hp.is_skipped ELSE bp_row.is_skipped END AS is_skipped,
    CASE WHEN h.user_id = auth.uid() THEN hp.completed_at ELSE bp_row.completed_at END AS completed_at,
    CASE WHEN h.user_id = auth.uid() THEN hp.updated_at ELSE bp_row.updated_at END AS progress_updated_at
FROM public.habit_occurrences o
JOIN public.habits h
  ON h.id = o.habit_id
LEFT JOIN public.habit_progress hp
  ON hp.occurrence_id = o.id
LEFT JOIN LATERAL (
    SELECT
        bp.id,
        bp.value,
        bp.unit,
        bp.completed,
        bp.is_skipped,
        bp.completed_at,
        bp.updated_at
    FROM public.habit_buddy_progress bp
    WHERE bp.habit_id = o.habit_id
      AND bp.day_key = o.day_key
      AND bp.user_id = auth.uid()
    LIMIT 1
) bp_row
  ON h.user_id <> auth.uid()
WHERE
    h.user_id = auth.uid()
    OR EXISTS (
        SELECT 1
        FROM public.habit_buddies hb
        WHERE hb.habit_id = h.id
          AND hb.buddy_user_id = auth.uid()
    );

CREATE OR REPLACE VIEW public.v_habit_buddy_progress_status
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
        COALESCE(hp.completed, false) AS completed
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
        bp.completed
    FROM public.habit_buddy_progress bp
    JOIN actor_habits ah
      ON ah.habit_id = bp.habit_id
)
SELECT habit_id, user_id, day_key, completed
FROM owner_rows
UNION ALL
SELECT habit_id, user_id, day_key, completed
FROM buddy_rows;

GRANT ALL ON FUNCTION public.upsert_habit_progress_actor(uuid, text, double precision, text, boolean, boolean) TO anon;
GRANT ALL ON FUNCTION public.upsert_habit_progress_actor(uuid, text, double precision, text, boolean, boolean) TO authenticated;
GRANT ALL ON FUNCTION public.upsert_habit_progress_actor(uuid, text, double precision, text, boolean, boolean) TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.habit_buddy_progress TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.habit_buddy_progress TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.habit_buddy_progress TO service_role;

GRANT SELECT ON TABLE public.v_habit_occurrences_progress_actor TO anon;
GRANT SELECT ON TABLE public.v_habit_occurrences_progress_actor TO authenticated;
GRANT SELECT ON TABLE public.v_habit_occurrences_progress_actor TO service_role;
GRANT SELECT ON TABLE public.v_habit_buddy_progress_status TO anon;
GRANT SELECT ON TABLE public.v_habit_buddy_progress_status TO authenticated;
GRANT SELECT ON TABLE public.v_habit_buddy_progress_status TO service_role;
