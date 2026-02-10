-- Allow invited buddy participants to leave a buddy relationship.
-- Owner can still remove the buddy as before.

DROP POLICY IF EXISTS habit_buddies_delete_owner ON public.habit_buddies;
DROP POLICY IF EXISTS habit_buddies_delete_owner_or_buddy ON public.habit_buddies;

CREATE POLICY habit_buddies_delete_owner_or_buddy
    ON public.habit_buddies
    FOR DELETE
    TO authenticated
    USING (
        (
            EXISTS (
                SELECT 1
                FROM public.habits h
                WHERE h.id = habit_buddies.habit_id
                  AND h.user_id = auth.uid()
            )
        )
        OR habit_buddies.buddy_user_id = auth.uid()
    );
