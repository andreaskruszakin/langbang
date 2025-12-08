# Habits & Visions — Product/Eng Spec

## Scope & Goals
- Define how Habits and Visions work end-to-end across create, edit, track, timer, schedule, reminders, and vision linkage.
- Ensure instant perceived load (cache-first) with eventual Supabase consistency and optimistic user actions.
- Standardize recurrence labeling and day key handling across list/detail.

## Terminology
- **Habit**: User-defined goal of type `track`, `timer`, or `schedule` with recurrence and optional vision link.
- **Vision**: Higher-order objective; habits can link via `visionGroupId` for grouping and insights.
- **DayKey**: `yyyy-MM-dd` derived with the habit’s timezone (not device) for all occurrence/progress records.
- **Recurrence Days**: Set<Int> (1=Mon … 7=Sun) describing when the habit is expected.
- **HabitInstance**: A habit for a specific day (includes recurrenceDays, progress, completion flag).
- **HabitDayBundle**: Aggregated `now | upcoming | completed` instances for a day + window stats.
- **Occurrence / Progress**: Backend state for started/completed status and incremental progress (track/timer/schedule).
- **OfflineMutationQueue**: actor-backed, disk-persisted, exponential backoff (5 retries, max 60s) with NWPathMonitor to auto-flush when online.
- **CAS (compare-and-swap)**: Server RPCs exist; currently client path uses legacy writes while timestamp precision alignment is finalized.

## Core Models (app)
- `HabitDraft`: creation/edit DTO; fields: name, emoji, type, recurrenceDays, timezone, reminders, visionGroupId, goals (track/timer/schedule-specific), notes (future).
- `HabitInstance`: id, visionGroupId?, name, emoji, type, startAt?, endAt?, progress (`reps(done,total)` | `time(total,remaining)`), completed, friends, recurrenceDays, `frequencyLabel` via `RecurrenceLabelFormatter`, `etag` for conflict banners.
- `HabitDayBundle`: dateKey, now[], upcoming[], completed[], windowStats.
- `RecurrenceLabelFormatter`: centralized formatter → Daily / Weekdays / Weekends / Every Tue / Every Tue, Thu / N×/week / Custom.
- `HabitFeedMappingService`: maps rows → instances; caches per-habit lookups (goals/timers/schedules/vision group) with short TTL to cut duplicate queries.
- `DayKeyProvider`: `date.tv_dayKey(timeZone: habit.timezone)`; never device-local.
- `HabitCacheService`: in-memory + disk cache of bundles; invalidates if any habit missing recurrenceDays; TTL ~120s; can invalidate all on habit create/update/delete.
- `ReminderScheduler`: schedules/cancels local notifications per habit.
- `HabitEtagService` + CAS RPCs: compares client `if_match` against server `updated_at` to prevent stale writes; returns conflict banner in UI.

## Habit Types (per-type folders)
- **Track**
  - Intent: count-based goals (e.g., reps, glasses of water).
  - Data: `goal_value`, unit label; progress row with `value`, `completed`, `completed_at`.
  - UX: shows `done/total`; partial progress allowed; complete when `done >= total`; undo restores prior progress.
  - Edges: dayKey uses habit TZ; recurrence label from allowed days.
- **Timer**
  - Intent: time-based focus (e.g., 30m reading).
  - Data: `duration_seconds`; progress percent/seconds; occurrence `start_at`; optional `end_at`.
  - UX: countdown in detail; trailing card play/stop; completion when elapsed >= total or user taps complete; undo resets remaining.
  - Edges: dayKey via habit TZ; countdown anchored to habit TZ midnight for remaining computation.
- **Schedule**
  - Intent: occupy a window (e.g., 08:00–09:00 workout).
  - Data: `from_time`, `to_time`; occurrence `start_at` optional; progress as time remaining.
  - UX: shows window; auto-start may fire inside window for today; completion when window passes or user completes early.
  - Edges: window end clamps to > start; double-start guarded by buffer; dayKey via habit TZ.
