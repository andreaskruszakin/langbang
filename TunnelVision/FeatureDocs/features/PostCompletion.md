# Feature: Post Completion

- Status: In Progress
- Owner: App Team
- Last Updated: 2025-10-24
- Platforms: iOS 18+

## 1. Goal / Purpose
- Confirm and submit captured media to a selected vision.

## 2. Behavior Overview
- Full-bleed main image; small selfie overlay.
- Habit selector with glass center pill; large "Send" button.

## 3. User Flow
1. Arrive from Camera after capture.
2. Pick habit using selector; confirm with Send.
3. Dismiss on success; update local feed cache.

## 4. Technical Notes
- View: `PostCompletionView` + components (`PostCompletionButton`, `PostCompletionImagePreview`).
- ViewModel: `PostCompletionViewModel` (habit loading, selection, persistence).
- Services: `SupabaseManager.createPost`.

## 5. Design Notes
- Dark-only UI; glass prominent button style on iOS 26+.
- Selector expands on drag; center chip turns yellow.

## 6. Open Questions / To-Do
- [ ] Error surfacing for failed uploads.
- [ ] Analytics for completion funnel.
