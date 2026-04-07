drop trigger if exists set_updated_at_unlock_requests on public.unlock_requests;

create trigger set_updated_at_unlock_requests
before update on public.unlock_requests
for each row
execute function public.set_updated_at();