- **Vision**
  - Intent: grouping/meaning layer; multiple habits can link via `visionGroupId`.
  - Data: `vision_group_id` on habit; used for grouping and insights.
  - UX: future grouping/filtering; deletion of vision leaves habits intact; insights aggregate per-vision streaks/completions.

## Data Flow Overview
1) **List (Today view / day view)**
   - Cache-first: `HabitCacheService.load(dayKey)` → render instantly.
   - Background refresh from Supabase (feed service) → update cache + UI; realtime subscription scoped by dayKey for incremental updates.
   - Optimistic list updates: Notification `.habitUpdated` carries `habitId`; HabitsViewModel instantly toggles the habit between now/completed to remove 3–4s perceived lag.
2) **Detail**
   - If opened from list, passes `InitialData` from the tapped `HabitInstance` (instant render).
   - If opened cold, detail hydrates from cache via dayKey; then refreshes Supabase in background.
3) **Mutations (start/complete/undo/track)**
   - Optimistic UI in detail; list applies instant toggle via `.habitUpdated(habitId)`.
   - Feed service writes to Supabase using habit timezone for dayKey; reload scheduled with short debounce.
   - CAS RPCs available but temporarily bypassed on client until timestamp precision is aligned end-to-end.

## Creation Flow
- Inputs: name, emoji, type (track/timer/schedule), recurrenceDays, timezone (default user TZ), vision link (optional), reminders (time + enabled), goals:
  - Track: total count (units: times, ml, etc.), optional unit label.
  - Timer: duration; optional start window; auto end at duration.
  - Schedule: startAt + endAt window; completion is occupying window.
- Validation: name non-empty; duration/end > start; recurrenceDays non-empty unless explicitly “Custom once”? (future: allow one-off).
- On submit: create habit + recurrence + optional reminder; prewarm cache; post `.habitCreated`.

## Editing Flow
- Fetch current habit meta, schedule, track goal, recurrence, reminders, vision link.
- Edits preserve dayKey semantics (timezone unchanged unless explicitly edited).
- On save: update Supabase, cancel/reschedule reminders, invalidate cache for affected days, post `.habitUpdated`.
- On delete: cascade deletes occurrences/progress; cancel reminders; post `.habitDeleted`.

## Types & Progress Semantics
- **Track**: progress is reps. Completion when `done >= total` or user taps complete. Partial progress allowed. Undo resets completion and can restore progress.
- **Timer**: progress is elapsed / total. Start sets occurrence; countdown runs; complete when total elapsed or user taps complete. Undo resets completion and may restore remaining.
- **Schedule**: progress is occupancy of [start, end]. Completion when window reached or user completes early. Undo reopens.

## Recurrence & Labeling
- Source of truth: recurrenceDays Set<Int> in Supabase recurrence table.
- Formatter rules (shared): Daily (7), Weekdays (1-5), Weekends (6-7), single day → “Every Tue”, ≤3 days → “Every Tue, Thu”, else “N×/week”, empty → “Custom”.
- Frequency labels shown in list rows and detail summary.

## DayKey & Timezone
- All occurrence/progress mutations compute dayKey using habit timezone (not device). This avoids drift when traveling.
- Cache keys per dayKey. Realtime subscription filtered by dayKey.
- Edge: TZ change after creation—existing occurrences stick to stored timezone; editing timezone rekeys future occurrences only.

## Reminders
- `ReminderScheduler` issues local notifications per habit and recurrence. Cancels on delete or disable. Future: quiet hours & snooze.

## Today View / Day View UI
- Sections: Now, Upcoming, Completed (collapsible, persisted via AppStorage key `HabitsView.isCompletedExpanded`).
- Each row shows emoji, title, frequencyLabel, type-specific secondary text:
  - Track: `done/total` if total>1.
  - Timer: duration or start–end if started.
  - Schedule: start–end window.
- Trailing card mirrors main card height; shows checkmark or play.
- Interactions: tap row → detail; tap trailing → start/complete; drag for track progress; context menu (future).
- Data refresh: cache→UI, then async Supabase; realtime push for dayKey; mutation posts NotificationCenter event to refresh list.

