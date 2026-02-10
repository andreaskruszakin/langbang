-- Ensure buddy lookup returns the counterpart participant for the current actor.

CREATE OR REPLACE VIEW public.v_habit_buddies
WITH (security_invoker = true)
AS
SELECT
    hb.habit_id,
    CASE
        WHEN h.user_id = auth.uid() THEN hb.buddy_user_id
        ELSE h.user_id
    END AS buddy_user_id,
    COALESCE(
        NULLIF(up."displayName", ''::text),
        up.username::text,
        'Buddy'::text
    ) AS buddy_name,
    up.profile_image_url AS buddy_avatar_url,
    hb.updated_at
FROM public.habit_buddies hb
JOIN public.habits h
    ON h.id = hb.habit_id
LEFT JOIN public.user_profiles up
    ON up.id = CASE
        WHEN h.user_id = auth.uid() THEN hb.buddy_user_id
        ELSE h.user_id
    END
WHERE
    h.user_id = auth.uid()
    OR hb.buddy_user_id = auth.uid();

GRANT SELECT, INSERT, REFERENCES, DELETE, TRIGGER, TRUNCATE, UPDATE ON TABLE public.v_habit_buddies TO anon;
GRANT SELECT, INSERT, REFERENCES, DELETE, TRIGGER, TRUNCATE, UPDATE ON TABLE public.v_habit_buddies TO authenticated;
GRANT ALL ON TABLE public.v_habit_buddies TO service_role;
