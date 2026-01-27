# Habits & Visions — Product/Eng Spec

## Scope & Goals
- Define how Habits and Visions work end-to-end across create, edit, track, timer, schedule, reminders, and vision linkage.
- Ensure instant perceived load (cache-first) with eventual Supabase consistency and optimistic user actions.
- Standardize recurrence labeling and day key handling across list/detail.
- Enable app blocking for schedule habits via Screen Time API integration.

## Terminology
- **Habit**: User-defined goal of type `track`, `timer`, or `schedule` with recurrence and optional vision link.
- **Vision**: Higher-order objective; habits can link via `visionGroupId` for grouping, insights, and **app blocking**.
- **DayKey**: `yyyy-MM-dd` derived with the habit's timezone (not device) for all occurrence/progress records.
- **Recurrence Days**: Set<Int> (1=Mon … 7=Sun) describing when the habit is expected.
- **HabitInstance**: A habit for a specific day (includes recurrenceDays, progress, completion flag, skipped flag).
- **HabitDayBundle**: Aggregated `now | upcoming | completed | skipped` instances for a day + window stats.
- **Occurrence / Progress**: Backend state for started/completed/skipped status and incremental progress (track/timer/schedule).
- **OfflineMutationQueue**: actor-backed, disk-persisted, exponential backoff (5 retries, max 60s) with NWPathMonitor to auto-flush when online.
- **CAS (compare-and-swap)**: Server RPCs exist; currently client path uses legacy writes while timestamp precision alignment is finalized.
- **Momentum**: Streak counter that increases by 1 for each scheduled day completed, decreases by 1 for each missed day (never goes below 0).

## Core Models (app)
- `HabitDraft`: creation/edit DTO; fields: name, emoji, type, recurrenceDays, timezone, reminders, visionGroupId, goals (track/timer/schedule-specific), notes (future).
- `HabitInstance`: id, visionGroupId?, name, emoji, type, startAt?, endAt?, progress (`reps(done,total)` | `time(total,remaining)`), completed, skipped, friends, recurrenceDays, `frequencyLabel` via `RecurrenceLabelFormatter`, `etag` for conflict banners.
- `HabitDayBundle`: dateKey, now[], upcoming[], completed[], skipped[], windowStats.
- `RecurrenceLabelFormatter`: centralized formatter → Daily / Weekdays / Weekends / Every Tue / Every Tue, Thu / N×/week / Custom.
- `HabitFeedMappingService`: maps rows → instances; caches per-habit lookups (goals/timers/schedules/vision group) with short TTL to cut duplicate queries.
- `DayKeyProvider`: `date.tv_dayKey(timeZone: habit.timezone)`; never device-local.
- `HabitCacheService`: in-memory + disk cache of bundles; invalidates if any habit missing recurrenceDays; TTL ~120s; can invalidate all on habit create/update/delete.
- `ReminderScheduler`: schedules/cancels local notifications per habit.
- `HabitEtagService` + CAS RPCs: compares client `if_match` against server `updated_at` to prevent stale writes; returns conflict banner in UI.
- `HabitStatsCache`: disk-persisted cache for momentum and completion counts per habit; avoids redundant DB queries.

## Habit Types (per-type folders)
### Track
- Intent: count-based goals (e.g., reps, glasses of water) or simple yes/no tracking.
- Data: `goal_value`, unit label; progress row with `value`, `completed`, `completed_at`.
- UX: shows `done/total`; partial progress allowed; complete when `done >= total`; undo restores prior progress.
- Progress Card: draggable progress bar with haptic feedback; "Drag to set progress" hint (hidden when completed/skipped).
- Edges: dayKey uses habit TZ; recurrence label from allowed days.

### Timer
- Intent: time-based focus (e.g., 30m reading).
- Data: `duration_seconds`; progress percent/seconds; occurrence `start_at`; optional `end_at`.
- UX: countdown in detail; trailing card play/stop; completion when elapsed >= total or user taps complete; undo resets remaining.
- **Pause/Break**: User can pause timer, which disables app blocking temporarily. Shows "On a Break" with elapsed break time. User can "Continue" to resume.
- Edges: dayKey via habit TZ; countdown anchored to habit TZ midnight for remaining computation.