## Detail View UI States
- Uses initial data or cached instance for instant render; background refresh for accuracy.
- Shows summaryText derived from progress + recurrence label; supports countdown for timer/schedule.
- Optimistic actions: start/complete/undo update UI immediately; rollback on error; always refetch snapshot afterward.
- Hides primary actions for future days; shows undo when completed.

## Occurrences & Progress Lifecycle
- Start: creates/updates occurrence for dayKey; sets isActive; may record startAt.
- Track update: updates progress row; keeps completion rules.
- Complete: marks occurrence completed, sets completed_at; pushes reload and streak refresh.
- Undo: uncomplete occurrence; restores progress (if available) or resets to zero.
- Realtime subscription (list) updates bundles when occurrence/progress changes for dayKey.

## Vision Linking
- Habits may store `visionGroupId`; Today view can group/filter (future). Deleting a vision does not delete habits; habits become unlinked. Future: show per-vision completion rate and streaks.

## Edge Cases & Reliability
- Missing recurrence in cache → invalidate and refetch (avoid “Custom” flicker).
- Offline: cached bundle + mutation queue (actor, disk-persisted, backoff, NWPathMonitor auto-flush).
- Double-tap actions: guarded by optimistic state + reload debounce to avoid duplicate writes.
- DST shifts: dayKey uses habit TZ midnight to avoid off-by-one; timer remaining uses that TZ for end.
- Deletion races: list observes `.habitDeleted` and removes from cache.
- CAS: server RPCs (`*_cas`) return `conflict` if `updated_at` newer; client temporarily uses legacy writes while microsecond etag precision is aligned; keep conflict banner logic for future re-enable.
- Mapping cache: 5s TTL per-habit for goals/timers/schedules/visionGroup to reduce duplicate fetches while keeping freshness.
- Cache invalidation: list/detail listen to habit create/update/delete and clear caches before reload to avoid stale recurrence or vision links.

## Future Enhancements
- Re-enable client CAS once timestamp precision is aligned end-to-end (microseconds retained).
- Prefetch next/previous day bundles when scrolling the calendar.
- Reminder quiet hours and snooze actions.
- Vision insights dashboard (per-vision streaks, completion rates, time spent).
- Conflict resolution for multi-device concurrent edits.

## Upcoming Pillars
1) **Sessions / Controlled Environment (inside Visions)**
   - Focus-mode sessions launched from a Vision or linked habit that can block selected apps/urls and auto-open allowed ones to create a distraction-free context.
   - Hooks: start session from habit row/detail; tie session window to habit’s schedule or timer duration; show session status on habit instances.
   - Outcomes: reinforces commitment by reducing friction to “get started,” lowers context switching, and makes adherence visible via session completions and streaks within a vision.
2) **Reflection (Echo) embedded in Habits**
   - Inline reflective prompts and micro-insights inside habit detail and post-action banners; leverages recent completions, streaks, and anomalies (missed days, late completions).
   - Pattern recognition surfaces: time-of-day success, weekday vs weekend, session adherence; offers one-tap journaling snippets tied to the habit/vision.
   - Outcomes: deepens engagement by turning each action into feedback, highlights momentum, and nudges course-correct during slips—all without leaving the habit flow.

**Reinforcement loop**: Sessions reduce distraction and increase action quality; Echo turns actions into insight and commitment. Together they cut friction (auto-launch + block), increase follow-through (clear context), and build attachment (personalized reflections) across the habit lifecycle.

## Testing Checklist
- Create/edit/delete for all types; recurrence variants (daily, weekdays, weekends, 1-day, 2-3-day, 4-6-day).
- DayKey correctness when device TZ differs from habit TZ (travel scenario).
- Cache-first render: open Today after cold launch → no flicker, correct frequency labels.
- Optimistic start/complete/undo: UI updates instantly in detail AND list toggle on `.habitUpdated(habitId)`, rolls back on forced error.
- Reminders: schedule, update, delete, and cancellation on habit delete.
- Realtime: occurrence change on another client reflects in current day bundle.
- Detail opened directly (no list context) hydrates from cache if available, otherwise Supabase fetch.
- Offline queue: enqueue when network errors, persists to disk, backoff respected, auto-flush on network restore; pendingCount reflects queue length.
# Habits & Visions — Product/Eng Spec

