# Feature: Habits & Visions

- Status: In Progress
- Owner: App Team
- Last Updated: 2025-10-24
- Platforms: iOS 18+

## 1. Goal / Purpose
- Create and manage habits (visions) with frequencies, reminders, and identity/action phrasing.

## 2. Behavior Overview
- New Vision flow with identity + action, frequency selection, and optional reminders.
- Edit and manage existing visions; used across capture and feed.

## 3. User Flow
1. `NewVisionView` → choose details via sheets (`GoalPickerSheet`, `DayPickerSheet`, `VisionTimePickerSheet`).
2. Save → appear in Home and PostCompletion selector.

## 4. Technical Notes
- Views: `VisionCreation/*`, `VisionModel`, `HabitModels`.
- ViewModels: `HabitCreationViewModel`.
- Services: `VisionService`, `VisionManager`.
- Data: Supabase tables for habits/visions.

## 5. Design Notes
- Dark mode; simple sheets; emoji support.
- Haptics for selection; spring animations.

## 6. Open Questions / To-Do
- [ ] Weekly/custom frequency UX finalization.
- [ ] Reminder integration & notification scheduling.