### Schedule
- Intent: occupy a window (e.g., 08:00–09:00 workout) with optional app blocking.
- Data: `from_time`, `to_time`; occurrence `start_at` optional; progress as time remaining.
- UX: shows window with "Scheduled in X h Y m" before start, "Remaining" during active window; auto-start may fire inside window for today; completion when window passes or user completes early.
- **App Blocking**: When linked to a Vision with blocked apps, automatically blocks those apps during the schedule window via Screen Time API.
- **Pause/Break**: User can pause schedule, which disables app blocking temporarily. Shows "On a Break" in progress card header. User can "Continue" to resume blocking.
- **Retroactive Completion**: If user didn't open app during schedule window, habit is auto-completed for the correct past day on next app launch.
- Edges: window end clamps to > start; double-start guarded by buffer; dayKey via habit TZ.

### Vision
- Intent: grouping/meaning layer; multiple habits can link via `visionGroupId`.
- Data: `vision_group_id` on habit; `vision_blocks` table stores app/category tokens for blocking.
- UX: future grouping/filtering; deletion of vision leaves habits intact; insights aggregate per-vision streaks/completions.
- **App Blocking Source**: Visions define which apps to block; schedule/timer habits inherit these blocks when linked.

## App Blocking System
### Overview
Schedule and timer habits can block distracting apps when linked to a Vision that has app blocks configured.

### Components
- `FocusOrchestrator`: Central coordinator (UDF) that manages the global focus state and synchronization between the engine and effectors.
- `FocusEngine`: Pure logic state machine that handles session rules (start, stop, pause) and merges conflicting shields.
- `ShieldEffector`: The only component that touches `ManagedSettings` and `FamilyControls`. Applies/removes shields based on the engine's output.
- `BlockingCoordinator`: Facade for timer-based habits to submit sessions to the orchestrator.
- `ScheduleBlockingService`: Manages `DeviceActivityCenter` for schedule habits and syncs active schedules to the orchestrator.
- `ShieldRepository`: Persists active habit info for the Shield UI extension to display context.

### Blocking Flow
1. Schedule habit starts (manually or at scheduled time)
2. `BlockingCoordinator.startBlocking(instance)` fetches `vision_group_id` and blocked items
3. A `FocusSession` is created with the blocked tokens and submitted to `FocusOrchestrator`
4. `FocusEngine` calculates the new state (merging with any other active sessions)
5. `ShieldEffector` applies the combined shields via `ManagedSettingsStore`
6. When habit completes/pauses/ends: `stopBlocking()` removes the session from the engine

### Background Blocking (DeviceActivity)
- `ScheduleBlockingService` registers `DeviceActivitySchedule` for each schedule habit
- `TunnelVisionMonitor` (DeviceActivityMonitor extension) receives `intervalDidStart` callback
- Applies shields even when main app is not running via its own `ShieldEffector` instance (or shared logic)

## Skipped Habits
### Overview
Users can skip a habit for the day without affecting their momentum streak.

**Note:** The UI now uses “Disable for a while” instead of “Skip today.” Disable still performs a skip for **today** (to keep momentum neutral), and stores a local disable window for future days.

### Data Model
- `habit_progress.is_skipped`: Boolean column in Supabase (default false)
- `HabitInstance.skipped`: Boolean property
- `HabitDayBundle.skipped`: Array of skipped instances

### UX Flow
1. User taps “Disable for a while” and picks a duration
2. For **today**: `is_skipped = true`, `completed = false` in database
3. For future days: habit is locally hidden in main view and labeled as disabled in list
4. Habit moves to "SKIPPED" section in list view
5. Detail view shows "Skipped" label, hides progress interaction, shows "Undo" button
6. Momentum is **not** affected (neither increased nor decreased)

### Undo
- Tapping "Undo" on skipped habit: clears `is_skipped`, moves back to now/upcoming
- Same undo flow as completed habits

## Momentum System
### Calculation
- Starts from habit creation date
- For each scheduled day up to yesterday:
  - If completed: momentum += 1
  - If missed (not completed, not skipped): momentum = max(0, momentum - 1)
  - If skipped: no change
- Today is not counted until completed
- Minimum momentum is 0 (never negative)

### Caching
- `HabitStatsCache` stores momentum + completion count per habit
- Disk-persisted for instant load
- Invalidated on completion/uncomplete actions