## Scope & Goals
- Define how Habits and Visions work end-to-end across create, edit, track, timer, schedule, reminders, and vision linkage.
- Ensure instant perceived load (cache-first) with eventual Supabase consistency and optimistic user actions.
- Standardize recurrence labeling and day key handling across list/detail.

## Terminology
- **Habit**: User-defined goal of type `track`, `timer`, or `schedule` with recurrence and optional vision link.
- **Vision**: Higher-order objective; habits can link via `visionGroupId` for grouping and future insights.
- **DayKey**: `yyyy-MM-dd` derived with the habit’s timezone (not device) for all occurrence/progress records.
- **Recurrence Days**: Set<Int> (1=Mon … 7=Sun) describing when the habit is expected.
- **HabitInstance**: A habit for a specific day (includes recurrenceDays, progress, completion flag).
- **HabitDayBundle**: Aggregated `now | upcoming | completed` instances for a day + window stats.
- **Occurrence / Progress**: Backend state for started/completed status and incremental progress (track/timer/schedule).

## Core Models (app)
- `HabitDraft`: creation/edit DTO; fields: name, emoji, type, recurrenceDays, timezone, reminders, visionGroupId, goals (track/timer/schedule-specific), notes (future).
- `HabitInstance`: id, visionGroupId?, name, emoji, type, startAt?, endAt?, progress (`reps(done,total)` | `time(total,remaining)`), completed, friends, recurrenceDays, `frequencyLabel` via `RecurrenceLabelFormatter`.
- `HabitDayBundle`: dateKey, now[], upcoming[], completed[], windowStats.
- `RecurrenceLabelFormatter`: centralized formatter → Daily / Weekdays / Weekends / Every Tue / Every Tue, Thu / N×/week / Custom.
- `DayKeyProvider`: `date.tv_dayKey(timeZone: habit.timezone)`; never device-local.
- `HabitCacheService`: in-memory + disk cache of bundles; invalidates if any habit missing recurrenceDays; TTL ~120s.
- `ReminderScheduler`: schedules/cancels local notifications per habit.

## Data Flow Overview
1) **List (Today view / day view)**
   - Cache-first: `HabitCacheService.load(dayKey)` → render instantly.
   - Background refresh from Supabase (feed service) → update cache + UI; realtime subscription scoped by dayKey for incremental updates.
2) **Detail**
   - If opened from list, passes `InitialData` from the tapped `HabitInstance` (instant render).
   - If opened cold, detail hydrates from cache via dayKey; then refreshes Supabase in background.
3) **Mutations (start/complete/undo/track)**
   - Optimistic UI in detail; list receives NotificationCenter `.habitUpdated` to refresh bundles.
   - Feed service writes to Supabase using habit timezone for dayKey; reload scheduled with short debounce.

## Creation Flow
- Inputs: name, emoji, type (track/timer/schedule), recurrenceDays, timezone (default user TZ), vision link (optional), reminders (time + enabled), goals:
  - Track: total count (units: times, ml, etc.), optional unit label.
  - Timer: duration; optional start window; auto end at duration.
  - Schedule: startAt + endAt window; completion is occupying window.
- Validation: name non-empty; duration/end > start; recurrenceDays non-empty unless explicitly “Custom once”? (future: allow one-off).
- On submit: create habit + recurrence + optional reminder; prewarm cache; post `.habitCreated`.

## Editing Flow
- Fetch current habit meta, schedule, track goal, recurrence, reminders, vision link.
- Edits preserve dayKey semantics (timezone unchanged unless explicitly edited).
- On save: update Supabase, cancel/reschedule reminders, invalidate cache for affected days, post `.habitUpdated`.
- On delete: cascade deletes occurrences/progress; cancel reminders; post `.habitDeleted`.

