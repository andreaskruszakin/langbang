


SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;


CREATE SCHEMA IF NOT EXISTS "public";


ALTER SCHEMA "public" OWNER TO "pg_database_owner";


COMMENT ON SCHEMA "public" IS 'standard public schema';



CREATE TYPE "public"."frequency_type" AS ENUM (
    'none',
    'daily',
    'weekdays',
    'weekends',
    'weekly',
    'custom'
);


ALTER TYPE "public"."frequency_type" OWNER TO "postgres";


CREATE TYPE "public"."friend_status" AS ENUM (
    'pending',
    'accepted',
    'blocked'
);


ALTER TYPE "public"."friend_status" OWNER TO "postgres";


CREATE TYPE "public"."habit_type" AS ENUM (
    'schedule',
    'track',
    'timer'
);


ALTER TYPE "public"."habit_type" OWNER TO "postgres";


CREATE TYPE "public"."progress_unit" AS ENUM (
    'reps',
    'seconds',
    'percent'
);


ALTER TYPE "public"."progress_unit" OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."_attach_habits_to_foundation"() RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'pg_temp'
    AS $$
BEGIN
  UPDATE public.habits h
  SET vision_group_id = vg.id
  FROM public.vision_groups vg
  WHERE h.vision_group_id IS NULL
    AND vg.user_id = h.user_id
    AND vg.name = 'Foundation';
END;
$$;


ALTER FUNCTION "public"."_attach_habits_to_foundation"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."accept_habit_buddy_invite"("p_invite_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
    invite_row public.habit_buddy_invites%rowtype;
begin
    select *
    into invite_row
    from public.habit_buddy_invites
    where id = p_invite_id
      and status = 'pending'
      and invitee_user_id = auth.uid();

    if not found then
        raise exception 'Buddy invite not found';
    end if;

    insert into public.habit_buddies (habit_id, buddy_user_id)
    values (invite_row.habit_id, invite_row.invitee_user_id)
    on conflict (habit_id)
    do update set
        buddy_user_id = excluded.buddy_user_id,
        updated_at = now();

    update public.habit_buddy_invites
    set status = 'accepted',
        responded_at = now(),
        updated_at = now()
    where id = p_invite_id;

    update public.habit_buddy_invites
    set status = 'canceled',
        responded_at = now(),
        updated_at = now()
    where habit_id = invite_row.habit_id
      and id <> p_invite_id
      and status = 'pending';
end;
$$;


ALTER FUNCTION "public"."accept_habit_buddy_invite"("p_invite_id" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."calculate_user_percentile_rank"("p_user_id" "uuid") RETURNS numeric
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'pg_catalog'
    AS $$
DECLARE
    result_rank numeric;
BEGIN
    -- Calculate "Top X%" where lower number = better
    -- PERCENT_RANK() OVER (ORDER BY score DESC) gives 0 for highest, 1 for lowest
    -- Multiply by 100 and round to get percentage
    WITH user_scores AS (
        SELECT 
            id,
            COALESCE((stats->>'loginStreak')::numeric, 0) * 0.6 +
            COALESCE((stats->>'habitsDone')::numeric, 0) * 0.4 as score
        FROM user_profiles
        WHERE stats IS NOT NULL 
          AND (stats->>'loginStreak' IS NOT NULL OR stats->>'habitsDone' IS NOT NULL)
    ),
    ranked AS (
        SELECT 
            id,
            score,
            -- ORDER BY score DESC: highest score = 0%, lowest = 100%
            -- Add 1 so best user is "Top 1%" not "Top 0%"
            GREATEST(1, ROUND(PERCENT_RANK() OVER (ORDER BY score DESC) * 100)) as percentile_rank
        FROM user_scores
    )
    SELECT percentile_rank INTO result_rank
    FROM ranked
    WHERE id = p_user_id;
    
    RETURN COALESCE(result_rank, NULL);
END;
$$;


ALTER FUNCTION "public"."calculate_user_percentile_rank"("p_user_id" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."check_habit_group_owner_match"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    SET "search_path" TO 'pg_catalog', 'public'
    AS $$
BEGIN
  IF NEW.vision_group_id IS NULL THEN
    RETURN NEW;
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.vision_groups vg
    WHERE vg.id = NEW.vision_group_id AND vg.user_id = NEW.user_id
  ) THEN
    RAISE EXCEPTION 'Habit user % cannot reference vision_group % owned by different user', NEW.user_id, NEW.vision_group_id USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;$$;


ALTER FUNCTION "public"."check_habit_group_owner_match"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."create_habit_reflection_with_messages"("p_habit_id" "uuid", "p_user_id" "uuid", "p_question" "text", "p_headline" "text", "p_note" "text", "p_messages" "jsonb" DEFAULT '[]'::"jsonb") RETURNS TABLE("id" "uuid", "habit_id" "uuid", "user_id" "uuid", "question" "text", "headline" "text", "note" "text", "created_at" timestamp with time zone, "updated_at" timestamp with time zone, "message_count" integer)
    LANGUAGE "plpgsql"
    SET "search_path" TO 'public'
    AS $$
declare
  v_reflection public.habit_reflections%rowtype;
  v_question text;
  v_headline text;
  v_note text;
  v_message jsonb;
  v_role text;
  v_body text;
  v_order integer := 0;
  v_message_count integer := 0;
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  if auth.uid() <> p_user_id then
    raise exception 'user_mismatch' using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.habits h
    where h.id = p_habit_id
      and h.user_id = p_user_id
  ) then
    raise exception 'habit_not_found_or_forbidden' using errcode = '42501';
  end if;

  v_question := coalesce(nullif(btrim(p_question), ''), 'How did the goal go?');
  v_headline := coalesce(nullif(btrim(p_headline), ''), v_question);
  v_note := coalesce(p_note, '');

  insert into public.habit_reflections (
    habit_id,
    user_id,
    question,
    headline,
    note
  )
  values (
    p_habit_id,
    p_user_id,
    v_question,
    v_headline,
    v_note
  )
  returning * into v_reflection;

  for v_message in
    select value from jsonb_array_elements(coalesce(p_messages, '[]'::jsonb))
  loop
    v_role := lower(coalesce(v_message->>'role', ''));
    v_body := btrim(coalesce(v_message->>'text', ''));

    if v_body = '' then
      continue;
    end if;

    if v_role not in ('user', 'coach') then
      v_role := 'user';
    end if;

    insert into public.habit_reflection_messages (
      reflection_id,
      role,
      body,
      order_index
    )
    values (
      v_reflection.id,
      v_role,
      v_body,
      v_order
    );

    v_order := v_order + 1;
    v_message_count := v_message_count + 1;
  end loop;

  return query
  select
    v_reflection.id,
    v_reflection.habit_id,
    v_reflection.user_id,
    v_reflection.question,
    v_reflection.headline,
    v_reflection.note,
    v_reflection.created_at,
    v_reflection.updated_at,
    v_message_count;
end;
$$;


ALTER FUNCTION "public"."create_habit_reflection_with_messages"("p_habit_id" "uuid", "p_user_id" "uuid", "p_question" "text", "p_headline" "text", "p_note" "text", "p_messages" "jsonb") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."delete_expired_posts"() RETURNS "void"
    LANGUAGE "sql" SECURITY DEFINER
    SET "search_path" TO 'public', 'pg_temp'
    AS $$
  delete from public.posts
  where coalesce(is_pinned, false) = false
    and expires_at <= now();
$$;


ALTER FUNCTION "public"."delete_expired_posts"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."enforce_child_payloads"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    SET "search_path" TO 'pg_catalog', 'public'
    AS $$
declare
  hid uuid := coalesce(new.habit_id, old.habit_id);
  htype habit_type;
begin
  select habit_type into htype from public.habits where id = hid;

  -- child must match parent type
  if tg_table_name = 'habit_timer' and htype <> 'timer' then
    raise exception 'habit % type % mismatches timer payload', hid, htype using errcode='23514';
  elsif tg_table_name = 'habit_schedule' and htype <> 'schedule' then
    raise exception 'habit % type % mismatches schedule payload', hid, htype using errcode='23514';
  elsif tg_table_name = 'habit_track_goal' and htype <> 'track' then
    raise exception 'habit % type % mismatches track payload', hid, htype using errcode='23514';
  end if;

  -- mutual exclusivity
  if (
    (select count(*) from public.habit_timer where habit_id=hid) +
    (select count(*) from public.habit_schedule where habit_id=hid) +
    (select count(*) from public.habit_track_goal where habit_id=hid)
  ) > 1 then
    raise exception 'habit % cannot have multiple payload rows', hid using errcode='23514';
  end if;

  return coalesce(new, old);
end$$;


ALTER FUNCTION "public"."enforce_child_payloads"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."enforce_habit_payloads"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    SET "search_path" TO 'pg_catalog', 'public'
    AS $$
begin
  -- require the matching payload
  if new.habit_type = 'timer' then
    if not exists (select 1 from public.habit_timer t where t.habit_id = new.id) then
      raise exception 'habit % of type timer requires habit_timer row', new.id using errcode='23514';
    end if;
  elsif new.habit_type = 'schedule' then
    if not exists (select 1 from public.habit_schedule s where s.habit_id = new.id) then
      raise exception 'habit % of type schedule requires habit_schedule row', new.id using errcode='23514';
    end if;
  elsif new.habit_type = 'track' then
    if not exists (select 1 from public.habit_track_goal g where g.habit_id = new.id) then
      raise exception 'habit % of type track requires habit_track_goal row', new.id using errcode='23514';
    end if;
  end if;

  -- mutual exclusivity across payloads
  if (
    (select count(*) from public.habit_timer where habit_id=new.id) +
    (select count(*) from public.habit_schedule where habit_id=new.id) +
    (select count(*) from public.habit_track_goal where habit_id=new.id)
  ) > 1 then
    raise exception 'habit % cannot have multiple payload rows', new.id using errcode='23514';
  end if;

  return new;
end$$;


ALTER FUNCTION "public"."enforce_habit_payloads"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."ensure_habit_occurrences"("p_start_date" "date", "p_end_date" "date") RETURNS integer
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
DECLARE
    created_count INTEGER := 0;
    v_user_id UUID;
BEGIN
    v_user_id := auth.uid();
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'not authenticated' USING errcode = '42501';
    END IF;

    WITH date_range AS (
        SELECT generate_series(p_start_date, p_end_date, '1 day'::interval)::date AS day_key
    ),
    user_habits AS (
        SELECT h.id AS habit_id
        FROM habits h
        WHERE h.user_id = v_user_id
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


ALTER FUNCTION "public"."ensure_habit_occurrences"("p_start_date" "date", "p_end_date" "date") OWNER TO "postgres";


COMMENT ON FUNCTION "public"."ensure_habit_occurrences"("p_start_date" "date", "p_end_date" "date") IS 'Batch-creates missing habit occurrences for all user habits within a date range. 
Returns the number of occurrences created. Used for cold-start optimization.';



CREATE OR REPLACE FUNCTION "public"."get_day_streak"("user_uuid" "uuid") RETURNS TABLE("day_streak" integer)
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
d date := (now() at time zone 'utc')::date;
streak int := 0;
begin
loop
exit when not exists (
select 1
from public.posts p
where p.user_id = user_uuid
and p.created_at >= d::timestamp
and p.created_at < (d + interval '1 day')
);
streak := streak + 1;
d := d - interval '1 day';
end loop;
return query select streak as day_streak;
end;
$$;


ALTER FUNCTION "public"."get_day_streak"("user_uuid" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."get_referral_summary"() RETURNS TABLE("referral_code" "text", "referral_count" integer, "referral_goal" integer, "offer_code" "text")
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public', 'private'
    AS $$
  select rc.code as referral_code,
         (
           select count(*)
           from public.friends f
           where f.status = 'accepted'
             and f.referral_code_used is not null
             and (
               f.requester_id = (select auth.uid())
               or f.addressee_id = (select auth.uid())
             )
         )::int as referral_count,
         5 as referral_goal,
         (
           select oc.code
           from public.offer_code_inventory oc
           where oc.assigned_user_id = (select auth.uid())
           limit 1
         ) as offer_code
  from public.referral_codes rc
  where rc.user_id = (select auth.uid());
$$;


ALTER FUNCTION "public"."get_referral_summary"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."get_secrets"("secret_names" "text"[]) RETURNS "jsonb"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'vault'
    AS $$
DECLARE
  result jsonb := '{}'::jsonb;
  secret_record record;
BEGIN
  FOR secret_record IN
    SELECT name, decrypted_secret
    FROM vault.decrypted_secrets
    WHERE name = ANY(secret_names)
  LOOP
    result := result || jsonb_build_object(secret_record.name, secret_record.decrypted_secret);
  END LOOP;
  
  RETURN result;
END;
$$;


ALTER FUNCTION "public"."get_secrets"("secret_names" "text"[]) OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."get_user_percentile"("p_user_id" "uuid") RETURNS "jsonb"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'pg_catalog'
    AS $$
DECLARE
    cached_percentile numeric;
    last_updated timestamptz;
    fresh_percentile numeric;
BEGIN
    -- Try to get cached percentile from stats
    SELECT 
        (stats->>'percentileRank')::numeric,
        (stats->>'percentileUpdatedAt')::timestamptz
    INTO cached_percentile, last_updated
    FROM user_profiles
    WHERE id = p_user_id;
    
    -- If cached and updated within last 24 hours, return cached value
    IF cached_percentile IS NOT NULL AND last_updated IS NOT NULL 
       AND last_updated > NOW() - INTERVAL '24 hours' THEN
        RETURN jsonb_build_object(
            'percentileRank', cached_percentile,
            'updatedAt', last_updated,
            'cached', true
        );
    END IF;
    
    -- Calculate fresh percentile
    fresh_percentile := calculate_user_percentile_rank(p_user_id);
    
    IF fresh_percentile IS NOT NULL THEN
        -- Update cache
        UPDATE user_profiles
        SET stats = jsonb_set(
            jsonb_set(
                COALESCE(stats, '{}'::jsonb),
                '{percentileRank}',
                to_jsonb(fresh_percentile)
            ),
            '{percentileUpdatedAt}',
            to_jsonb(NOW()::text)
        )
        WHERE id = p_user_id;
    END IF;
    
    RETURN jsonb_build_object(
        'percentileRank', fresh_percentile,
        'updatedAt', NOW(),
        'cached', false
    );
END;
$$;


ALTER FUNCTION "public"."get_user_percentile"("p_user_id" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."habits_done_today"("user_uuid" "uuid") RETURNS TABLE("habits_done_today" integer)
    LANGUAGE "sql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
with today as (
select (now() at time zone 'utc')::date as d
)
select count(distinct p.vision_id) as habits_done_today
from public.posts p
join today t on p.created_at >= t.d
and p.created_at < (t.d + interval '1 day')
where p.user_id = user_uuid;
$$;


ALTER FUNCTION "public"."habits_done_today"("user_uuid" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."handle_new_auth_user"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'pg_temp'
    AS $$
begin
  insert into public.user_profiles (id, "username", "displayName", profile_image_url, "createdAt", stats)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'username',
             'user_' || left(replace(new.id::text,'-',''), 8)),
    coalesce(new.raw_user_meta_data->>'full_name', 'New User'),
    null,
    now(),
    '{}'::jsonb
  )
  on conflict (id) do nothing;

  return new;
end
$$;


ALTER FUNCTION "public"."handle_new_auth_user"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."lookup_referral_code"("p_code" "text") RETURNS "uuid"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'private'
    AS $$
declare
  resolved_user_id uuid;
begin
  if (select auth.uid()) is null then
    raise exception 'not_authenticated';
  end if;

  select rc.user_id into resolved_user_id
  from public.referral_codes rc
  where lower(rc.code) = lower(trim(p_code))
  limit 1;

  if resolved_user_id = (select auth.uid()) then
    return null;
  end if;

  return resolved_user_id;
end;
$$;


ALTER FUNCTION "public"."lookup_referral_code"("p_code" "text") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."notify_boost_insert"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'pg_catalog', 'extensions'
    AS $$
declare
  fn_url  text;
  svc_key text;
  full_url text;
  resp json;
begin
  fn_url  := current_setting('supabase.functions.url', true);
  svc_key := current_setting('supabase.functions.service_role_key', true);

  if fn_url is null or fn_url = '' then
    raise warning 'supabase.functions.url is not set; skipping notification';
    return new;
  end if;

  full_url := fn_url || '/sendBoostNotification?boost_id=' || new.id::text;

  select extensions.http_request(
    'POST',
    full_url,
    json_build_object(
      'Authorization', 'Bearer ' || coalesce(svc_key, ''),
      'Content-Type',  'application/json'
    ),
    '{}'  -- body
  )
  into resp;

  return new;
end;
$$;


ALTER FUNCTION "public"."notify_boost_insert"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."notify_friend_request_insert"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'pg_catalog', 'extensions'
    AS $$
declare
  fn_url  text;
  svc_key text;
  full_url text;
  resp json;
begin
  fn_url  := current_setting('supabase.functions.url', true);
  svc_key := current_setting('supabase.functions.service_role_key', true);

  if fn_url is null or fn_url = '' then
    raise warning 'supabase.functions.url is not set; skipping notification';
    return new;
  end if;

  full_url := fn_url || '/sendFriendRequestNotification?friend_id=' || new.id::text;

  select extensions.http_request(
    'POST',
    full_url,
    json_build_object(
      'Authorization', 'Bearer ' || coalesce(svc_key, ''),
      'Content-Type',  'application/json'
    ),
    '{}'  -- body
  )
  into resp;

  return new;
end;
$$;


ALTER FUNCTION "public"."notify_friend_request_insert"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."set_boosts_day_key"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    SET "search_path" TO 'pg_catalog', 'public'
    AS $$
begin
  -- derive from created_at in UTC so it’s deterministic
  new.day_key := (new.created_at at time zone 'UTC')::date;
  return new;
end;
$$;


ALTER FUNCTION "public"."set_boosts_day_key"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."set_updated_at"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    SET "search_path" TO 'public', 'pg_temp'
    AS $$
begin
  new.updated_at := now();
  return new;
end;
$$;


ALTER FUNCTION "public"."set_updated_at"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."start_habit_occurrence"("habit_id" "uuid", "day_key" "text", "start_at" timestamp with time zone) RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
DECLARE
  dk DATE := day_key::date;
  hid UUID := habit_id;
BEGIN
  -- ownership check: only the habit owner may write
  IF NOT EXISTS (
    SELECT 1 FROM public.habits h
    WHERE h.id = hid AND h.user_id = auth.uid()
  ) THEN
    RAISE EXCEPTION 'not allowed' USING errcode = '42501';
  END IF;

  INSERT INTO public.habit_occurrences (habit_id, day_key, start_at)
  VALUES (hid, dk, start_at)
  ON CONFLICT (habit_id, day_key)
  DO UPDATE SET start_at = EXCLUDED.start_at;
END;
$$;


ALTER FUNCTION "public"."start_habit_occurrence"("habit_id" "uuid", "day_key" "text", "start_at" timestamp with time zone) OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."start_habit_occurrence_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_start_at" timestamp with time zone, "p_if_match" timestamp with time zone DEFAULT NULL::timestamp with time zone) RETURNS "text"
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


ALTER FUNCTION "public"."start_habit_occurrence_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_start_at" timestamp with time zone, "p_if_match" timestamp with time zone) OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."tap_boost"("vision_uuid" "uuid", "target_user_uuid" "uuid", "booster_uuid" "uuid") RETURNS "void"
    LANGUAGE "sql" SECURITY DEFINER
    SET "search_path" TO 'pg_catalog', 'public'
    AS $$
  insert into public.boosts (vision_id, user_id, booster_id)
  values (vision_uuid, target_user_uuid, booster_uuid)
  on conflict (vision_id, user_id, booster_id, day_key) do nothing;
$$;


ALTER FUNCTION "public"."tap_boost"("vision_uuid" "uuid", "target_user_uuid" "uuid", "booster_uuid" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."uncomplete_habit_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_if_match" timestamp with time zone DEFAULT NULL::timestamp with time zone) RETURNS "text"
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


ALTER FUNCTION "public"."uncomplete_habit_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_if_match" timestamp with time zone) OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."update_all_user_percentiles"() RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'pg_catalog'
    AS $$