### Display
- Shown in `HabitStatsRow` with flame icon and tooltip explaining the system
- Tooltip: "Momentum increases by 1 for each day you complete your habit. It decreases by 1 for each day of inactivity. Build momentum to stay consistent!"

## Pause/Break Feature
### Overview
Timer and schedule habits support a "Take a Break" mode that temporarily disables app blocking.

### State
- `isPaused`: Boolean in `HabitDetailViewModel`
- `breakStartTime`: Date when break started
- Persisted in `UserDefaults` per habit ID

### UX
- "Pause" button appears for active timer/schedule habits
- When paused:
  - App blocking is disabled via `BlockingCoordinator.stopBlocking()` (updates FocusEngine state)
  - Progress card header shows "⏸ On a Break" with elapsed time
  - "Continue" and "Reset" buttons shown
- "Continue" resumes blocking and countdown
- "Reset" clears progress and decreases momentum by 1

## Data Flow Overview
1) **List (Today view / day view)**
   - Cache-first: `HabitCacheService.load(dayKey)` → render instantly.
   - Background refresh from Supabase (feed service) → update cache + UI; realtime subscription scoped by dayKey for incremental updates.
   - Optimistic list updates: 
     - `.habitUpdated(habitId)` → toggles habit between sections
     - `.habitProgressUpdated(habitId, progress, completed)` → updates progress in-place without flickering
2) **Detail**
   - If opened from list, passes `InitialData` from the tapped `HabitInstance` (instant render).
   - If opened cold, detail hydrates from cache via dayKey; then refreshes Supabase in background.
3) **Mutations (start/complete/skip/undo/track)**
   - Optimistic UI in detail; list applies instant update via NotificationCenter events.
   - Feed service writes to Supabase using habit timezone for dayKey; reload scheduled with short debounce.
   - Progress updates use `.habitProgressUpdated` to avoid full reload and flickering.
   - CAS RPCs available but temporarily bypassed on client until timestamp precision is aligned end-to-end.

## Habits UI Flow (Main vs List)
1) **HabitsMainScreen** builds “active” + “completed/skipped” sections via display helpers and renders `HabitsMainView`.
2) **HabitsMainView** is render-only and receives display-ready rows (no sorting/filtering logic).
3) **HabitsView** shows the full list with recurrence labels and secondary actions, and routes taps through `HabitsViewModel` display helpers.
4) **Disabled habits** are hidden in the main view but shown in the list with a “Disabled” subtitle and a native alert on tap.
5) **Detail** is never opened for disabled habits from the list; users must re-enable first.

## Creation Flow
- Inputs: name, emoji, type (track/timer/schedule), recurrenceDays, timezone (default user TZ), vision link (optional), reminders (time + enabled), goals:
  - Track: total count (units: times, ml, etc.), optional unit label. Can be goalless (simple yes/no).
  - Timer: duration; optional start window; auto end at duration.
  - Schedule: startAt + endAt window; completion is occupying window.
- Validation: name non-empty; duration/end > start; recurrenceDays non-empty unless explicitly "Custom once"? (future: allow one-off).
- On submit: create habit + recurrence + optional reminder; prewarm cache; post `.habitCreated`.

## Habit Suggestions
### Categories
- **Health & Fitness**: Run, Workout, Stretch, Walk, Cold shower, Drink water, Sleep early
- **Mind & Focus**: Read, Meditate, Journal, Deep work, Learn
- **Productivity**: Code, Write, Plan day, Clear inbox, Create
- **Wellness**: Gratitude, No phone before bed, Eat healthy, Morning routine
- **Social**: Call someone, Connect, Compliment, Family time
- **Habits to Break**: No social media, No smoking, No alcohol, No junk food, No snooze, No late eating, No binge watching, No impulse buying

### Pre-configured Types
- **Timer habits**: Read (20m), Meditate (10m), Deep work (90m), Code (60m), Write (30m), Learn (30m), Create (45m), Family time (30m)
- **Schedule habits**: Workout (7-8 AM), Morning routine (6:30-7:30 AM), Sleep early (10 PM - 6 AM), No phone before bed (9-10 PM), No social media (9 AM - 5 PM), No binge watching (10 PM - 6 AM), No late eating (8 PM - 7 AM)
- **Track habits with goals**: Drink water (8 cups), Walk (10,000 steps), Eat healthy (3 meals), Gratitude (3 things)
- **Simple track habits**: Run, Stretch, Cold shower, Journal, Plan day, Clear inbox, Call someone, Connect, Compliment, No smoking, No alcohol, No junk food, No snooze, No impulse buying