## Types & Progress Semantics
- **Track**: progress is reps. Completion when `done >= total` or user taps complete. Partial progress allowed. Undo resets completion and can restore progress.
- **Timer**: progress is elapsed / total. Start sets occurrence; countdown runs; complete when total elapsed or user taps complete. Undo resets completion and may restore remaining.
- **Schedule**: progress is occupancy of [start, end]. Completion when window reached or user completes early. Undo reopens.

## Recurrence & Labeling
- Source of truth: recurrenceDays Set<Int> in Supabase recurrence table.
- Formatter rules (shared): Daily (7), Weekdays (1-5), Weekends (6-7), single day → “Every Tue”, ≤3 days → “Every Tue, Thu”, else “N×/week”, empty → “Custom”.
- Frequency labels shown in list rows and detail summary.

## DayKey & Timezone
- All occurrence/progress mutations compute dayKey using habit timezone (not device). This avoids drift when traveling.
- Cache keys per dayKey. Realtime subscription filtered by dayKey.
- Edge: TZ change after creation—existing occurrences stick to stored timezone; editing timezone rekeys future occurrences only.

## Reminders
- `ReminderScheduler` issues local notifications per habit and recurrence. Cancels on delete or disable. Future: quiet hours & snooze.

## Today View / Day View UI
- Sections: Now, Upcoming, Completed (collapsible, persisted via AppStorage key `HabitsView.isCompletedExpanded`).
- Each row shows emoji, title, frequencyLabel, type-specific secondary text:
  - Track: `done/total` if total>1.
  - Timer: duration or start–end if started.
  - Schedule: start–end window.
- Trailing card mirrors main card height; shows checkmark or play.
- Interactions: tap row → detail; tap trailing → start/complete; drag for track progress; context menu (future).
- Data refresh: cache→UI, then async Supabase; realtime push for dayKey; mutation posts NotificationCenter event to refresh list.

## Detail View UI States
- Uses initial data or cached instance for instant render; background refresh for accuracy.
- Shows summaryText derived from progress + recurrence label; supports countdown for timer/schedule.
- Optimistic actions: start/complete/undo update UI immediately; rollback on error; always refetch snapshot afterward.
- Hides primary actions for future days; shows undo when completed.

## Occurrences & Progress Lifecycle
- Start: creates/updates occurrence for dayKey; sets isActive; may record startAt.
- Track update: updates progress row; keeps completion rules.
- Complete: marks occurrence completed, sets completed_at; pushes reload and streak refresh.
- Undo: uncomplete occurrence; restores progress (if available) or resets to zero.
- Realtime subscription (list) updates bundles when occurrence/progress changes for dayKey.

## Vision Linking
- Habits may store `visionGroupId`; Today view can group/filter (future). Deleting a vision does not delete habits; habits become unlinked. Future: show per-vision completion rate and streaks.

## Edge Cases & Reliability
- Missing recurrence in cache → invalidate and refetch (avoid “Custom” flicker).
- Offline: show cached bundle; mutations should queue? (current: fail with error; future: add retry queue).
- Double-tap actions: guarded by optimistic state + reload debounce to avoid duplicate writes.
- DST shifts: dayKey uses habit TZ midnight to avoid off-by-one; timer remaining uses that TZ for end.
- Deletion races: list observes `.habitDeleted` and removes from cache.

## Future Enhancements
- Offline mutation queue with reconciliation.
- Prefetch next/previous day bundles when scrolling the calendar.
- Reminder quiet hours and snooze actions.
- Vision insights dashboard (per-vision streaks, completion rates, time spent).
- Conflict resolution for multi-device concurrent edits.

## Testing Checklist
- Create/edit/delete for all types; recurrence variants (daily, weekdays, weekends, 1-day, 2-3-day, 4-6-day).
- DayKey correctness when device TZ differs from habit TZ (travel scenario).
- Cache-first render: open Today after cold launch → no flicker, correct frequency labels.
- Optimistic start/complete/undo: UI updates instantly, rolls back on forced error.
- Reminders: schedule, update, delete, and cancellation on habit delete.
- Realtime: occurrence change on another client reflects in current day bundle.
- Detail opened directly (no list context) hydrates from cache if available, otherwise Supabase fetch.
