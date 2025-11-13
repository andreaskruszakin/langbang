# Avatar Flow QA Checklist

- Open the rendered avatar URL in Safari (copy the link from the Xcode console) and verify it loads successfully.
- Disable connectivity (Airplane Mode or Wi-Fi off) and confirm every `AvatarView` displays the white placeholder rather than a broken image.
- Upload a new profile photo while online and check that the avatar updates immediately on:
  - Leaderboard tab (header + rows)
  - Tab bar profile icon
  - Profile screen header
  - Settings “Profile Photo” row
  - Friends sheet (requests + friends list)
  - Comments (comment cells + like row)
  - Activity feed rows
- Terminate and relaunch the app; the latest avatar should persist in all locations.
- After viewing friends/leaderboard/comments, confirm subsequent openings reuse the cached avatar (no network flashes); inspect console `AvatarStore` / `AvatarLoader` logs for cache hits.
- During upload, watch the Xcode console for `AvatarLoader` logs (host, HTTP status, fallback). Ensure any fallback completes without errors.
- Trigger Supabase realtime updates (new like/comment) and verify newly inserted actors adopt the shared avatar pipeline without manual refresh.