## Editing Flow
- Fetch current habit meta, schedule, track goal, recurrence, reminders, vision link.
- Edits preserve dayKey semantics (timezone unchanged unless explicitly edited).
- Type picker hidden when editing (cannot change habit type after creation).
- On save: update Supabase, cancel/reschedule reminders, invalidate cache for affected days, post `.habitUpdated`.
- On delete: cascade deletes occurrences/progress; cancel reminders; post `.habitDeleted`.

## Types & Progress Semantics
- **Track**: progress is reps. Completion when `done >= total` or user taps complete. Partial progress allowed. Undo resets completion and can restore progress.
- **Timer**: progress is elapsed / total. Start sets occurrence; countdown runs; complete when total elapsed or user taps complete. Undo resets completion and may restore remaining.
- **Schedule**: progress is occupancy of [start, end]. Completion when window reached or user completes early. Undo reopens.

## Recurrence & Labeling
- Source of truth: recurrenceDays Set<Int> in Supabase recurrence table.
- Formatter rules (shared): Daily (7), Weekdays (1-5), Weekends (6-7), single day → "Every Tue", ≤3 days → "Every Tue, Thu", else "N×/week", empty → "Custom".
- Frequency labels shown in list rows and detail summary.

## DayKey & Timezone
- All occurrence/progress mutations compute dayKey using habit timezone (not device). This avoids drift when traveling.
- Cache keys per dayKey. Realtime subscription filtered by dayKey.
- Edge: TZ change after creation—existing occurrences stick to stored timezone; editing timezone rekeys future occurrences only.

## Reminders
- `ReminderScheduler` issues local notifications per habit and recurrence. Cancels on delete or disable. Future: quiet hours & snooze.

## Today View / Day View UI
- Sections: Now, Upcoming (today only), Completed, Skipped (today only) — all collapsible, persisted via AppStorage.
- Each row shows emoji, title, frequencyLabel, type-specific secondary text:
  - Track: `done/total` if total>1.
  - Timer: duration or start–end if started.
  - Schedule: "Starting in X h Y m" before start, time window during/after.
- Trailing card mirrors main card height; shows checkmark or play.
- Interactions: tap row → detail sheet (75% height, expandable to large); tap trailing → start/complete; drag for track progress; context menu (future).
- Data refresh: cache→UI, then async Supabase; realtime push for dayKey; mutation posts NotificationCenter event to refresh list.
- Week navigation: Monday-based weeks, scroll previous week and next week only.

## Detail View UI States
- Uses initial data or cached instance for instant render; background refresh for accuracy.
- Shows summaryText derived from progress + recurrence label; supports countdown for timer/schedule.
- **Hero section**: emoji, title (strikethrough if completed), frequency label
- **Progress card**: type-specific display with real-time countdown for timer/schedule
- **Stats row**: momentum (cached), completion count
- Optimistic actions: start/complete/skip/undo update UI immediately; rollback on error; always refetch snapshot afterward.
- Hides primary actions for future days; shows undo when completed or skipped.
- Sheet presentation: opens at 75% screen height, expandable to large.

## Occurrences & Progress Lifecycle
- Start: creates/updates occurrence for dayKey; sets isActive; may record startAt; starts app blocking if linked to vision.
- Track update: updates progress row; posts `.habitProgressUpdated` for optimistic list update without flickering.
- Complete: marks occurrence completed, sets completed_at; stops app blocking; pushes reload and streak refresh.
- Skip: marks `is_skipped = true`, `completed = false`; stops app blocking; no momentum change.
- Undo: uncomplete occurrence; clears `is_skipped`; restores progress (if available) or resets to zero.
- Realtime subscription (list) updates bundles when occurrence/progress changes for dayKey.

## Vision Linking
- Habits may store `visionGroupId`; Today view can group/filter (future). 
- Deleting a vision does not delete habits; habits become unlinked. 
- **App Blocking**: Visions store blocked app/category tokens; linked schedule/timer habits use these for blocking.
- Future: show per-vision completion rate and streaks.

