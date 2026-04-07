create policy "Requester deletes own pending unlock requests"
on public.unlock_requests
for delete
to public
using (
  auth.uid() = requester_id
  and status = 'pending'
);
