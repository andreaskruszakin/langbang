## Realtime Checklist

Use this flow before/after touching Supabase Realtime code to make sure we stay within quota.

1. **Cold launch on device**  
   - Open the app, keep Xcode console visible.  
   - Verify you see `📡 Realtime subscribe` lines for at most one channel per feature (Habits, Comments, Likes).  
   - Confirm there are matching `unsubscribe` logs when leaving the screen.

2. **Tab through every screen using realtime**  
   - Habits tab: switch between days, then leave the tab. Expect a single subscribe per day; after leaving, look for `reason=teardown`.  
   - Feed → Comments sheet: open/close twice to ensure duplicates aren’t reported (no additional `subscribe` logs without an intervening `unsubscribe`).

3. **Simulate rapid interactions**  
   - Leave CommentsView open while liking/unliking a post from another device or simulator.  
   - Watch the console; only the existing `likes` channel should trigger callbacks (no extra subscribe).

4. **Supabase dashboard sanity**  
   - After a 5–10 minute session, review Supabase → Observability → Realtime egress.  
   - Expected egress for a single tester should stay under ~5 MB/day. If higher, capture console logs to trace which channels remained active.

5. **Regression guard**  
   - Request channels through `SupabaseManager.shared.realtimeRegistry.makeSubscription(...)` (or the wrappers in `HabitsViewModel`, `CommentsService`, `LikesRealtimeService`).  
   - Hold on to the returned `RealtimeSubscription` until the view tears down; never call `client.realtimeV2.channel` directly.  
   - Add a short debug run proving subscribe/unsubscribe pairs exist for the new key.

---

### Current Keys

| Feature | Key | Owner |
| --- | --- | --- |
| Habits day feed | `public.habit_occurrences+habit_progress` / `day_key=eq.{key}` | `HabitsViewModel` |
| Post comments | `public.comments` / `post_id=eq.{uuid}` | `CommentsService` |
| Post likes | `public.likes` / `post_id=eq.{uuid}` | `LikesRealtimeService` |

Keep this list up to date when adding new realtime surfaces.

### RLS / Backend Follow-ups

- Confirm `public.likes`, `public.comments`, `public.habit_occurrences`, and `public.habit_progress` policies are limited to the requesting user/friends.
- Audit Supabase Edge Functions/RPCs (if any) for duplicate logic now handled in-app; consolidate or remove dead calls.
- Ensure storage buckets (`posts`, `profiles`) enforce read/write policies aligned with the new managers.

Document findings in the PR description if any step deviates from expectations.