## Edge Cases & Reliability
- Missing recurrence in cache → invalidate and refetch (avoid "Custom" flicker).
- Offline: cached bundle + mutation queue (actor, disk-persisted, backoff, NWPathMonitor auto-flush).
- Double-tap actions: guarded by optimistic state + reload debounce to avoid duplicate writes.
- DST shifts: dayKey uses habit TZ midnight to avoid off-by-one; timer remaining uses that TZ for end.
- Deletion races: list observes `.habitDeleted` and removes from cache.
- CAS: server RPCs (`*_cas`) return `conflict` if `updated_at` newer; client temporarily uses legacy writes while microsecond etag precision is aligned; keep conflict banner logic for future re-enable.
- Mapping cache: 5s TTL per-habit for goals/timers/schedules/visionGroup to reduce duplicate fetches while keeping freshness.
- Cache invalidation: list/detail listen to habit create/update/delete and clear caches before reload to avoid stale recurrence or vision links.
- **Retroactive completion**: On app launch, `ScheduleRetroactiveCompletionService` finds missed schedule habits from past days and marks them complete for the correct historical day.
- **Week boundary**: Week calculations use Monday as first day (ISO standard) regardless of device locale.

## Future Enhancements
- Re-enable client CAS once timestamp precision is aligned end-to-end (microseconds retained).
- Prefetch next/previous day bundles when scrolling the calendar.
- Reminder quiet hours and snooze actions.
- Vision insights dashboard (per-vision streaks, completion rates, time spent).
- Conflict resolution for multi-device concurrent edits.
- URL blocking in addition to app blocking.

## Upcoming Pillars
1) **Sessions / Controlled Environment (inside Visions)**
   - Focus-mode sessions launched from a Vision or linked habit that can block selected apps/urls and auto-open allowed ones to create a distraction-free context.
   - Hooks: start session from habit row/detail; tie session window to habit's schedule or timer duration; show session status on habit instances.
   - Outcomes: reinforces commitment by reducing friction to "get started," lowers context switching, and makes adherence visible via session completions and streaks within a vision.
2) **Reflection (Echo) embedded in Habits**
   - Inline reflective prompts and micro-insights inside habit detail and post-action banners; leverages recent completions, streaks, and anomalies (missed days, late completions).
   - Pattern recognition surfaces: time-of-day success, weekday vs weekend, session adherence; offers one-tap journaling snippets tied to the habit/vision.
   - Outcomes: deepens engagement by turning each action into feedback, highlights momentum, and nudges course-correct during slips—all without leaving the habit flow.

**Reinforcement loop**: Sessions reduce distraction and increase action quality; Echo turns actions into insight and commitment. Together they cut friction (auto-launch + block), increase follow-through (clear context), and build attachment (personalized reflections) across the habit lifecycle.

## Testing Checklist
- Create/edit/delete for all types; recurrence variants (daily, weekdays, weekends, 1-day, 2-3-day, 4-6-day).
- DayKey correctness when device TZ differs from habit TZ (travel scenario).
- Cache-first render: open Today after cold launch → no flicker, correct frequency labels.
- Optimistic start/complete/skip/undo: UI updates instantly in detail AND list toggle on events, rolls back on forced error.
- **Progress updates**: track habit progress updates in detail → list row updates without disappearing/flickering.
- **Skip flow**: skip upcoming habit → moves to skipped section → undo moves back.
- **Momentum**: verify correct calculation (increases on complete, decreases on miss, unaffected by skip).
- **App blocking**: schedule habit with vision link → apps blocked during window → unblocked on complete/pause.
- **Pause/break**: pause active habit → blocking stops → continue resumes blocking.
- **Background blocking**: close app during schedule → `DeviceActivityMonitor` maintains blocking.
- **Retroactive completion**: miss schedule habit yesterday → open app today → habit marked complete for yesterday.
- Reminders: schedule, update, delete, and cancellation on habit delete.
- Realtime: occurrence change on another client reflects in current day bundle.
- Detail opened directly (no list context) hydrates from cache if available, otherwise Supabase fetch.
- Offline queue: enqueue when network errors, persists to disk, backoff respected, auto-flush on network restore; pendingCount reflects queue length.
- **Suggestions**: all preset habits create correct type and configuration.