BEGIN
    WITH user_scores AS (
        SELECT 
            id,
            COALESCE((stats->>'loginStreak')::numeric, 0) * 0.6 +
            COALESCE((stats->>'habitsDone')::numeric, 0) * 0.4 as score
        FROM user_profiles
        WHERE stats IS NOT NULL
    ),
    ranked_users AS (
        SELECT 
            id,
            GREATEST(1, ROUND(PERCENT_RANK() OVER (ORDER BY score DESC) * 100)) as percentile_rank
        FROM user_scores
    )
    UPDATE user_profiles up
    SET stats = jsonb_set(
        jsonb_set(
            COALESCE(up.stats, '{}'::jsonb),
            '{percentileRank}',
            to_jsonb(ru.percentile_rank)
        ),
        '{percentileUpdatedAt}',
        to_jsonb(NOW()::text)
    )
    FROM ranked_users ru
    WHERE up.id = ru.id;
END;
$$;


ALTER FUNCTION "public"."update_all_user_percentiles"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."upsert_habit_progress"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean) RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
DECLARE
  dk DATE := p_day_key::date;
  occ_id UUID;
  completed_at_ts TIMESTAMPTZ := CASE WHEN p_completed THEN now() ELSE NULL END;
BEGIN
  -- ownership check
  IF NOT EXISTS (
    SELECT 1 FROM public.habits h
    WHERE h.id = p_habit_id AND h.user_id = auth.uid()
  ) THEN
    RAISE EXCEPTION 'not allowed' USING errcode = '42501';
  END IF;

  -- ensure occurrence exists
  INSERT INTO public.habit_occurrences (habit_id, day_key)
  VALUES (p_habit_id, dk)
  ON CONFLICT (habit_id, day_key) DO NOTHING;

  SELECT ho.id INTO occ_id
  FROM public.habit_occurrences ho
  WHERE ho.habit_id = p_habit_id AND ho.day_key = dk;

  -- upsert progress with enum cast
  INSERT INTO public.habit_progress (occurrence_id, value, unit, completed, completed_at)
  VALUES (occ_id, p_value, p_unit::progress_unit, p_completed, completed_at_ts)
  ON CONFLICT (occurrence_id)
  DO UPDATE SET
    value = EXCLUDED.value,
    unit = EXCLUDED.unit,
    completed = EXCLUDED.completed,
    completed_at = EXCLUDED.completed_at;
END;
$$;


ALTER FUNCTION "public"."upsert_habit_progress"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean) OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."upsert_habit_progress_actor"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean, "p_is_skipped" boolean DEFAULT false) RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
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


ALTER FUNCTION "public"."upsert_habit_progress_actor"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean, "p_is_skipped" boolean) OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."upsert_habit_progress_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean, "p_if_match" timestamp with time zone DEFAULT NULL::timestamp with time zone) RETURNS "text"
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


ALTER FUNCTION "public"."upsert_habit_progress_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean, "p_if_match" timestamp with time zone) OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."validate_habit_buddy_invite"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
    owner_user_id uuid;
    friend_exists boolean;
begin
    if new.inviter_user_id is null then
        new.inviter_user_id := auth.uid();
    end if;

    if new.inviter_user_id is null then
        raise exception 'Not authenticated';
    end if;

    if new.inviter_user_id = new.invitee_user_id then
        raise exception 'Cannot invite yourself';
    end if;

    select h.user_id into owner_user_id
    from public.habits h
    where h.id = new.habit_id;

    if owner_user_id is null then
        raise exception 'Habit not found';
    end if;

    if owner_user_id <> new.inviter_user_id then
        raise exception 'Only the habit owner can send buddy invites';
    end if;

    select exists (
        select 1
        from public.friends f
        where (
            (f.requester_id = new.inviter_user_id and f.addressee_id = new.invitee_user_id)
            or
            (f.requester_id = new.invitee_user_id and f.addressee_id = new.inviter_user_id)
        )
        and f.status = 'accepted'
    ) into friend_exists;

    if not friend_exists then
        raise exception 'Buddy invite requires accepted friendship';
    end if;

    return new;
end;
$$;


ALTER FUNCTION "public"."validate_habit_buddy_invite"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."validate_habit_buddy_link"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'pg_catalog'
    AS $$
declare
  owner_id uuid;
begin
  select h.user_id into owner_id
  from public.habits h
  where h.id = new.habit_id;

  if owner_id is null then
    raise exception 'habit not found' using errcode = '23503';
  end if;

  if owner_id = new.buddy_user_id then
    raise exception 'cannot buddy with yourself' using errcode = '23514';
  end if;

  if not exists (
    select 1
    from public.friends f
    where f.status = 'accepted'
      and (
        (f.requester_id = owner_id and f.addressee_id = new.buddy_user_id)
        or
        (f.requester_id = new.buddy_user_id and f.addressee_id = owner_id)
      )
  ) then
    raise exception 'buddy must be an accepted friend' using errcode = '42501';
  end if;

  return new;
end;
$$;


ALTER FUNCTION "public"."validate_habit_buddy_link"() OWNER TO "postgres";

SET default_tablespace = '';

SET default_table_access_method = "heap";


CREATE TABLE IF NOT EXISTS "public"."boosts" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "vision_id" "uuid" NOT NULL,
    "user_id" "uuid" NOT NULL,
    "booster_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "day_key" "date" NOT NULL,
    "vision_capture_id" "uuid",
    CONSTRAINT "boosts_not_self" CHECK (("booster_id" <> "user_id"))
);


ALTER TABLE "public"."boosts" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."comments" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "post_id" "uuid" NOT NULL,
    "user_id" "uuid" NOT NULL,
    "comment_text" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "vision_capture_id" "uuid"
);


ALTER TABLE "public"."comments" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."device_tokens" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "token" "text" NOT NULL,
    "platform" "text" DEFAULT 'ios'::"text",
    "created_at" timestamp with time zone DEFAULT "now"(),
    "updated_at" timestamp with time zone DEFAULT "now"()
);


ALTER TABLE "public"."device_tokens" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."friends" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "requester_id" "uuid" NOT NULL,
    "addressee_id" "uuid" NOT NULL,
    "status" "public"."friend_status" DEFAULT 'pending'::"public"."friend_status" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"(),
    "referral_code_used" "text"
);


ALTER TABLE "public"."friends" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_blocks" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "habit_id" "uuid" NOT NULL,
    "item_type" "text" NOT NULL,
    "identifiers" "jsonb" NOT NULL,
    "active" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "habit_blocks_item_type_check" CHECK (("item_type" = ANY (ARRAY['app'::"text", 'category'::"text"])))
);


