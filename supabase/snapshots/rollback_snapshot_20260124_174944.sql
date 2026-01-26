-- Rollback snapshot for search_path + RLS initplan policy changes
-- Captured: 20260124_174944

-- Reset search_path to default (pre-change state)
ALTER FUNCTION public.calculate_user_percentile_rank(p_user_id uuid) RESET search_path;
ALTER FUNCTION public.get_user_percentile(p_user_id uuid) RESET search_path;
ALTER FUNCTION public.update_all_user_percentiles() RESET search_path;

-- Original RLS policies (pre-change state)
-- device_tokens
DROP POLICY IF EXISTS device_tokens_delete_own ON public.device_tokens;
CREATE POLICY device_tokens_delete_own
ON public.device_tokens
FOR DELETE
TO authenticated
USING (auth.uid() = user_id);

DROP POLICY IF EXISTS device_tokens_insert_own ON public.device_tokens;
CREATE POLICY device_tokens_insert_own
ON public.device_tokens
FOR INSERT
TO authenticated
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS device_tokens_select_own ON public.device_tokens;
CREATE POLICY device_tokens_select_own
ON public.device_tokens
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);

DROP POLICY IF EXISTS device_tokens_update_own ON public.device_tokens;
CREATE POLICY device_tokens_update_own
ON public.device_tokens
FOR UPDATE
TO authenticated
USING (auth.uid() = user_id);

-- habit_blocks
DROP POLICY IF EXISTS habit_owner_can_delete_blocks ON public.habit_blocks;
CREATE POLICY habit_owner_can_delete_blocks
ON public.habit_blocks
FOR DELETE
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM habits h
        WHERE h.id = habit_blocks.habit_id
          AND h.user_id = auth.uid()
    )
);

DROP POLICY IF EXISTS habit_owner_can_insert_blocks ON public.habit_blocks;
CREATE POLICY habit_owner_can_insert_blocks
ON public.habit_blocks
FOR INSERT
TO authenticated
WITH CHECK (
    EXISTS (
        SELECT 1
        FROM habits h
        WHERE h.id = habit_blocks.habit_id
          AND h.user_id = auth.uid()
    )
);

DROP POLICY IF EXISTS habit_owner_can_read_blocks ON public.habit_blocks;
CREATE POLICY habit_owner_can_read_blocks
ON public.habit_blocks
FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM habits h
        WHERE h.id = habit_blocks.habit_id
          AND h.user_id = auth.uid()
    )
);

DROP POLICY IF EXISTS habit_owner_can_update_blocks ON public.habit_blocks;
CREATE POLICY habit_owner_can_update_blocks
ON public.habit_blocks
FOR UPDATE
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM habits h
        WHERE h.id = habit_blocks.habit_id
          AND h.user_id = auth.uid()
    )
)
WITH CHECK (
    EXISTS (
        SELECT 1
        FROM habits h
        WHERE h.id = habit_blocks.habit_id
          AND h.user_id = auth.uid()
    )
);

-- user_reports
DROP POLICY IF EXISTS "Users can report others" ON public.user_reports;
CREATE POLICY "Users can report others"
ON public.user_reports
FOR INSERT
TO public
WITH CHECK (auth.uid() = reporter_id);

DROP POLICY IF EXISTS "Users can view own reports" ON public.user_reports;
CREATE POLICY "Users can view own reports"
ON public.user_reports
FOR SELECT
TO public
USING (auth.uid() = reporter_id);
