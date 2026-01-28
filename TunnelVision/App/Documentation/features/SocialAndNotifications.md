# Feature: Social & Notifications

- Status: In Progress
- Owner: App Team
- Last Updated: 2026-01-28
- Platforms: iOS 18.4+

## 1. Goal / Purpose
- Support lightweight social accountability (friends + leaderboard).
- Deliver habit reminders and schedule notifications.

## 2. Behavior Overview
- Friends system with requests and acceptance.
- Leaderboard surfaces weekly streaks and habits‑done metrics.
- Local notifications for habit reminders and schedule start.

## 3. User Flow
1. Discover friends → send/accept requests.
2. Open Leaderboard → view rankings and add friends.
3. Receive habit reminders and schedule notifications.

## 4. Technical Notes
- Friends: `Features/Social/Friend/*` + `FriendRepository`.
- Leaderboard: `Features/Social/Leaderboard/*` + `LeaderboardService`.
- Notifications:
  - `Core/Managers/NotificationsManager` (local reminders)
  - `Core/Services/PushNotificationService` (device token registration)
  - `Core/Services/NotificationAuthorizationService`

## 5. Design Notes
- Simple social UI with clear CTAs.
- Accessibility labels on interactive items.

## 6. Open Questions / To‑Do
- [ ] Notification categories and in‑app routing.
- [ ] Friend discovery improvements.