ALTER TABLE "public"."habit_blocks" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_buddies" (
    "habit_id" "uuid" NOT NULL,
    "buddy_user_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."habit_buddies" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_buddy_invites" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "habit_id" "uuid" NOT NULL,
    "inviter_user_id" "uuid" DEFAULT "auth"."uid"() NOT NULL,
    "invitee_user_id" "uuid" NOT NULL,
    "status" "text" DEFAULT 'pending'::"text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "responded_at" timestamp with time zone,
    CONSTRAINT "habit_buddy_invites_status_check" CHECK (("status" = ANY (ARRAY['pending'::"text", 'accepted'::"text", 'declined'::"text", 'canceled'::"text"])))
);


ALTER TABLE "public"."habit_buddy_invites" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_buddy_progress" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "habit_id" "uuid" NOT NULL,
    "user_id" "uuid" NOT NULL,
    "day_key" "date" NOT NULL,
    "value" numeric DEFAULT 0 NOT NULL,
    "unit" "public"."progress_unit" DEFAULT 'percent'::"public"."progress_unit" NOT NULL,
    "completed" boolean DEFAULT false NOT NULL,
    "completed_at" timestamp with time zone,
    "is_skipped" boolean DEFAULT false NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "habit_buddy_progress_value_check" CHECK (("value" >= (0)::numeric))
);


ALTER TABLE "public"."habit_buddy_progress" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_recurrence_days" (
    "habit_id" "uuid" NOT NULL,
    "dow" smallint NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "habit_recurrence_days_dow_check" CHECK ((("dow" >= 1) AND ("dow" <= 7)))
);


ALTER TABLE "public"."habit_recurrence_days" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_recurrences" (
    "habit_id" "uuid" NOT NULL,
    "frequency" "public"."frequency_type" NOT NULL,
    "rules" "jsonb",
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."habit_recurrences" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_schedule" (
    "habit_id" "uuid" NOT NULL,
    "from_time" time without time zone NOT NULL,
    "to_time" time without time zone NOT NULL
);


ALTER TABLE "public"."habit_schedule" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_timer" (
    "habit_id" "uuid" NOT NULL,
    "duration_seconds" integer NOT NULL,
    CONSTRAINT "habit_timer_duration_max_chk" CHECK (("duration_seconds" < 86400)),
    CONSTRAINT "habit_timer_duration_seconds_check" CHECK (("duration_seconds" > 0))
);


ALTER TABLE "public"."habit_timer" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_track_goal" (
    "habit_id" "uuid" NOT NULL,
    "goal_value" integer NOT NULL,
    "goal_unit" "text" NOT NULL,
    CONSTRAINT "habit_track_goal_goal_value_check" CHECK (("goal_value" > 0))
);


ALTER TABLE "public"."habit_track_goal" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habits" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "title" "text",
    "emoji" "text",
    "frequency_type" "public"."frequency_type" DEFAULT 'none'::"public"."frequency_type" NOT NULL,
    "habit_type" "public"."habit_type",
    "timezone" "text",
    "vision_group_id" "uuid",
    "visibility" "text" DEFAULT 'public'::"text" NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "habits_visibility_check" CHECK (("visibility" = ANY (ARRAY['private'::"text", 'public'::"text"])))
);


ALTER TABLE "public"."habits" OWNER TO "postgres";


CREATE OR REPLACE VIEW "public"."habit_details" WITH ("security_invoker"='true') AS
 SELECT "h"."id",
    "h"."user_id",
    "h"."title",
    "h"."emoji",
    "h"."habit_type",
    "h"."frequency_type",
    "h"."timezone",
    "h"."vision_group_id",
    "h"."visibility",
    "h"."created_at",
    "h"."updated_at",
    "s"."from_time",
    "s"."to_time",
    "t"."duration_seconds",
    "g"."goal_value",
    "g"."goal_unit",
    "r"."frequency" AS "recurrence_frequency",
    "r"."rules" AS "recurrence_rules",
    "rd"."days" AS "recurrence_days"
   FROM ((((("public"."habits" "h"
     LEFT JOIN "public"."habit_schedule" "s" ON (("s"."habit_id" = "h"."id")))
     LEFT JOIN "public"."habit_timer" "t" ON (("t"."habit_id" = "h"."id")))
     LEFT JOIN "public"."habit_track_goal" "g" ON (("g"."habit_id" = "h"."id")))
     LEFT JOIN "public"."habit_recurrences" "r" ON (("r"."habit_id" = "h"."id")))
     LEFT JOIN LATERAL ( SELECT "array_agg"("d"."dow" ORDER BY "d"."dow") AS "days"
           FROM "public"."habit_recurrence_days" "d"
          WHERE ("d"."habit_id" = "h"."id")) "rd" ON (true));


ALTER VIEW "public"."habit_details" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_occurrences" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "habit_id" "uuid" NOT NULL,
    "day_key" "date" NOT NULL,
    "start_at" timestamp with time zone,
    "end_at" timestamp with time zone,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."habit_occurrences" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_progress" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "occurrence_id" "uuid" NOT NULL,
    "value" numeric NOT NULL,
    "unit" "public"."progress_unit" NOT NULL,
    "completed" boolean DEFAULT false NOT NULL,
    "completed_at" timestamp with time zone,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "is_skipped" boolean DEFAULT false NOT NULL,
    CONSTRAINT "habit_progress_value_check" CHECK (("value" >= (0)::numeric))
);


ALTER TABLE "public"."habit_progress" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_reflection_messages" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "reflection_id" "uuid" NOT NULL,
    "role" "text" NOT NULL,
    "body" "text" NOT NULL,
    "order_index" integer NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "habit_reflection_messages_order_index_check" CHECK (("order_index" >= 0)),
    CONSTRAINT "habit_reflection_messages_role_check" CHECK (("role" = ANY (ARRAY['user'::"text", 'coach'::"text"])))
);


ALTER TABLE "public"."habit_reflection_messages" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_reflections" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "habit_id" "uuid" NOT NULL,
    "user_id" "uuid" NOT NULL,
    "question" "text" NOT NULL,
    "headline" "text" NOT NULL,
    "note" "text" DEFAULT ''::"text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."habit_reflections" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."habit_reminders" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "habit_id" "uuid" NOT NULL,
    "at_time" time without time zone NOT NULL,
    "enabled" boolean DEFAULT true NOT NULL
);


ALTER TABLE "public"."habit_reminders" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."likes" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "post_id" "uuid" NOT NULL,
    "user_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "vision_capture_id" "uuid"
);


ALTER TABLE "public"."likes" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."offer_code_inventory" (
    "code" "text" NOT NULL,
    "offer_id" "text" NOT NULL,
    "assigned_user_id" "uuid",
    "assigned_at" timestamp with time zone,
    "redeemed_at" timestamp with time zone
);


ALTER TABLE "public"."offer_code_inventory" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."posts" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "vision_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "image_url_back" "text" NOT NULL,
    "image_url_front" "text",
    "expires_at" timestamp with time zone,
    "vision_capture_id" "uuid"
);


ALTER TABLE "public"."posts" OWNER TO "postgres";


COMMENT ON TABLE "public"."posts" IS 'User-submitted goal check-ins. One row = one proof-of-progress (photo/video) linked to a vision.';



CREATE TABLE IF NOT EXISTS "public"."referral_codes" (
    "user_id" "uuid" NOT NULL,
    "code" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"()
);


ALTER TABLE "public"."referral_codes" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."user_profiles" (
    "id" "uuid" NOT NULL,
    "displayName" "text",
    "phoneNumber" "text",
    "profile_image_url" "text",
    "createdAt" timestamp with time zone DEFAULT "now"() NOT NULL,
    "username" "extensions"."citext" NOT NULL,
    "stats" "jsonb",
    "show_habits_on_public_profile" boolean DEFAULT true,
    "is_premium" boolean DEFAULT false
);


ALTER TABLE "public"."user_profiles" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."user_reports" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "reporter_id" "uuid" NOT NULL,
    "reported_user_id" "uuid" NOT NULL,
    "reason" "text" NOT NULL,
    "details" "text",
    "created_at" timestamp with time zone DEFAULT "now"()
);


ALTER TABLE "public"."user_reports" OWNER TO "postgres";


CREATE OR REPLACE VIEW "public"."v_habit_buddies" WITH ("security_invoker"='true') AS
 SELECT "hb"."habit_id",
        CASE
            WHEN ("h"."user_id" = "auth"."uid"()) THEN "hb"."buddy_user_id"
            ELSE "h"."user_id"
        END AS "buddy_user_id",
    COALESCE(NULLIF("up"."displayName", ''::"text"), ("up"."username")::"text", 'Buddy'::"text") AS "buddy_name",
    "up"."profile_image_url" AS "buddy_avatar_url",
    "hb"."updated_at"
   FROM (("public"."habit_buddies" "hb"
     JOIN "public"."habits" "h" ON (("h"."id" = "hb"."habit_id")))
     LEFT JOIN "public"."user_profiles" "up" ON (("up"."id" =
        CASE
            WHEN ("h"."user_id" = "auth"."uid"()) THEN "hb"."buddy_user_id"
            ELSE "h"."user_id"
        END)))
  WHERE (("h"."user_id" = "auth"."uid"()) OR ("hb"."buddy_user_id" = "auth"."uid"()));


ALTER VIEW "public"."v_habit_buddies" OWNER TO "postgres";


CREATE OR REPLACE VIEW "public"."v_habit_buddy_invites_incoming" WITH ("security_invoker"='true') AS
 SELECT "hbi"."id" AS "invite_id",
    "hbi"."habit_id",
    "h"."title" AS "habit_title",
    "hbi"."invitee_user_id",
    "hbi"."inviter_user_id",
    ("up"."username")::"text" AS "inviter_username",
    COALESCE(NULLIF("up"."displayName", ''::"text"), ("up"."username")::"text", 'Buddy'::"text") AS "inviter_display_name",
    "up"."profile_image_url" AS "inviter_avatar_url",
    COALESCE("up"."is_premium", false) AS "inviter_is_premium",
    "hbi"."status",
    "hbi"."created_at"
   FROM (("public"."habit_buddy_invites" "hbi"
     JOIN "public"."habits" "h" ON (("h"."id" = "hbi"."habit_id")))
     LEFT JOIN "public"."user_profiles" "up" ON (("up"."id" = "hbi"."inviter_user_id")));


ALTER VIEW "public"."v_habit_buddy_invites_incoming" OWNER TO "postgres";


CREATE OR REPLACE VIEW "public"."v_habit_buddy_progress_status" WITH ("security_invoker"='true') AS
 WITH "actor_habits" AS (
         SELECT "h"."id" AS "habit_id",
            "h"."user_id" AS "owner_user_id"
           FROM ("public"."habits" "h"
             LEFT JOIN "public"."habit_buddies" "hb" ON (("hb"."habit_id" = "h"."id")))
          WHERE (("h"."user_id" = "auth"."uid"()) OR ("hb"."buddy_user_id" = "auth"."uid"()))
        ), "owner_rows" AS (
         SELECT "o"."habit_id",
            "ah"."owner_user_id" AS "user_id",
            "o"."day_key",
            COALESCE("hp"."completed", false) AS "completed"
           FROM (("actor_habits" "ah"
             JOIN "public"."habit_occurrences" "o" ON (("o"."habit_id" = "ah"."habit_id")))
             LEFT JOIN "public"."habit_progress" "hp" ON (("hp"."occurrence_id" = "o"."id")))
        ), "buddy_rows" AS (
         SELECT "bp"."habit_id",
            "bp"."user_id",
            "bp"."day_key",
            "bp"."completed"
           FROM ("public"."habit_buddy_progress" "bp"
             JOIN "actor_habits" "ah" ON (("ah"."habit_id" = "bp"."habit_id")))
        )
 SELECT "owner_rows"."habit_id",
    "owner_rows"."user_id",
    "owner_rows"."day_key",
    "owner_rows"."completed"
   FROM "owner_rows"
UNION ALL
 SELECT "buddy_rows"."habit_id",
    "buddy_rows"."user_id",
    "buddy_rows"."day_key",
    "buddy_rows"."completed"
   FROM "buddy_rows";


ALTER VIEW "public"."v_habit_buddy_progress_status" OWNER TO "postgres";


CREATE OR REPLACE VIEW "public"."v_habit_occurrences_progress" WITH ("security_invoker"='true') AS
 SELECT "ho"."id",
    "ho"."habit_id",
    "h"."user_id",
    "ho"."day_key",
    "ho"."start_at",
    "ho"."end_at",
    "ho"."updated_at",
    "hp"."id" AS "progress_id",
    "hp"."value",
    "hp"."unit",
    "hp"."completed",
    "hp"."is_skipped",
    "hp"."completed_at",
    "hp"."updated_at" AS "progress_updated_at"
   FROM (("public"."habit_occurrences" "ho"
     JOIN "public"."habits" "h" ON (("h"."id" = "ho"."habit_id")))
     LEFT JOIN "public"."habit_progress" "hp" ON (("hp"."occurrence_id" = "ho"."id")));


ALTER VIEW "public"."v_habit_occurrences_progress" OWNER TO "postgres";


