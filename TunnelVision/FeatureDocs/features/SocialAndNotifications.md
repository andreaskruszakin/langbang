# Feature: Social & Notifications

- Status: In Progress
- Owner: App Team
- Last Updated: 2025-10-24
- Platforms: iOS 18+

## 1. Goal / Purpose
- Foster accountability: friends feed, boosts, comments; timely reminders.

## 2. Behavior Overview
- Friends system (follow/requests), likes, comments, boosts.
- Push notifications for reminders and social interactions.

## 3. User Flow
1. Discover friends → follow/accept.
2. Interact with posts (like, comment, boost).
3. Receive reminders and tap deep links back into app.

## 4. Technical Notes
- Services: `FriendsService`, `CommentsService`, `BoostsService`, `PostsService`.
- Managers: `NotificationsManager`.
- Realtime: like streams; future comments stream.
- Deep links: share sheet utilities.

## 5. Design Notes
- Badges and simple affordances (SF Symbols, glass panels).
- Accessibility labels on interactive items.

## 6. Open Questions / To-Do
- [ ] Finalize boost schema and RLS.
- [ ] Notification categories and in-app routing.
