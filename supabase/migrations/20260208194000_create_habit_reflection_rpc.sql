create or replace function public.create_habit_reflection_with_messages(
  p_habit_id uuid,
  p_user_id uuid,
  p_question text,
  p_headline text,
  p_note text,
  p_messages jsonb default '[]'::jsonb
)
returns table (
  id uuid,
  habit_id uuid,
  user_id uuid,
  question text,
  headline text,
  note text,
  created_at timestamptz,
  updated_at timestamptz,
  message_count integer
)
language plpgsql
security invoker
set search_path = public
as $$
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

grant execute on function public.create_habit_reflection_with_messages(
  uuid,
  uuid,
  text,
  text,
  text,
  jsonb
) to authenticated;