CREATE OR REPLACE VIEW "public"."v_habit_occurrences_progress_actor" WITH ("security_invoker"='true') AS
 SELECT "o"."id",
    "o"."habit_id",
    "auth"."uid"() AS "user_id",
    "h"."title",
    "h"."emoji",
    "h"."habit_type",
    "h"."timezone",
    "o"."day_key",
    "o"."start_at",
    "o"."end_at",
    "o"."updated_at",
        CASE
            WHEN ("h"."user_id" = "auth"."uid"()) THEN "hp"."id"
            ELSE "bp_row"."id"
        END AS "progress_id",
        CASE
            WHEN ("h"."user_id" = "auth"."uid"()) THEN ("hp"."value")::double precision
            ELSE ("bp_row"."value")::double precision
        END AS "value",
        CASE
            WHEN ("h"."user_id" = "auth"."uid"()) THEN ("hp"."unit")::"text"
            ELSE ("bp_row"."unit")::"text"
        END AS "unit",
        CASE
            WHEN ("h"."user_id" = "auth"."uid"()) THEN "hp"."completed"
            ELSE "bp_row"."completed"
        END AS "completed",
        CASE
            WHEN ("h"."user_id" = "auth"."uid"()) THEN "hp"."is_skipped"
            ELSE "bp_row"."is_skipped"
        END AS "is_skipped",
        CASE
            WHEN ("h"."user_id" = "auth"."uid"()) THEN "hp"."completed_at"
            ELSE "bp_row"."completed_at"
        END AS "completed_at",
        CASE
            WHEN ("h"."user_id" = "auth"."uid"()) THEN "hp"."updated_at"
            ELSE "bp_row"."updated_at"
        END AS "progress_updated_at"
   FROM ((("public"."habit_occurrences" "o"
     JOIN "public"."habits" "h" ON (("h"."id" = "o"."habit_id")))
     LEFT JOIN "public"."habit_progress" "hp" ON (("hp"."occurrence_id" = "o"."id")))
     LEFT JOIN LATERAL ( SELECT "bp"."id",
            "bp"."value",
            "bp"."unit",
            "bp"."completed",
            "bp"."is_skipped",
            "bp"."completed_at",
            "bp"."updated_at"
           FROM "public"."habit_buddy_progress" "bp"
          WHERE (("bp"."habit_id" = "o"."habit_id") AND ("bp"."day_key" = "o"."day_key") AND ("bp"."user_id" = "auth"."uid"()))
         LIMIT 1) "bp_row" ON (("h"."user_id" <> "auth"."uid"())))
  WHERE (("h"."user_id" = "auth"."uid"()) OR (EXISTS ( SELECT 1
           FROM "public"."habit_buddies" "hb"
          WHERE (("hb"."habit_id" = "h"."id") AND ("hb"."buddy_user_id" = "auth"."uid"())))));


ALTER VIEW "public"."v_habit_occurrences_progress_actor" OWNER TO "postgres";


CREATE OR REPLACE VIEW "public"."v_habit_summaries" WITH ("security_invoker"='true') AS
 SELECT "h"."id",
    "h"."user_id",
    "h"."habit_type",
    "h"."timezone",
    "h"."created_at",
    "hr"."frequency" AS "recurrence_frequency",
    COALESCE("array_agg"("hrd"."dow" ORDER BY "hrd"."dow") FILTER (WHERE ("hrd"."dow" IS NOT NULL)), '{}'::smallint[]) AS "recurrence_days",
    "htg"."goal_value",
    "htg"."goal_unit"
   FROM ((("public"."habits" "h"
     LEFT JOIN "public"."habit_recurrences" "hr" ON (("hr"."habit_id" = "h"."id")))
     LEFT JOIN "public"."habit_recurrence_days" "hrd" ON (("hrd"."habit_id" = "h"."id")))
     LEFT JOIN "public"."habit_track_goal" "htg" ON (("htg"."habit_id" = "h"."id")))
  GROUP BY "h"."id", "h"."user_id", "h"."habit_type", "h"."timezone", "h"."created_at", "hr"."frequency", "htg"."goal_value", "htg"."goal_unit";


ALTER VIEW "public"."v_habit_summaries" OWNER TO "postgres";


CREATE OR REPLACE VIEW "public"."v_habits_full" WITH ("security_invoker"='true') AS
 SELECT "h"."id",
    "h"."user_id",
    "h"."title",
    "h"."emoji",
    "h"."habit_type",
    "h"."timezone",
    "h"."visibility",
    "h"."vision_group_id",
    "h"."created_at",
    "h"."updated_at",
    "hs"."from_time" AS "schedule_from_time",
    "hs"."to_time" AS "schedule_to_time",
    "ht"."duration_seconds" AS "timer_duration_seconds",
    "htg"."goal_value" AS "track_goal_value",
    "htg"."goal_unit" AS "track_goal_unit",
    "hr"."frequency" AS "recurrence_frequency",
    COALESCE(( SELECT "array_agg"("d"."dow" ORDER BY "d"."dow") AS "array_agg"
           FROM "public"."habit_recurrence_days" "d"
          WHERE ("d"."habit_id" = "h"."id")), '{}'::smallint[]) AS "recurrence_days",
    COALESCE(( SELECT "jsonb_agg"("jsonb_build_object"('id', "r"."id", 'at_time', "r"."at_time", 'enabled', "r"."enabled") ORDER BY "r"."at_time") AS "jsonb_agg"
           FROM "public"."habit_reminders" "r"
          WHERE ("r"."habit_id" = "h"."id")), '[]'::"jsonb") AS "reminders"
   FROM (((("public"."habits" "h"
     LEFT JOIN "public"."habit_schedule" "hs" ON (("hs"."habit_id" = "h"."id")))
     LEFT JOIN "public"."habit_timer" "ht" ON (("ht"."habit_id" = "h"."id")))
     LEFT JOIN "public"."habit_track_goal" "htg" ON (("htg"."habit_id" = "h"."id")))
     LEFT JOIN "public"."habit_recurrences" "hr" ON (("hr"."habit_id" = "h"."id")));


ALTER VIEW "public"."v_habits_full" OWNER TO "postgres";


CREATE OR REPLACE VIEW "public"."v_habits_full_with_blocks" WITH ("security_invoker"='true') AS
 SELECT "id",
    "user_id",
    "title",
    "emoji",
    "habit_type",
    "timezone",
    "visibility",
    "vision_group_id",
    "created_at",
    "updated_at",
    "schedule_from_time",
    "schedule_to_time",
    "timer_duration_seconds",
    "track_goal_value",
    "track_goal_unit",
    "recurrence_frequency",
    "recurrence_days",
    "reminders",
    COALESCE(( SELECT "jsonb_agg"("jsonb_build_object"('id', "b"."id", 'habit_id', "b"."habit_id", 'item_type', "b"."item_type", 'identifiers', "b"."identifiers", 'active', "b"."active", 'created_at', "b"."created_at", 'updated_at', "b"."updated_at")) AS "jsonb_agg"
           FROM "public"."habit_blocks" "b"
          WHERE ("b"."habit_id" = "vf"."id")), '[]'::"jsonb") AS "blocks"
   FROM "public"."v_habits_full" "vf";


ALTER VIEW "public"."v_habits_full_with_blocks" OWNER TO "postgres";


CREATE OR REPLACE VIEW "public"."v_habits_in_progress" WITH ("security_invoker"='true') AS
 SELECT "h"."id" AS "habit_id",
    "h"."user_id",
    "h"."title",
    "h"."emoji",
    "h"."habit_type",
    "h"."timezone",
    "o"."day_key",
    "o"."start_at",
    "o"."end_at",
    "o"."updated_at",
    "p"."updated_at" AS "progress_updated_at",
    "p"."value",
    "p"."unit",
    "p"."completed",
    "p"."is_skipped",
    "p"."completed_at"
   FROM (("public"."habits" "h"
     JOIN "public"."habit_occurrences" "o" ON (("o"."habit_id" = "h"."id")))
     LEFT JOIN "public"."habit_progress" "p" ON (("p"."occurrence_id" = "o"."id")));


ALTER VIEW "public"."v_habits_in_progress" OWNER TO "postgres";


COMMENT ON VIEW "public"."v_habits_in_progress" IS 'Aggregated view of habits with their occurrences and progress. Uses SECURITY INVOKER to respect RLS policies.';



CREATE OR REPLACE VIEW "public"."v_rls_status" WITH ("security_invoker"='true') AS
 SELECT "c"."relname",
    "c"."relrowsecurity"
   FROM ("pg_class" "c"
     JOIN "pg_namespace" "n" ON (("n"."oid" = "c"."relnamespace")))
  WHERE (("n"."nspname" = 'public'::"name") AND ("c"."relkind" = 'r'::"char") AND "has_table_privilege"("c"."oid", 'SELECT'::"text"));


ALTER VIEW "public"."v_rls_status" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."vision_captures" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "vision_group_id" "uuid" NOT NULL,
    "day_key" "date" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."vision_captures" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."vision_group_blocks" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "vision_group_id" "uuid" NOT NULL,
    "item_type" "text" NOT NULL,
    "identifiers" "jsonb" NOT NULL,
    "active" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "vision_group_blocks_item_type_check" CHECK (("item_type" = ANY (ARRAY['app'::"text", 'domain'::"text", 'category'::"text"])))
);


ALTER TABLE "public"."vision_group_blocks" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."vision_groups" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "name" "text" NOT NULL,
    "emoji" "text",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "color_hex" "text",
    CONSTRAINT "vision_groups_color_hex_format_check" CHECK ((("color_hex" IS NULL) OR ("color_hex" ~ '^#[0-9A-Fa-f]{6}$'::"text")))
);


ALTER TABLE "public"."vision_groups" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."widget_push_tokens" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "token" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"(),
    "updated_at" timestamp with time zone DEFAULT "now"()
);


ALTER TABLE "public"."widget_push_tokens" OWNER TO "postgres";


ALTER TABLE ONLY "public"."posts"
    ADD CONSTRAINT "Posts_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."boosts"
    ADD CONSTRAINT "boosts_one_per_day" UNIQUE ("vision_id", "booster_id", "day_key");



ALTER TABLE ONLY "public"."boosts"
    ADD CONSTRAINT "boosts_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."device_tokens"
    ADD CONSTRAINT "device_tokens_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."device_tokens"
    ADD CONSTRAINT "device_tokens_user_id_token_key" UNIQUE ("user_id", "token");



ALTER TABLE ONLY "public"."friends"
    ADD CONSTRAINT "friends_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."habit_blocks"
    ADD CONSTRAINT "habit_blocks_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."habit_buddies"
    ADD CONSTRAINT "habit_buddies_pkey" PRIMARY KEY ("habit_id");



ALTER TABLE ONLY "public"."habit_buddy_invites"
    ADD CONSTRAINT "habit_buddy_invites_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."habit_buddy_progress"
    ADD CONSTRAINT "habit_buddy_progress_habit_user_day_uidx" UNIQUE ("habit_id", "user_id", "day_key");



ALTER TABLE ONLY "public"."habit_buddy_progress"
    ADD CONSTRAINT "habit_buddy_progress_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."habit_occurrences"
    ADD CONSTRAINT "habit_occurrences_habit_id_day_key_key" UNIQUE ("habit_id", "day_key");



ALTER TABLE ONLY "public"."habit_occurrences"
    ADD CONSTRAINT "habit_occurrences_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."habit_progress"
    ADD CONSTRAINT "habit_progress_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."habit_recurrence_days"
    ADD CONSTRAINT "habit_recurrence_days_pkey" PRIMARY KEY ("habit_id", "dow");



ALTER TABLE ONLY "public"."habit_recurrences"
    ADD CONSTRAINT "habit_recurrences_pkey" PRIMARY KEY ("habit_id");



ALTER TABLE ONLY "public"."habit_reflection_messages"
    ADD CONSTRAINT "habit_reflection_messages_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."habit_reflection_messages"
    ADD CONSTRAINT "habit_reflection_messages_reflection_id_order_index_key" UNIQUE ("reflection_id", "order_index");



ALTER TABLE ONLY "public"."habit_reflections"
    ADD CONSTRAINT "habit_reflections_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."habit_reminders"
    ADD CONSTRAINT "habit_reminders_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."habit_schedule"
    ADD CONSTRAINT "habit_schedule_pkey" PRIMARY KEY ("habit_id");



ALTER TABLE ONLY "public"."habit_timer"
    ADD CONSTRAINT "habit_timer_pkey" PRIMARY KEY ("habit_id");



ALTER TABLE ONLY "public"."habit_track_goal"
    ADD CONSTRAINT "habit_track_goal_pkey" PRIMARY KEY ("habit_id");



ALTER TABLE ONLY "public"."likes"
    ADD CONSTRAINT "likes_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."likes"
    ADD CONSTRAINT "likes_post_id_user_id_key" UNIQUE ("post_id", "user_id");



ALTER TABLE ONLY "public"."offer_code_inventory"
    ADD CONSTRAINT "offer_code_inventory_pkey" PRIMARY KEY ("code");



ALTER TABLE ONLY "public"."referral_codes"
    ADD CONSTRAINT "referral_codes_pkey" PRIMARY KEY ("user_id");



ALTER TABLE ONLY "public"."friends"
    ADD CONSTRAINT "unique_friendship" UNIQUE ("requester_id", "addressee_id");



ALTER TABLE ONLY "public"."user_reports"
    ADD CONSTRAINT "unique_report" UNIQUE ("reporter_id", "reported_user_id");



