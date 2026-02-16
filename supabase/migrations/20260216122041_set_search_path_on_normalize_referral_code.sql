-- Security hardening: pin search_path on trigger function.
create or replace function private.normalize_referral_code()
returns trigger
language plpgsql
set search_path = 'private', 'public'
as $function$
begin
  if new.referral_code_used is not null then
    new.referral_code_used := upper(trim(new.referral_code_used));
  end if;
  return new;
end;
$function$;
