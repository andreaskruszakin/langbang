-- Migration: Add Compare-and-Swap (CAS) versions of habit mutation RPCs
-- These check `updated_at` before modifying to prevent stale writes

-- CAS version of start_habit_occurrence
-- Returns 'ok' on success, 'conflict' if if_match doesn't match current updated_at
CREATE OR REPLACE FUNCTION "public"."start_habit_occurrence_cas"(
  "p_habit_id" "uuid",
  "p_day_key" "text",
  "p_start_at" timestamp with time zone,
  "p_if_match" timestamp with time zone DEFAULT NULL
) RETURNS "text"
LANGUAGE "plpgsql" SECURITY DEFINER
SET "search_path" TO 'public'
AS $$
DECLARE
  dk DATE := p_day_key::date;
  hid UUID := p_habit_id;
  current_updated_at TIMESTAMPTZ;
BEGIN
  -- ownership check: only the habit owner may write
  IF NOT EXISTS (
    SELECT 1 FROM public.habits h
    WHERE h.id = hid AND h.user_id = auth.uid()
  ) THEN
    RAISE EXCEPTION 'not allowed' USING errcode = '42501';
  END IF;

  -- If if_match provided, check for conflict
  IF p_if_match IS NOT NULL THEN
    SELECT updated_at INTO current_updated_at
    FROM public.habit_occurrences
    WHERE habit_id = hid AND day_key = dk;
    
    -- If row exists and updated_at is newer than if_match, it's a conflict
    IF current_updated_at IS NOT NULL AND current_updated_at > p_if_match THEN
      RETURN 'conflict';
    END IF;
  END IF;

  INSERT INTO public.habit_occurrences (habit_id, day_key, start_at)
  VALUES (hid, dk, p_start_at)
  ON CONFLICT (habit_id, day_key)
  DO UPDATE SET start_at = EXCLUDED.start_at;
  
  RETURN 'ok';
END;
$$;

ALTER FUNCTION "public"."start_habit_occurrence_cas"(uuid, text, timestamp with time zone, timestamp with time zone) OWNER TO "postgres";
GRANT ALL ON FUNCTION "public"."start_habit_occurrence_cas"(uuid, text, timestamp with time zone, timestamp with time zone) TO "anon";
GRANT ALL ON FUNCTION "public"."start_habit_occurrence_cas"(uuid, text, timestamp with time zone, timestamp with time zone) TO "authenticated";
GRANT ALL ON FUNCTION "public"."start_habit_occurrence_cas"(uuid, text, timestamp with time zone, timestamp with time zone) TO "service_role";


-- CAS version of upsert_habit_progress
-- Returns 'ok' on success, 'conflict' if if_match doesn't match current updated_at
CREATE OR REPLACE FUNCTION "public"."upsert_habit_progress_cas"(
  "p_habit_id" "uuid",
  "p_day_key" "text",
  "p_value" double precision,
  "p_unit" "text",
  "p_completed" boolean,
  "p_if_match" timestamp with time zone DEFAULT NULL
) RETURNS "text"
LANGUAGE "plpgsql" SECURITY DEFINER
SET "search_path" TO 'public'
AS $$
DECLARE
  dk DATE := p_day_key::date;
  hid UUID := p_habit_id;
  occ_id UUID;
  completed_at_ts TIMESTAMPTZ := CASE WHEN p_completed THEN now() ELSE NULL END;
  occ_updated_at TIMESTAMPTZ;
  prog_updated_at TIMESTAMPTZ;
  server_etag TIMESTAMPTZ;
