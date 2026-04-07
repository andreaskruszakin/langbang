alter table public.unlock_requests
add column if not exists requested_application_token text,
add column if not exists requested_category_token text;
