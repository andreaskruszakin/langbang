# Feature: Leaderboard

- Status: In Progress
- Owner: App Team
- Last Updated: 2026-01-28
- Platforms: iOS 18.4+

## 1. Goal / Purpose
- Show friendly competition among friends.
- Motivate consistency via streaks and weekly habit completions.

## 2. Behavior Overview
- Orbiting avatar header + segment control for metrics.
- Metrics:
  - Streaks (login streak from profile stats).
  - Habits Done (weekly count of completed habits).
- Empty state CTA to add friends.

## 3. User Flow
1. Open Leaderboard from Social tab.
2. Switch metric via segment control.
3. Tap CTA to add friends.

## 4. Technical Notes
- Views: `Features/Social/Leaderboard/Views/*`.
- View model: `LeaderboardViewModel` (`@Observable`).
- Service: `LeaderboardService` uses `FriendRepository`, `ProfileRepository`, `HabitRepository`.
- Aggregation: weekly bounds (Mon–Sun, UTC) and client‑side ranking.

## 5. Design Notes
- Dark‑mode first UI.
- Reduce Motion respected by orbit animation (if enabled in view).

## 6. Open Questions / To‑Do
- [ ] Server‑side aggregation for leaderboard metrics.
- [ ] Pagination / top‑N views for large crews.