ALTER TABLE ONLY "public"."user_profiles"
    ADD CONSTRAINT "user_profiles_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."user_profiles"
    ADD CONSTRAINT "user_profiles_username_key" UNIQUE ("username");



ALTER TABLE ONLY "public"."user_reports"
    ADD CONSTRAINT "user_reports_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."vision_captures"
    ADD CONSTRAINT "vision_captures_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."vision_captures"
    ADD CONSTRAINT "vision_captures_user_id_vision_group_id_day_key_key" UNIQUE ("user_id", "vision_group_id", "day_key");



ALTER TABLE ONLY "public"."vision_group_blocks"
    ADD CONSTRAINT "vision_group_blocks_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."vision_groups"
    ADD CONSTRAINT "vision_groups_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."habits"
    ADD CONSTRAINT "visions_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."widget_push_tokens"
    ADD CONSTRAINT "widget_push_tokens_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."widget_push_tokens"
    ADD CONSTRAINT "widget_push_tokens_user_id_token_key" UNIQUE ("user_id", "token");



CREATE UNIQUE INDEX "boosts_unique_per_day" ON "public"."boosts" USING "btree" ("vision_id", "user_id", "booster_id", "day_key");



CREATE INDEX "boosts_user_created_idx" ON "public"."boosts" USING "btree" ("user_id", "created_at" DESC);



CREATE INDEX "boosts_vision_created_idx" ON "public"."boosts" USING "btree" ("vision_id", "created_at" DESC);



CREATE INDEX "friends_friend_id_idx" ON "public"."friends" USING "btree" ("addressee_id");



CREATE INDEX "friends_user_id_idx" ON "public"."friends" USING "btree" ("requester_id");



CREATE INDEX "habit_blocks_active_idx" ON "public"."habit_blocks" USING "btree" ("habit_id") WHERE ("active" = true);



CREATE INDEX "habit_blocks_habit_id_idx" ON "public"."habit_blocks" USING "btree" ("habit_id");



CREATE INDEX "habit_occurrences_day_idx" ON "public"."habit_occurrences" USING "btree" ("day_key", "habit_id");



CREATE INDEX "habit_occurrences_habit_day_idx" ON "public"."habit_occurrences" USING "btree" ("habit_id", "day_key");



CREATE INDEX "habit_progress_occ_idx" ON "public"."habit_progress" USING "btree" ("occurrence_id");



CREATE UNIQUE INDEX "habit_progress_occurrence_uidx" ON "public"."habit_progress" USING "btree" ("occurrence_id");



CREATE INDEX "habits_user_group_idx" ON "public"."habits" USING "btree" ("user_id", "vision_group_id");



CREATE INDEX "habits_user_idx" ON "public"."habits" USING "btree" ("user_id");



CREATE INDEX "habits_user_type_idx" ON "public"."habits" USING "btree" ("user_id", "habit_type");



CREATE INDEX "idx_boosts_booster" ON "public"."boosts" USING "btree" ("booster_id");



CREATE INDEX "idx_boosts_vision_capture_id" ON "public"."boosts" USING "btree" ("vision_capture_id");



CREATE INDEX "idx_comments_post_created_at" ON "public"."comments" USING "btree" ("post_id", "created_at" DESC);



CREATE INDEX "idx_comments_post_id" ON "public"."comments" USING "btree" ("post_id");



CREATE INDEX "idx_comments_user_created_at" ON "public"."comments" USING "btree" ("user_id", "created_at" DESC);



CREATE INDEX "idx_comments_vision_capture_id" ON "public"."comments" USING "btree" ("vision_capture_id");



CREATE INDEX "idx_friends_addressee_status" ON "public"."friends" USING "btree" ("addressee_id", "status");



CREATE INDEX "idx_friends_referral_addressee" ON "public"."friends" USING "btree" ("addressee_id") WHERE (("status" = 'accepted'::"public"."friend_status") AND ("referral_code_used" IS NOT NULL));



CREATE INDEX "idx_friends_referral_requester" ON "public"."friends" USING "btree" ("requester_id") WHERE (("status" = 'accepted'::"public"."friend_status") AND ("referral_code_used" IS NOT NULL));



CREATE INDEX "idx_friends_status_users" ON "public"."friends" USING "btree" ("status", "requester_id", "addressee_id");



CREATE INDEX "idx_habit_buddies_buddy_user" ON "public"."habit_buddies" USING "btree" ("buddy_user_id");



CREATE UNIQUE INDEX "idx_habit_buddy_invites_habit" ON "public"."habit_buddy_invites" USING "btree" ("habit_id");



CREATE INDEX "idx_habit_buddy_invites_invitee_status" ON "public"."habit_buddy_invites" USING "btree" ("invitee_user_id", "status");



CREATE INDEX "idx_habit_buddy_progress_habit_day" ON "public"."habit_buddy_progress" USING "btree" ("habit_id", "day_key");



CREATE INDEX "idx_habit_buddy_progress_user_day" ON "public"."habit_buddy_progress" USING "btree" ("user_id", "day_key");



CREATE INDEX "idx_habit_occurrences_day_key" ON "public"."habit_occurrences" USING "btree" ("day_key");



CREATE INDEX "idx_habit_reflection_messages_reflection" ON "public"."habit_reflection_messages" USING "btree" ("reflection_id");



CREATE INDEX "idx_habit_reflections_habit_created" ON "public"."habit_reflections" USING "btree" ("habit_id", "created_at" DESC);



CREATE INDEX "idx_habit_reflections_user_habit_created" ON "public"."habit_reflections" USING "btree" ("user_id", "habit_id", "created_at" DESC);



CREATE INDEX "idx_habit_reminders_hi" ON "public"."habit_reminders" USING "btree" ("habit_id");



CREATE INDEX "idx_habits_visibility" ON "public"."habits" USING "btree" ("visibility");



CREATE INDEX "idx_habits_vision_grp" ON "public"."habits" USING "btree" ("vision_group_id");



CREATE INDEX "idx_likes_post_created_at" ON "public"."likes" USING "btree" ("post_id", "created_at" DESC);



CREATE INDEX "idx_likes_post_id" ON "public"."likes" USING "btree" ("post_id");



CREATE INDEX "idx_likes_post_user" ON "public"."likes" USING "btree" ("post_id", "user_id");



CREATE INDEX "idx_likes_user" ON "public"."likes" USING "btree" ("user_id");



CREATE INDEX "idx_likes_vision_capture_id" ON "public"."likes" USING "btree" ("vision_capture_id");



CREATE INDEX "idx_occurrences_habit" ON "public"."habit_occurrences" USING "btree" ("habit_id");



CREATE INDEX "idx_posts_created_at" ON "public"."posts" USING "btree" ("created_at" DESC);



CREATE INDEX "idx_posts_user_created_at" ON "public"."posts" USING "btree" ("user_id", "created_at" DESC);



CREATE INDEX "idx_posts_user_vision_created_at" ON "public"."posts" USING "btree" ("user_id", "vision_id", "created_at");



CREATE INDEX "idx_posts_vision_capture_id" ON "public"."posts" USING "btree" ("vision_capture_id");



CREATE INDEX "idx_posts_vision_created_at" ON "public"."posts" USING "btree" ("vision_id", "created_at" DESC);



CREATE INDEX "idx_recurrence_days_habit" ON "public"."habit_recurrence_days" USING "btree" ("habit_id");



CREATE INDEX "idx_user_profiles_is_premium" ON "public"."user_profiles" USING "btree" ("is_premium") WHERE ("is_premium" = true);



CREATE INDEX "idx_user_reports_reported_user" ON "public"."user_reports" USING "btree" ("reported_user_id");



CREATE INDEX "idx_user_reports_reporter" ON "public"."user_reports" USING "btree" ("reporter_id");



CREATE INDEX "idx_vision_captures_group_day" ON "public"."vision_captures" USING "btree" ("vision_group_id", "day_key");



CREATE INDEX "idx_vision_captures_user" ON "public"."vision_captures" USING "btree" ("user_id");



CREATE INDEX "idx_vision_captures_user_day" ON "public"."vision_captures" USING "btree" ("user_id", "day_key");



CREATE INDEX "idx_visions_user_created_at" ON "public"."habits" USING "btree" ("user_id", "created_at" DESC);



CREATE INDEX "offer_code_inventory_assigned_user_idx" ON "public"."offer_code_inventory" USING "btree" ("assigned_user_id");



CREATE INDEX "posts_user_id_idx" ON "public"."posts" USING "btree" ("user_id");



CREATE INDEX "posts_vision_id_idx" ON "public"."posts" USING "btree" ("vision_id");



CREATE UNIQUE INDEX "referral_codes_code_unique" ON "public"."referral_codes" USING "btree" ("lower"("code"));



CREATE UNIQUE INDEX "uq_likes_capture_user" ON "public"."likes" USING "btree" ("vision_capture_id", "user_id") WHERE ("vision_capture_id" IS NOT NULL);



CREATE UNIQUE INDEX "user_profiles_username_unique_ci" ON "public"."user_profiles" USING "btree" ("lower"(("username")::"text"));



CREATE INDEX "vision_group_blocks_active_idx" ON "public"."vision_group_blocks" USING "btree" ("vision_group_id") WHERE ("active" = true);



CREATE INDEX "vision_group_blocks_vision_group_id_idx" ON "public"."vision_group_blocks" USING "btree" ("vision_group_id");



CREATE INDEX "vision_groups_user_id_idx" ON "public"."vision_groups" USING "btree" ("user_id");



CREATE INDEX "widget_push_tokens_user_id_idx" ON "public"."widget_push_tokens" USING "btree" ("user_id");



CREATE CONSTRAINT TRIGGER "habit_schedule_parent_match" AFTER INSERT OR DELETE OR UPDATE ON "public"."habit_schedule" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION "public"."enforce_child_payloads"();



CREATE CONSTRAINT TRIGGER "habit_timer_parent_match" AFTER INSERT OR DELETE OR UPDATE ON "public"."habit_timer" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION "public"."enforce_child_payloads"();



CREATE CONSTRAINT TRIGGER "habit_track_goal_parent_match" AFTER INSERT OR DELETE OR UPDATE ON "public"."habit_track_goal" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION "public"."enforce_child_payloads"();



CREATE CONSTRAINT TRIGGER "habits_enforce_payloads" AFTER INSERT OR UPDATE OF "habit_type" ON "public"."habits" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION "public"."enforce_habit_payloads"();



CREATE CONSTRAINT TRIGGER "habits_group_owner_check" AFTER INSERT OR UPDATE OF "user_id", "vision_group_id" ON "public"."habits" DEFERRABLE INITIALLY IMMEDIATE FOR EACH ROW EXECUTE FUNCTION "public"."check_habit_group_owner_match"();



CREATE OR REPLACE TRIGGER "on_boost_insert" AFTER INSERT ON "public"."boosts" FOR EACH ROW EXECUTE FUNCTION "public"."notify_boost_insert"();



CREATE OR REPLACE TRIGGER "on_friend_request_insert" AFTER INSERT ON "public"."friends" FOR EACH ROW WHEN (("new"."status" = 'pending'::"public"."friend_status")) EXECUTE FUNCTION "public"."notify_friend_request_insert"();



CREATE OR REPLACE TRIGGER "set_updated_at_habit_blocks" BEFORE UPDATE ON "public"."habit_blocks" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_updated_at_habit_buddies" BEFORE UPDATE ON "public"."habit_buddies" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_updated_at_habit_buddy_invites" BEFORE UPDATE ON "public"."habit_buddy_invites" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_updated_at_habit_buddy_progress" BEFORE UPDATE ON "public"."habit_buddy_progress" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_updated_at_habit_occurrences" BEFORE UPDATE ON "public"."habit_occurrences" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_updated_at_habit_progress" BEFORE UPDATE ON "public"."habit_progress" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_updated_at_habit_recurrence_days" BEFORE UPDATE ON "public"."habit_recurrence_days" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_updated_at_habit_recurrences" BEFORE UPDATE ON "public"."habit_recurrences" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_updated_at_habit_reflections" BEFORE UPDATE ON "public"."habit_reflections" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_updated_at_habits" BEFORE UPDATE ON "public"."habits" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_updated_at_vision_group_blocks" BEFORE UPDATE ON "public"."vision_group_blocks" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "trg_friends_normalize_referral_code" BEFORE INSERT OR UPDATE OF "referral_code_used" ON "public"."friends" FOR EACH ROW EXECUTE FUNCTION "private"."normalize_referral_code"();



CREATE OR REPLACE TRIGGER "trg_friends_referral_accept" AFTER UPDATE OF "status" ON "public"."friends" FOR EACH ROW WHEN ((("new"."status" = 'accepted'::"public"."friend_status") AND ("old"."status" IS DISTINCT FROM "new"."status"))) EXECUTE FUNCTION "private"."on_referral_friend_accepted"();



CREATE OR REPLACE TRIGGER "trg_set_boosts_day_key" BEFORE INSERT OR UPDATE OF "created_at" ON "public"."boosts" FOR EACH ROW EXECUTE FUNCTION "public"."set_boosts_day_key"();



CREATE OR REPLACE TRIGGER "trg_user_profiles_referral_code" AFTER INSERT ON "public"."user_profiles" FOR EACH ROW EXECUTE FUNCTION "private"."on_user_profile_insert"();



