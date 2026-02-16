-- Ensures referral code generation works regardless of caller search_path.
-- This fixes auth sign-up/sign-in flows that create new users (including Apple Sign In).
create or replace function private.generate_referral_code()
returns text
language plpgsql
set search_path = 'private', 'public', 'extensions'
as $function$
declare
  new_code text;
begin
  loop
    new_code := upper(
      substr(encode(extensions.gen_random_bytes(4), 'hex'), 1, 6)
    );
    exit when not exists (
      select 1
      from public.referral_codes rc
      where lower(rc.code) = lower(new_code)
    );
  end loop;
  return new_code;
end;
$function$;