BEGIN
  -- ownership check
  IF NOT EXISTS (
    SELECT 1 FROM public.habits h
    WHERE h.id = hid AND h.user_id = auth.uid()
  ) THEN
    RAISE EXCEPTION 'not allowed' USING errcode = '42501';
  END IF;

  -- If if_match provided, compute server etag and check for conflict
  IF p_if_match IS NOT NULL THEN
    SELECT o.id, o.updated_at, hp.updated_at
    INTO occ_id, occ_updated_at, prog_updated_at
    FROM public.habit_occurrences o
    LEFT JOIN public.habit_progress hp ON hp.occurrence_id = o.id
    WHERE o.habit_id = hid AND o.day_key = dk;
    
    -- Server etag is max of occurrence and progress updated_at
    server_etag := GREATEST(occ_updated_at, prog_updated_at);
    
    IF server_etag IS NOT NULL AND server_etag > p_if_match THEN
      RETURN 'conflict';
    END IF;
  END IF;

  -- ensure occurrence exists
  INSERT INTO public.habit_occurrences (habit_id, day_key)
  VALUES (hid, dk)
  ON CONFLICT (habit_id, day_key) DO NOTHING;

  SELECT id INTO occ_id
  FROM public.habit_occurrences
  WHERE habit_id = hid AND day_key = dk;

  -- upsert progress
  INSERT INTO public.habit_progress (occurrence_id, value, unit, completed, completed_at)
  VALUES (occ_id, p_value, p_unit, p_completed, completed_at_ts)
  ON CONFLICT (occurrence_id)
  DO UPDATE SET
    value = EXCLUDED.value,
    unit = EXCLUDED.unit,
    completed = EXCLUDED.completed,
    completed_at = EXCLUDED.completed_at;
    
  RETURN 'ok';
END;
$$;

ALTER FUNCTION "public"."upsert_habit_progress_cas"(uuid, text, double precision, text, boolean, timestamp with time zone) OWNER TO "postgres";
GRANT ALL ON FUNCTION "public"."upsert_habit_progress_cas"(uuid, text, double precision, text, boolean, timestamp with time zone) TO "anon";
GRANT ALL ON FUNCTION "public"."upsert_habit_progress_cas"(uuid, text, double precision, text, boolean, timestamp with time zone) TO "authenticated";
GRANT ALL ON FUNCTION "public"."upsert_habit_progress_cas"(uuid, text, double precision, text, boolean, timestamp with time zone) TO "service_role";


-- Combined CAS mutation for uncomplete (resets progress + clears start_at atomically)
CREATE OR REPLACE FUNCTION "public"."uncomplete_habit_cas"(
  "p_habit_id" "uuid",
  "p_day_key" "text",
  "p_if_match" timestamp with time zone DEFAULT NULL
) RETURNS "text"
LANGUAGE "plpgsql" SECURITY DEFINER
SET "search_path" TO 'public'
AS $$
DECLARE
  dk DATE := p_day_key::date;
  hid UUID := p_habit_id;
  occ_id UUID;
  occ_updated_at TIMESTAMPTZ;
  prog_updated_at TIMESTAMPTZ;
  server_etag TIMESTAMPTZ;
BEGIN
  -- ownership check
  IF NOT EXISTS (
    SELECT 1 FROM public.habits h
    WHERE h.id = hid AND h.user_id = auth.uid()
  ) THEN
    RAISE EXCEPTION 'not allowed' USING errcode = '42501';
  END IF;

  -- Get current state
  SELECT o.id, o.updated_at, hp.updated_at
  INTO occ_id, occ_updated_at, prog_updated_at
  FROM public.habit_occurrences o
  LEFT JOIN public.habit_progress hp ON hp.occurrence_id = o.id
  WHERE o.habit_id = hid AND o.day_key = dk;

  -- If if_match provided, check for conflict
  IF p_if_match IS NOT NULL THEN
    server_etag := GREATEST(occ_updated_at, prog_updated_at);
    IF server_etag IS NOT NULL AND server_etag > p_if_match THEN
      RETURN 'conflict';
    END IF;
  END IF;

  -- If no occurrence exists, nothing to uncomplete
  IF occ_id IS NULL THEN
    RETURN 'ok';
  END IF;

  -- Reset progress
  UPDATE public.habit_progress
  SET value = 0, unit = 'percent', completed = false, completed_at = NULL
  WHERE occurrence_id = occ_id;

  -- Clear start_at
  UPDATE public.habit_occurrences
  SET start_at = NULL
  WHERE id = occ_id;
  
  RETURN 'ok';
END;
$$;

ALTER FUNCTION "public"."uncomplete_habit_cas"(uuid, text, timestamp with time zone) OWNER TO "postgres";
GRANT ALL ON FUNCTION "public"."uncomplete_habit_cas"(uuid, text, timestamp with time zone) TO "anon";
GRANT ALL ON FUNCTION "public"."uncomplete_habit_cas"(uuid, text, timestamp with time zone) TO "authenticated";
GRANT ALL ON FUNCTION "public"."uncomplete_habit_cas"(uuid, text, timestamp with time zone) TO "service_role";