CREATE OR REPLACE TRIGGER "trg_validate_habit_buddy_invite" BEFORE INSERT OR UPDATE ON "public"."habit_buddy_invites" FOR EACH ROW EXECUTE FUNCTION "public"."validate_habit_buddy_invite"();



CREATE OR REPLACE TRIGGER "trg_validate_habit_buddy_link" BEFORE INSERT OR UPDATE ON "public"."habit_buddies" FOR EACH ROW EXECUTE FUNCTION "public"."validate_habit_buddy_link"();



ALTER TABLE ONLY "public"."posts"
    ADD CONSTRAINT "Posts_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id");



ALTER TABLE ONLY "public"."posts"
    ADD CONSTRAINT "Posts_vision_id_fkey" FOREIGN KEY ("vision_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."boosts"
    ADD CONSTRAINT "boosts_booster_id_fkey" FOREIGN KEY ("booster_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."boosts"
    ADD CONSTRAINT "boosts_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."boosts"
    ADD CONSTRAINT "boosts_vision_capture_id_fkey" FOREIGN KEY ("vision_capture_id") REFERENCES "public"."vision_captures"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."boosts"
    ADD CONSTRAINT "boosts_vision_id_fkey" FOREIGN KEY ("vision_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_user_profiles_fk" FOREIGN KEY ("user_id") REFERENCES "public"."user_profiles"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_vision_capture_id_fkey" FOREIGN KEY ("vision_capture_id") REFERENCES "public"."vision_captures"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."device_tokens"
    ADD CONSTRAINT "device_tokens_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."friends"
    ADD CONSTRAINT "friends_friend_id_fkey" FOREIGN KEY ("addressee_id") REFERENCES "auth"."users"("id");



ALTER TABLE ONLY "public"."friends"
    ADD CONSTRAINT "friends_user_id_fkey" FOREIGN KEY ("requester_id") REFERENCES "auth"."users"("id");



ALTER TABLE ONLY "public"."habit_blocks"
    ADD CONSTRAINT "habit_blocks_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_buddies"
    ADD CONSTRAINT "habit_buddies_buddy_user_id_fkey" FOREIGN KEY ("buddy_user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_buddies"
    ADD CONSTRAINT "habit_buddies_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_buddy_invites"
    ADD CONSTRAINT "habit_buddy_invites_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_buddy_invites"
    ADD CONSTRAINT "habit_buddy_invites_invitee_user_id_fkey" FOREIGN KEY ("invitee_user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_buddy_invites"
    ADD CONSTRAINT "habit_buddy_invites_inviter_user_id_fkey" FOREIGN KEY ("inviter_user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_buddy_progress"
    ADD CONSTRAINT "habit_buddy_progress_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_buddy_progress"
    ADD CONSTRAINT "habit_buddy_progress_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_occurrences"
    ADD CONSTRAINT "habit_occurrences_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_progress"
    ADD CONSTRAINT "habit_progress_occurrence_id_fkey" FOREIGN KEY ("occurrence_id") REFERENCES "public"."habit_occurrences"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_recurrence_days"
    ADD CONSTRAINT "habit_recurrence_days_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_recurrences"
    ADD CONSTRAINT "habit_recurrences_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_reflection_messages"
    ADD CONSTRAINT "habit_reflection_messages_reflection_id_fkey" FOREIGN KEY ("reflection_id") REFERENCES "public"."habit_reflections"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_reflections"
    ADD CONSTRAINT "habit_reflections_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_reflections"
    ADD CONSTRAINT "habit_reflections_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_reminders"
    ADD CONSTRAINT "habit_reminders_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_schedule"
    ADD CONSTRAINT "habit_schedule_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_timer"
    ADD CONSTRAINT "habit_timer_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habit_track_goal"
    ADD CONSTRAINT "habit_track_goal_habit_id_fkey" FOREIGN KEY ("habit_id") REFERENCES "public"."habits"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habits"
    ADD CONSTRAINT "habits_vision_group_id_fkey" FOREIGN KEY ("vision_group_id") REFERENCES "public"."vision_groups"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."likes"
    ADD CONSTRAINT "likes_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."likes"
    ADD CONSTRAINT "likes_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."likes"
    ADD CONSTRAINT "likes_vision_capture_id_fkey" FOREIGN KEY ("vision_capture_id") REFERENCES "public"."vision_captures"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."offer_code_inventory"
    ADD CONSTRAINT "offer_code_inventory_assigned_user_id_fkey" FOREIGN KEY ("assigned_user_id") REFERENCES "auth"."users"("id");



ALTER TABLE ONLY "public"."posts"
    ADD CONSTRAINT "posts_vision_capture_id_fkey" FOREIGN KEY ("vision_capture_id") REFERENCES "public"."vision_captures"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."referral_codes"
    ADD CONSTRAINT "referral_codes_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."user_profiles"
    ADD CONSTRAINT "user_profiles_auth_fk" FOREIGN KEY ("id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."user_reports"
    ADD CONSTRAINT "user_reports_reported_user_id_fkey" FOREIGN KEY ("reported_user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."user_reports"
    ADD CONSTRAINT "user_reports_reporter_id_fkey" FOREIGN KEY ("reporter_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."vision_captures"
    ADD CONSTRAINT "vision_captures_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."vision_captures"
    ADD CONSTRAINT "vision_captures_vision_group_id_fkey" FOREIGN KEY ("vision_group_id") REFERENCES "public"."vision_groups"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."vision_group_blocks"
    ADD CONSTRAINT "vision_group_blocks_vision_group_id_fkey" FOREIGN KEY ("vision_group_id") REFERENCES "public"."vision_groups"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."vision_groups"
    ADD CONSTRAINT "vision_groups_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."habits"
    ADD CONSTRAINT "visions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id");



ALTER TABLE ONLY "public"."widget_push_tokens"
    ADD CONSTRAINT "widget_push_tokens_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



CREATE POLICY "Users can report others" ON "public"."user_reports" FOR INSERT WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "reporter_id"));



CREATE POLICY "Users can view own reports" ON "public"."user_reports" FOR SELECT USING ((( SELECT "auth"."uid"() AS "uid") = "reporter_id"));



ALTER TABLE "public"."boosts" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "boosts_delete_booster_or_owner" ON "public"."boosts" FOR DELETE TO "authenticated" USING (((( SELECT "auth"."uid"() AS "uid") = "booster_id") OR (( SELECT "auth"."uid"() AS "uid") = "user_id")));



CREATE POLICY "boosts_insert_booster_or_owner" ON "public"."boosts" FOR INSERT TO "authenticated" WITH CHECK (((( SELECT "auth"."uid"() AS "uid") = "booster_id") OR (( SELECT "auth"."uid"() AS "uid") = "user_id")));



CREATE POLICY "boosts_select_all_authenticated" ON "public"."boosts" FOR SELECT TO "authenticated" USING (true);



CREATE POLICY "boosts_select_owner_booster_or_vision_owner" ON "public"."boosts" FOR SELECT TO "authenticated" USING ((("user_id" = ( SELECT "auth"."uid"() AS "uid")) OR ("booster_id" = ( SELECT "auth"."uid"() AS "uid")) OR (EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "boosts"."vision_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))));



CREATE POLICY "boosts_update_booster_or_owner" ON "public"."boosts" FOR UPDATE TO "authenticated" USING (((( SELECT "auth"."uid"() AS "uid") = "booster_id") OR (( SELECT "auth"."uid"() AS "uid") = "user_id"))) WITH CHECK (((( SELECT "auth"."uid"() AS "uid") = "booster_id") OR (( SELECT "auth"."uid"() AS "uid") = "user_id")));



ALTER TABLE "public"."comments" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "comments_owner_delete" ON "public"."comments" FOR DELETE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "comments_owner_insert" ON "public"."comments" FOR INSERT TO "authenticated" WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "comments_owner_update" ON "public"."comments" FOR UPDATE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id")) WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "comments_select_post_visible" ON "public"."comments" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."posts" "p"
  WHERE (("p"."id" = "comments"."post_id") AND (("p"."user_id" = ( SELECT "auth"."uid"() AS "uid")) OR (EXISTS ( SELECT 1
           FROM "public"."friends" "f"
          WHERE (("f"."status" = 'accepted'::"public"."friend_status") AND ((("f"."requester_id" = ( SELECT "auth"."uid"() AS "uid")) AND ("f"."addressee_id" = "p"."user_id")) OR (("f"."addressee_id" = ( SELECT "auth"."uid"() AS "uid")) AND ("f"."requester_id" = "p"."user_id")))))))))));



ALTER TABLE "public"."device_tokens" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "device_tokens_delete_own" ON "public"."device_tokens" FOR DELETE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "device_tokens_insert_own" ON "public"."device_tokens" FOR INSERT TO "authenticated" WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "device_tokens_select_own" ON "public"."device_tokens" FOR SELECT TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "device_tokens_update_own" ON "public"."device_tokens" FOR UPDATE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



ALTER TABLE "public"."friends" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "friends_insert_requester_only" ON "public"."friends" FOR INSERT TO "authenticated" WITH CHECK (((( SELECT "auth"."uid"() AS "uid") = "requester_id") AND ("addressee_id" <> "requester_id") AND (("referral_code_used" IS NULL) OR ("referral_code_used" = ( SELECT "rc"."code"
   FROM "public"."referral_codes" "rc"
  WHERE ("rc"."user_id" = "friends"."addressee_id")
 LIMIT 1)))));



CREATE POLICY "friends_participants_delete" ON "public"."friends" FOR DELETE TO "authenticated" USING ((("requester_id" = ( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid")) OR ("addressee_id" = ( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid"))));



CREATE POLICY "friends_participants_select" ON "public"."friends" FOR SELECT TO "authenticated" USING ((("requester_id" = ( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid")) OR ("addressee_id" = ( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid"))));



CREATE POLICY "friends_participants_update" ON "public"."friends" FOR UPDATE TO "authenticated" USING ((("requester_id" = ( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid")) OR ("addressee_id" = ( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid")))) WITH CHECK ((("requester_id" = ( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid")) OR ("addressee_id" = ( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid"))));



ALTER TABLE "public"."habit_blocks" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."habit_buddies" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_buddies_delete_owner_or_buddy" ON "public"."habit_buddies" FOR DELETE TO "authenticated" USING (((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_buddies"."habit_id") AND ("h"."user_id" = "auth"."uid"())))) OR ("buddy_user_id" = "auth"."uid"())));



CREATE POLICY "habit_buddies_insert_owner" ON "public"."habit_buddies" FOR INSERT TO "authenticated" WITH CHECK ((("buddy_user_id" <> "auth"."uid"()) AND (EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_buddies"."habit_id") AND ("h"."user_id" = "auth"."uid"()))))));



CREATE POLICY "habit_buddies_select_owner_or_buddy" ON "public"."habit_buddies" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_buddies"."habit_id") AND (("h"."user_id" = "auth"."uid"()) OR ("habit_buddies"."buddy_user_id" = "auth"."uid"()))))));



CREATE POLICY "habit_buddies_update_owner" ON "public"."habit_buddies" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_buddies"."habit_id") AND ("h"."user_id" = "auth"."uid"()))))) WITH CHECK ((("buddy_user_id" <> "auth"."uid"()) AND (EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_buddies"."habit_id") AND ("h"."user_id" = "auth"."uid"()))))));



ALTER TABLE "public"."habit_buddy_invites" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_buddy_invites_delete_inviter" ON "public"."habit_buddy_invites" FOR DELETE TO "authenticated" USING (("inviter_user_id" = "auth"."uid"()));



CREATE POLICY "habit_buddy_invites_insert_owner" ON "public"."habit_buddy_invites" FOR INSERT TO "authenticated" WITH CHECK ((("inviter_user_id" = "auth"."uid"()) AND ("inviter_user_id" <> "invitee_user_id") AND (EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_buddy_invites"."habit_id") AND ("h"."user_id" = "auth"."uid"()))))));



CREATE POLICY "habit_buddy_invites_select_participants" ON "public"."habit_buddy_invites" FOR SELECT TO "authenticated" USING ((("inviter_user_id" = "auth"."uid"()) OR ("invitee_user_id" = "auth"."uid"())));



CREATE POLICY "habit_buddy_invites_update_participants" ON "public"."habit_buddy_invites" FOR UPDATE TO "authenticated" USING ((("inviter_user_id" = "auth"."uid"()) OR ("invitee_user_id" = "auth"."uid"()))) WITH CHECK ((("inviter_user_id" = "auth"."uid"()) OR ("invitee_user_id" = "auth"."uid"())));



ALTER TABLE "public"."habit_buddy_progress" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_buddy_progress_delete_self" ON "public"."habit_buddy_progress" FOR DELETE TO "authenticated" USING (("user_id" = "auth"."uid"()));



CREATE POLICY "habit_buddy_progress_insert_self" ON "public"."habit_buddy_progress" FOR INSERT TO "authenticated" WITH CHECK ((("user_id" = "auth"."uid"()) AND ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_buddy_progress"."habit_id") AND ("h"."user_id" = "auth"."uid"())))) OR (EXISTS ( SELECT 1
   FROM "public"."habit_buddies" "hb"
  WHERE (("hb"."habit_id" = "habit_buddy_progress"."habit_id") AND ("hb"."buddy_user_id" = "auth"."uid"())))))));



