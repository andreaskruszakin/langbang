# Feature: Leaderboard

- Status: In Progress
- Owner: App Team
- Last Updated: 2025-10-28
- Platforms: iOS 18+

## 1. Goal / Purpose
- Give users a friendly competitive view of their crew’s progress.
- Motivate consistency through streaks; celebrate activity via habits done and proofs taken.
- Encourage network growth with clear CTAs to add/see friends.

## 2. Behavior Overview
- Header with orbiting avatars; slow continuous orbit respecting Reduce Motion (falls back to static radial).
- Meta ("N Friends"), title (e.g., "The Tight Crew"), subtitle ("See your friends' results").
- Segmented control with three metrics:
  - Streaks (🔥 consecutive days with at least one post)
  - Habits Done (unique (vision, day) pairs with at least one post)
  - Proofs Taken (post count)
- Ranked list with badge 1–3 (gold/silver/bronze) then numeric, avatar, username (current user shows as "me"), and metric value (yellow).
- If no friends → show fallback orbit images from asset catalog; empty state with CTA.
- Toolbar action: "+ Add Friends".
- Primary CTA at bottom: "See New Friends" (glass on iOS 26+; ultraThinMaterial fallback earlier).

## 3. User Flow
1. Open Leaderboard from tab bar.
2. See header orbit + meta and segmented metrics.
3. Scroll ranked list; your row is highlighted with a soft horizontal gradient and labeled "me".
4. Tap "Add Friends" (toolbar) or "See New Friends" (CTA) to grow the network.

## 4. Technical Notes (key files, architecture)
- Views (MVVM):
  - `Leaderboard/LeaderboardView` — composes header, segment control, list, CTA; `.toolbarTitleDisplayMode(.inline)`.
  - `Leaderboard/Components/OrbitHeaderView` — orbit avatars + progressive edge blur; Reduce Motion fallback.
  - `Leaderboard/Components/LeaderboardSegmentControl` — native segmented `Picker`; optional glass on iOS 26+.
  - `Leaderboard/Components/RankBadgeView` — seals for top 3; numeric otherwise.
  - `Leaderboard/Components/LeaderboardRowView` — row with highlight for current user; avatars via CDN transform + cache.
  - `Leaderboard/Components/LeaderboardCTAButton` — white capsule CTA; glass on iOS 26+.
- ViewModel:
  - `Leaderboard/LeaderboardViewModel` — state, sorting, `load()`; TTL cache (120s).
  - Disk cache: `Utils/LeaderboardCache` for instant render after relaunch.
- Services:
  - `Supabase/Services/LeaderboardSupabaseService` implements `LeaderboardServiceProtocol`.
    - Reads `friends` (accepted), `user_profiles` (id, username, profile_image_url), `posts` (user_id, vision_id, created_at).
    - Aggregates client-side (proofs, habits, streak); parallel fetch for posts+profiles; assigns ranks.
- Performance & egress:
  - Avatars via `SupabaseImageURL.transformed` (width/quality) + `CachedAsyncImage` with offline fallback.
  - `ImageCache` uses SHA-256 keys; `CachedAsyncImage` pre-seeds from cache; `URLCache` configured in `SupabaseManager`.
  - Global spinner `AppSpinner` replaces default progress style.
- Accessibility:
  - Reduce Motion disables orbit animation; descriptive labels for rows and actions.

## 5. Design Notes (HIG alignment)
- Dark-only palette; high-contrast typography.
- Orbit header with subtle progressive blur + black vignette keeps focus central.
- Native segmented control for platform fidelity; conditional glass styling.
- Current user highlighted; username displayed as "me".
- CTA uses glass on modern iOS; graceful fallback earlier.

## 6. Open Questions / To-Do
- [ ] Server-side aggregation (SQL view/RPC) to return precomputed metrics in one call.
- [ ] Pagination/top-N option if crews grow large.
- [ ] Realtime refresh on `posts` inserts.
- [ ] Date filters (This Week / 30 Days / All-Time).
- [ ] Tap-through to friend profile from row.
- [ ] Localizations + refined empty/error states.
