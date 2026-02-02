# Habits & Visions — Product/Eng Spec

- Status: In Progress
- Owner: App Team
- Last Updated: 2026-01-28
- Platforms: iOS 18.4+

## Scope & Goals
- Support Track, Timer, and Schedule habits with recurrence.
- Cache‑first loading with eventual Supabase consistency.
- Enable app blocking for schedule/timer habits via Screen Time APIs.

## Core Terms
- **Habit**: Track / Timer / Schedule, optional vision group link.
- **HabitInstance**: Habit for a specific day, includes progress and completion state.
- **HabitDayBundle**: Aggregated `now | upcoming | completed | skipped` for a day.
- **DayKey**: `yyyy-MM-dd` derived in the habit’s timezone.

## Habit Types
- **Track**: reps/units; progress is done/total.
- **Timer**: duration-based; progress is elapsed/total.
- **Schedule**: time window; progress based on window timing.

## Data + Services
- Querying: `HabitQueryServiceProtocol` (Supabase-backed, cache‑aware).
- Mutations: `HabitOccurrenceMutationService`, `HabitMutationService`.
- Offline: `OfflineMutationQueue` (disk‑persisted, auto‑flush).
- CAS RPCs: `EdgeRepository` provides atomic start/progress/uncomplete; legacy fallback on failure.

## App Blocking System
- `BlockingCoordinator` submits sessions.
- `FocusOrchestrator` + `FocusEngine` manage focus state.
- `ScheduleBlockingService` registers DeviceActivity schedules.
- `ShieldRepository` stores active habit context for extensions.

## Reminders
- Local reminders scheduled via `LocalReminderScheduler` → `NotificationsManager`.

## UI Flow (High‑Level)
- Dashboard builds “active” + “completed/skipped” sections.
- Detail view renders an instance and handles actions (start, complete, skip, undo).

## Open Questions / To‑Do
- [ ] Server‑side aggregation for streaks/momentum (if needed).