CREATE POLICY "habit_buddy_progress_select_participants" ON "public"."habit_buddy_progress" FOR SELECT TO "authenticated" USING (((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_buddy_progress"."habit_id") AND ("h"."user_id" = "auth"."uid"())))) OR (EXISTS ( SELECT 1
   FROM "public"."habit_buddies" "hb"
  WHERE (("hb"."habit_id" = "habit_buddy_progress"."habit_id") AND ("hb"."buddy_user_id" = "auth"."uid"()))))));



CREATE POLICY "habit_buddy_progress_update_self" ON "public"."habit_buddy_progress" FOR UPDATE TO "authenticated" USING ((("user_id" = "auth"."uid"()) AND ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_buddy_progress"."habit_id") AND ("h"."user_id" = "auth"."uid"())))) OR (EXISTS ( SELECT 1
   FROM "public"."habit_buddies" "hb"
  WHERE (("hb"."habit_id" = "habit_buddy_progress"."habit_id") AND ("hb"."buddy_user_id" = "auth"."uid"()))))))) WITH CHECK ((("user_id" = "auth"."uid"()) AND ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_buddy_progress"."habit_id") AND ("h"."user_id" = "auth"."uid"())))) OR (EXISTS ( SELECT 1
   FROM "public"."habit_buddies" "hb"
  WHERE (("hb"."habit_id" = "habit_buddy_progress"."habit_id") AND ("hb"."buddy_user_id" = "auth"."uid"())))))));



ALTER TABLE "public"."habit_occurrences" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_occurrences_delete" ON "public"."habit_occurrences" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_occurrences"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_occurrences_insert" ON "public"."habit_occurrences" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_occurrences"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_occurrences_select_public" ON "public"."habit_occurrences" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_occurrences"."habit_id") AND (COALESCE("h"."visibility", 'public'::"text") = 'public'::"text")))));



CREATE POLICY "habit_occurrences_update" ON "public"."habit_occurrences" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_occurrences"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_occurrences"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_owner_can_delete_blocks" ON "public"."habit_blocks" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_blocks"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_owner_can_insert_blocks" ON "public"."habit_blocks" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_blocks"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_owner_can_read_blocks" ON "public"."habit_blocks" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_blocks"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_owner_can_update_blocks" ON "public"."habit_blocks" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_blocks"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_blocks"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



ALTER TABLE "public"."habit_progress" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_progress_delete" ON "public"."habit_progress" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM ("public"."habit_occurrences" "o"
     JOIN "public"."habits" "h" ON (("h"."id" = "o"."habit_id")))
  WHERE (("o"."id" = "habit_progress"."occurrence_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_progress_insert" ON "public"."habit_progress" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM ("public"."habit_occurrences" "o"
     JOIN "public"."habits" "h" ON (("h"."id" = "o"."habit_id")))
  WHERE (("o"."id" = "habit_progress"."occurrence_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_progress_select_public" ON "public"."habit_progress" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM ("public"."habit_occurrences" "o"
     JOIN "public"."habits" "h" ON (("h"."id" = "o"."habit_id")))
  WHERE (("o"."id" = "habit_progress"."occurrence_id") AND (COALESCE("h"."visibility", 'public'::"text") = 'public'::"text")))));



CREATE POLICY "habit_progress_update" ON "public"."habit_progress" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM ("public"."habit_occurrences" "o"
     JOIN "public"."habits" "h" ON (("h"."id" = "o"."habit_id")))
  WHERE (("o"."id" = "habit_progress"."occurrence_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM ("public"."habit_occurrences" "o"
     JOIN "public"."habits" "h" ON (("h"."id" = "o"."habit_id")))
  WHERE (("o"."id" = "habit_progress"."occurrence_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



ALTER TABLE "public"."habit_recurrence_days" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_recurrence_days_delete" ON "public"."habit_recurrence_days" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_recurrence_days"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_recurrence_days_insert" ON "public"."habit_recurrence_days" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_recurrence_days"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_recurrence_days_select_all_authenticated" ON "public"."habit_recurrence_days" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE ("h"."id" = "habit_recurrence_days"."habit_id"))));



CREATE POLICY "habit_recurrence_days_update" ON "public"."habit_recurrence_days" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_recurrence_days"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_recurrence_days"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



ALTER TABLE "public"."habit_recurrences" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_recurrences_delete" ON "public"."habit_recurrences" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_recurrences"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_recurrences_insert" ON "public"."habit_recurrences" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_recurrences"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_recurrences_select_all_authenticated" ON "public"."habit_recurrences" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE ("h"."id" = "habit_recurrences"."habit_id"))));



CREATE POLICY "habit_recurrences_update" ON "public"."habit_recurrences" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_recurrences"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_recurrences"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



ALTER TABLE "public"."habit_reflection_messages" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_reflection_messages_delete_owner" ON "public"."habit_reflection_messages" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habit_reflections" "r"
  WHERE (("r"."id" = "habit_reflection_messages"."reflection_id") AND ("r"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_reflection_messages_insert_owner" ON "public"."habit_reflection_messages" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habit_reflections" "r"
  WHERE (("r"."id" = "habit_reflection_messages"."reflection_id") AND ("r"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_reflection_messages_select_owner" ON "public"."habit_reflection_messages" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habit_reflections" "r"
  WHERE (("r"."id" = "habit_reflection_messages"."reflection_id") AND ("r"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_reflection_messages_update_owner" ON "public"."habit_reflection_messages" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habit_reflections" "r"
  WHERE (("r"."id" = "habit_reflection_messages"."reflection_id") AND ("r"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habit_reflections" "r"
  WHERE (("r"."id" = "habit_reflection_messages"."reflection_id") AND ("r"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



ALTER TABLE "public"."habit_reflections" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_reflections_delete_owner" ON "public"."habit_reflections" FOR DELETE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "habit_reflections_insert_owner" ON "public"."habit_reflections" FOR INSERT TO "authenticated" WITH CHECK (((( SELECT "auth"."uid"() AS "uid") = "user_id") AND (EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_reflections"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))));



CREATE POLICY "habit_reflections_select_owner" ON "public"."habit_reflections" FOR SELECT TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "habit_reflections_update_owner" ON "public"."habit_reflections" FOR UPDATE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id")) WITH CHECK (((( SELECT "auth"."uid"() AS "uid") = "user_id") AND (EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_reflections"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))));



ALTER TABLE "public"."habit_reminders" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_reminders_delete" ON "public"."habit_reminders" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_reminders"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_reminders_insert" ON "public"."habit_reminders" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_reminders"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_reminders_select_all_authenticated" ON "public"."habit_reminders" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE ("h"."id" = "habit_reminders"."habit_id"))));



CREATE POLICY "habit_reminders_update" ON "public"."habit_reminders" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_reminders"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_reminders"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



ALTER TABLE "public"."habit_schedule" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_schedule_delete" ON "public"."habit_schedule" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_schedule"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_schedule_insert" ON "public"."habit_schedule" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_schedule"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_schedule_select_all_authenticated" ON "public"."habit_schedule" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE ("h"."id" = "habit_schedule"."habit_id"))));



CREATE POLICY "habit_schedule_update" ON "public"."habit_schedule" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_schedule"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_schedule"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



ALTER TABLE "public"."habit_timer" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_timer_delete" ON "public"."habit_timer" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_timer"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_timer_insert" ON "public"."habit_timer" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_timer"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_timer_select_all_authenticated" ON "public"."habit_timer" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE ("h"."id" = "habit_timer"."habit_id"))));



CREATE POLICY "habit_timer_update" ON "public"."habit_timer" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_timer"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_timer"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



ALTER TABLE "public"."habit_track_goal" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habit_track_goal_delete" ON "public"."habit_track_goal" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_track_goal"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_track_goal_insert" ON "public"."habit_track_goal" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_track_goal"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "habit_track_goal_select" ON "public"."habit_track_goal" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_track_goal"."habit_id") AND (("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")) OR ("h"."visibility" = 'public'::"text"))))));



CREATE POLICY "habit_track_goal_update" ON "public"."habit_track_goal" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_track_goal"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."habits" "h"
  WHERE (("h"."id" = "habit_track_goal"."habit_id") AND ("h"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



ALTER TABLE "public"."habits" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "habits_delete" ON "public"."habits" FOR DELETE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "habits_insert" ON "public"."habits" FOR INSERT TO "authenticated" WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "habits_select_all_authenticated" ON "public"."habits" FOR SELECT TO "authenticated" USING (true);



CREATE POLICY "habits_update" ON "public"."habits" FOR UPDATE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id")) WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



ALTER TABLE "public"."likes" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "likes_owner_delete" ON "public"."likes" FOR DELETE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "likes_owner_insert" ON "public"."likes" FOR INSERT TO "authenticated" WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "likes_owner_update" ON "public"."likes" FOR UPDATE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id")) WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "likes_select_post_visible" ON "public"."likes" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."posts" "p"
  WHERE (("p"."id" = "likes"."post_id") AND (("p"."user_id" = ( SELECT "auth"."uid"() AS "uid")) OR (EXISTS ( SELECT 1
           FROM "public"."friends" "f"
          WHERE (("f"."status" = 'accepted'::"public"."friend_status") AND ((("f"."requester_id" = ( SELECT "auth"."uid"() AS "uid")) AND ("f"."addressee_id" = "p"."user_id")) OR (("f"."addressee_id" = ( SELECT "auth"."uid"() AS "uid")) AND ("f"."requester_id" = "p"."user_id")))))))))));



ALTER TABLE "public"."offer_code_inventory" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "offer_code_inventory_select_own" ON "public"."offer_code_inventory" FOR SELECT TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "assigned_user_id"));



ALTER TABLE "public"."posts" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "posts_owner_delete" ON "public"."posts" FOR DELETE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "posts_owner_insert" ON "public"."posts" FOR INSERT TO "authenticated" WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "posts_owner_update" ON "public"."posts" FOR UPDATE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id")) WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "posts_select_all_authenticated" ON "public"."posts" FOR SELECT TO "authenticated" USING (true);



CREATE POLICY "profiles_owner_update" ON "public"."user_profiles" FOR UPDATE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "id")) WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "id"));



CREATE POLICY "profiles_owner_write" ON "public"."user_profiles" FOR INSERT TO "authenticated" WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "id"));



CREATE POLICY "profiles_select_all_authenticated" ON "public"."user_profiles" FOR SELECT TO "authenticated" USING (true);



ALTER TABLE "public"."referral_codes" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "referral_codes_select_own" ON "public"."referral_codes" FOR SELECT TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



ALTER TABLE "public"."user_profiles" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."user_reports" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "vc_friends_select" ON "public"."vision_captures" FOR SELECT TO "authenticated" USING ((("user_id" <> ( SELECT "auth"."uid"() AS "uid")) AND (EXISTS ( SELECT 1
   FROM "public"."friends" "f"
  WHERE (("f"."status" = 'accepted'::"public"."friend_status") AND ((("f"."requester_id" = "vision_captures"."user_id") AND ("f"."addressee_id" = ( SELECT "auth"."uid"() AS "uid"))) OR (("f"."addressee_id" = "vision_captures"."user_id") AND ("f"."requester_id" = ( SELECT "auth"."uid"() AS "uid")))))))));



