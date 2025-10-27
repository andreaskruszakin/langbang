# Feature: Home Feed

- Status: In Progress
- Owner: App Team
- Last Updated: 2025-10-24
- Platforms: iOS 18+

## 1. Goal / Purpose
- Vision-centric, friends-first feed showing latest habit proofs.

## 2. Behavior Overview
- Two tabs: "Take Proof" and "My Friends" (default).
- Real-time likes and comments updates.

## 3. User Flow
1. Open app → lands on Home (My Friends).
2. Scroll feed → tap post → comments.
3. Swipe right from left edge → reveal camera.

## 4. Technical Notes
- Views: `HomeView`, `VisionPostRow`, `HabitPhotoPanel`, `BoostPanel`.
- ViewModel: `HomeViewModel` (paging, realtime, interactions).
- Services: `VisionFeedService`, `PostsService`, `BoostsService`.
- Realtime: per-post like streams.
- CDN: `SupabaseImageURL.transformed` for avatars/images.

## 5. Design Notes
- Dark-only palette; white text on glass/dark.
- Custom segmented control; glass CTA button.
- Accessibility labels on buttons and images.

## 6. Open Questions / To-Do
- [ ] Finalize deep link scheme for share.
- [ ] Empty/first-run states.