CREATE POLICY "vc_owner_delete" ON "public"."vision_captures" FOR DELETE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "vc_owner_insert" ON "public"."vision_captures" FOR INSERT TO "authenticated" WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "vc_owner_select" ON "public"."vision_captures" FOR SELECT TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "vc_owner_update" ON "public"."vision_captures" FOR UPDATE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id")) WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "vision owner can delete blocks" ON "public"."vision_group_blocks" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."vision_groups" "vg"
  WHERE (("vg"."id" = "vision_group_blocks"."vision_group_id") AND ("vg"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "vision owner can insert blocks" ON "public"."vision_group_blocks" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."vision_groups" "vg"
  WHERE (("vg"."id" = "vision_group_blocks"."vision_group_id") AND ("vg"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "vision owner can read blocks" ON "public"."vision_group_blocks" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."vision_groups" "vg"
  WHERE (("vg"."id" = "vision_group_blocks"."vision_group_id") AND ("vg"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "vision owner can update blocks" ON "public"."vision_group_blocks" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."vision_groups" "vg"
  WHERE (("vg"."id" = "vision_group_blocks"."vision_group_id") AND ("vg"."user_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."vision_groups" "vg"
  WHERE (("vg"."id" = "vision_group_blocks"."vision_group_id") AND ("vg"."user_id" = ( SELECT "auth"."uid"() AS "uid"))))));



ALTER TABLE "public"."vision_captures" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."vision_group_blocks" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."vision_groups" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "vision_groups_delete_own" ON "public"."vision_groups" FOR DELETE TO "authenticated" USING ((( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid") = "user_id"));



CREATE POLICY "vision_groups_insert_own" ON "public"."vision_groups" FOR INSERT TO "authenticated" WITH CHECK ((( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid") = "user_id"));



CREATE POLICY "vision_groups_select_all_authenticated" ON "public"."vision_groups" FOR SELECT TO "authenticated" USING (true);



CREATE POLICY "vision_groups_update_own" ON "public"."vision_groups" FOR UPDATE TO "authenticated" USING ((( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid") = "user_id")) WITH CHECK ((( SELECT ( SELECT ( SELECT ( SELECT ( SELECT "auth"."uid"() AS "uid") AS "uid") AS "uid") AS "uid") AS "uid") = "user_id"));



ALTER TABLE "public"."widget_push_tokens" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "widget_push_tokens_delete_own" ON "public"."widget_push_tokens" FOR DELETE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "widget_push_tokens_insert_own" ON "public"."widget_push_tokens" FOR INSERT TO "authenticated" WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "widget_push_tokens_select_own" ON "public"."widget_push_tokens" FOR SELECT TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



CREATE POLICY "widget_push_tokens_update_own" ON "public"."widget_push_tokens" FOR UPDATE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "user_id"));



GRANT USAGE ON SCHEMA "public" TO "postgres";
GRANT USAGE ON SCHEMA "public" TO "anon";
GRANT USAGE ON SCHEMA "public" TO "authenticated";
GRANT USAGE ON SCHEMA "public" TO "service_role";



GRANT ALL ON FUNCTION "public"."_attach_habits_to_foundation"() TO "anon";
GRANT ALL ON FUNCTION "public"."_attach_habits_to_foundation"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."_attach_habits_to_foundation"() TO "service_role";



GRANT ALL ON FUNCTION "public"."accept_habit_buddy_invite"("p_invite_id" "uuid") TO "anon";
GRANT ALL ON FUNCTION "public"."accept_habit_buddy_invite"("p_invite_id" "uuid") TO "authenticated";
GRANT ALL ON FUNCTION "public"."accept_habit_buddy_invite"("p_invite_id" "uuid") TO "service_role";



GRANT ALL ON FUNCTION "public"."calculate_user_percentile_rank"("p_user_id" "uuid") TO "anon";
GRANT ALL ON FUNCTION "public"."calculate_user_percentile_rank"("p_user_id" "uuid") TO "authenticated";
GRANT ALL ON FUNCTION "public"."calculate_user_percentile_rank"("p_user_id" "uuid") TO "service_role";



GRANT ALL ON FUNCTION "public"."check_habit_group_owner_match"() TO "anon";
GRANT ALL ON FUNCTION "public"."check_habit_group_owner_match"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."check_habit_group_owner_match"() TO "service_role";



GRANT ALL ON FUNCTION "public"."create_habit_reflection_with_messages"("p_habit_id" "uuid", "p_user_id" "uuid", "p_question" "text", "p_headline" "text", "p_note" "text", "p_messages" "jsonb") TO "anon";
GRANT ALL ON FUNCTION "public"."create_habit_reflection_with_messages"("p_habit_id" "uuid", "p_user_id" "uuid", "p_question" "text", "p_headline" "text", "p_note" "text", "p_messages" "jsonb") TO "authenticated";
GRANT ALL ON FUNCTION "public"."create_habit_reflection_with_messages"("p_habit_id" "uuid", "p_user_id" "uuid", "p_question" "text", "p_headline" "text", "p_note" "text", "p_messages" "jsonb") TO "service_role";



GRANT ALL ON FUNCTION "public"."delete_expired_posts"() TO "anon";
GRANT ALL ON FUNCTION "public"."delete_expired_posts"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."delete_expired_posts"() TO "service_role";



GRANT ALL ON FUNCTION "public"."enforce_child_payloads"() TO "anon";
GRANT ALL ON FUNCTION "public"."enforce_child_payloads"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."enforce_child_payloads"() TO "service_role";



GRANT ALL ON FUNCTION "public"."enforce_habit_payloads"() TO "anon";
GRANT ALL ON FUNCTION "public"."enforce_habit_payloads"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."enforce_habit_payloads"() TO "service_role";



GRANT ALL ON FUNCTION "public"."ensure_habit_occurrences"("p_start_date" "date", "p_end_date" "date") TO "anon";
GRANT ALL ON FUNCTION "public"."ensure_habit_occurrences"("p_start_date" "date", "p_end_date" "date") TO "authenticated";
GRANT ALL ON FUNCTION "public"."ensure_habit_occurrences"("p_start_date" "date", "p_end_date" "date") TO "service_role";



GRANT ALL ON FUNCTION "public"."get_day_streak"("user_uuid" "uuid") TO "anon";
GRANT ALL ON FUNCTION "public"."get_day_streak"("user_uuid" "uuid") TO "authenticated";
GRANT ALL ON FUNCTION "public"."get_day_streak"("user_uuid" "uuid") TO "service_role";



GRANT ALL ON FUNCTION "public"."get_referral_summary"() TO "anon";
GRANT ALL ON FUNCTION "public"."get_referral_summary"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."get_referral_summary"() TO "service_role";



REVOKE ALL ON FUNCTION "public"."get_secrets"("secret_names" "text"[]) FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."get_secrets"("secret_names" "text"[]) TO "anon";
GRANT ALL ON FUNCTION "public"."get_secrets"("secret_names" "text"[]) TO "authenticated";
GRANT ALL ON FUNCTION "public"."get_secrets"("secret_names" "text"[]) TO "service_role";



GRANT ALL ON FUNCTION "public"."get_user_percentile"("p_user_id" "uuid") TO "anon";
GRANT ALL ON FUNCTION "public"."get_user_percentile"("p_user_id" "uuid") TO "authenticated";
GRANT ALL ON FUNCTION "public"."get_user_percentile"("p_user_id" "uuid") TO "service_role";



GRANT ALL ON FUNCTION "public"."habits_done_today"("user_uuid" "uuid") TO "anon";
GRANT ALL ON FUNCTION "public"."habits_done_today"("user_uuid" "uuid") TO "authenticated";
GRANT ALL ON FUNCTION "public"."habits_done_today"("user_uuid" "uuid") TO "service_role";



GRANT ALL ON FUNCTION "public"."handle_new_auth_user"() TO "anon";
GRANT ALL ON FUNCTION "public"."handle_new_auth_user"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."handle_new_auth_user"() TO "service_role";



GRANT ALL ON FUNCTION "public"."lookup_referral_code"("p_code" "text") TO "anon";
GRANT ALL ON FUNCTION "public"."lookup_referral_code"("p_code" "text") TO "authenticated";
GRANT ALL ON FUNCTION "public"."lookup_referral_code"("p_code" "text") TO "service_role";



REVOKE ALL ON FUNCTION "public"."notify_boost_insert"() FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."notify_boost_insert"() TO "service_role";



REVOKE ALL ON FUNCTION "public"."notify_friend_request_insert"() FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."notify_friend_request_insert"() TO "anon";
GRANT ALL ON FUNCTION "public"."notify_friend_request_insert"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."notify_friend_request_insert"() TO "service_role";



GRANT ALL ON FUNCTION "public"."set_boosts_day_key"() TO "anon";
GRANT ALL ON FUNCTION "public"."set_boosts_day_key"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."set_boosts_day_key"() TO "service_role";



GRANT ALL ON FUNCTION "public"."set_updated_at"() TO "anon";
GRANT ALL ON FUNCTION "public"."set_updated_at"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."set_updated_at"() TO "service_role";



GRANT ALL ON FUNCTION "public"."start_habit_occurrence"("habit_id" "uuid", "day_key" "text", "start_at" timestamp with time zone) TO "anon";
GRANT ALL ON FUNCTION "public"."start_habit_occurrence"("habit_id" "uuid", "day_key" "text", "start_at" timestamp with time zone) TO "authenticated";
GRANT ALL ON FUNCTION "public"."start_habit_occurrence"("habit_id" "uuid", "day_key" "text", "start_at" timestamp with time zone) TO "service_role";



GRANT ALL ON FUNCTION "public"."start_habit_occurrence_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_start_at" timestamp with time zone, "p_if_match" timestamp with time zone) TO "anon";
GRANT ALL ON FUNCTION "public"."start_habit_occurrence_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_start_at" timestamp with time zone, "p_if_match" timestamp with time zone) TO "authenticated";
GRANT ALL ON FUNCTION "public"."start_habit_occurrence_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_start_at" timestamp with time zone, "p_if_match" timestamp with time zone) TO "service_role";



GRANT ALL ON FUNCTION "public"."tap_boost"("vision_uuid" "uuid", "target_user_uuid" "uuid", "booster_uuid" "uuid") TO "anon";
GRANT ALL ON FUNCTION "public"."tap_boost"("vision_uuid" "uuid", "target_user_uuid" "uuid", "booster_uuid" "uuid") TO "authenticated";
GRANT ALL ON FUNCTION "public"."tap_boost"("vision_uuid" "uuid", "target_user_uuid" "uuid", "booster_uuid" "uuid") TO "service_role";



GRANT ALL ON FUNCTION "public"."uncomplete_habit_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_if_match" timestamp with time zone) TO "anon";
GRANT ALL ON FUNCTION "public"."uncomplete_habit_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_if_match" timestamp with time zone) TO "authenticated";
GRANT ALL ON FUNCTION "public"."uncomplete_habit_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_if_match" timestamp with time zone) TO "service_role";



GRANT ALL ON FUNCTION "public"."update_all_user_percentiles"() TO "anon";
GRANT ALL ON FUNCTION "public"."update_all_user_percentiles"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."update_all_user_percentiles"() TO "service_role";



GRANT ALL ON FUNCTION "public"."upsert_habit_progress"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean) TO "anon";
GRANT ALL ON FUNCTION "public"."upsert_habit_progress"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean) TO "authenticated";
GRANT ALL ON FUNCTION "public"."upsert_habit_progress"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean) TO "service_role";



GRANT ALL ON FUNCTION "public"."upsert_habit_progress_actor"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean, "p_is_skipped" boolean) TO "anon";
GRANT ALL ON FUNCTION "public"."upsert_habit_progress_actor"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean, "p_is_skipped" boolean) TO "authenticated";
GRANT ALL ON FUNCTION "public"."upsert_habit_progress_actor"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean, "p_is_skipped" boolean) TO "service_role";



GRANT ALL ON FUNCTION "public"."upsert_habit_progress_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean, "p_if_match" timestamp with time zone) TO "anon";
GRANT ALL ON FUNCTION "public"."upsert_habit_progress_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean, "p_if_match" timestamp with time zone) TO "authenticated";
GRANT ALL ON FUNCTION "public"."upsert_habit_progress_cas"("p_habit_id" "uuid", "p_day_key" "text", "p_value" double precision, "p_unit" "text", "p_completed" boolean, "p_if_match" timestamp with time zone) TO "service_role";



GRANT ALL ON FUNCTION "public"."validate_habit_buddy_invite"() TO "anon";
GRANT ALL ON FUNCTION "public"."validate_habit_buddy_invite"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."validate_habit_buddy_invite"() TO "service_role";



GRANT ALL ON FUNCTION "public"."validate_habit_buddy_link"() TO "anon";
GRANT ALL ON FUNCTION "public"."validate_habit_buddy_link"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."validate_habit_buddy_link"() TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."boosts" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."boosts" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."boosts" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."comments" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE ON TABLE "public"."comments" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."comments" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."device_tokens" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."device_tokens" TO "authenticated";
GRANT ALL ON TABLE "public"."device_tokens" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."friends" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."friends" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."friends" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_blocks" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_blocks" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_blocks" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_buddies" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_buddies" TO "authenticated";
GRANT ALL ON TABLE "public"."habit_buddies" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_buddy_invites" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_buddy_invites" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_buddy_invites" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_buddy_progress" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_buddy_progress" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_buddy_progress" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_recurrence_days" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_recurrence_days" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_recurrence_days" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_recurrences" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_recurrences" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_recurrences" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_schedule" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_schedule" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_schedule" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_timer" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_timer" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_timer" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_track_goal" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_track_goal" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_track_goal" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habits" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habits" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habits" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_details" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_details" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_details" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_occurrences" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_occurrences" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_occurrences" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_progress" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_progress" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_progress" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_reflection_messages" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_reflection_messages" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_reflection_messages" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_reflections" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_reflections" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_reflections" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_reminders" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_reminders" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."habit_reminders" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."likes" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."likes" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."likes" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."offer_code_inventory" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."offer_code_inventory" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."offer_code_inventory" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."posts" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."posts" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."posts" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."referral_codes" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."referral_codes" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."referral_codes" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."user_profiles" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."user_profiles" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."user_profiles" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."user_reports" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."user_reports" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."user_reports" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_buddies" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_buddies" TO "authenticated";
GRANT ALL ON TABLE "public"."v_habit_buddies" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_buddy_invites_incoming" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_buddy_invites_incoming" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_buddy_invites_incoming" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_buddy_progress_status" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_buddy_progress_status" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_buddy_progress_status" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_occurrences_progress" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_occurrences_progress" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_occurrences_progress" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_occurrences_progress_actor" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_occurrences_progress_actor" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_occurrences_progress_actor" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_summaries" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_summaries" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habit_summaries" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habits_full" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habits_full" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habits_full" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habits_full_with_blocks" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habits_full_with_blocks" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habits_full_with_blocks" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habits_in_progress" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habits_in_progress" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."v_habits_in_progress" TO "service_role";



GRANT SELECT ON TABLE "public"."v_rls_status" TO "authenticated";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."vision_captures" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."vision_captures" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."vision_captures" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."vision_group_blocks" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."vision_group_blocks" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."vision_group_blocks" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."vision_groups" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."vision_groups" TO "authenticated";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."vision_groups" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."widget_push_tokens" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLE "public"."widget_push_tokens" TO "authenticated";
GRANT ALL ON TABLE "public"."widget_push_tokens" TO "service_role";



ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES TO "postgres";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES TO "anon";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES TO "authenticated";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES TO "service_role";






ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS TO "postgres";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS TO "anon";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS TO "authenticated";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS TO "service_role";






ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLES TO "postgres";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLES TO "anon";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLES TO "authenticated";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,UPDATE ON TABLES TO "service_role";







