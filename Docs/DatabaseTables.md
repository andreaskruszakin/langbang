# Database Tables

This is a human-friendly map of the Supabase schema. It explains why each table exists and whether it is used in the current app.

Status legend:
- Active: used in the current production app.
- Legacy: feature removed/paused; kept for possible return or data retention.
- Admin: safety/ops only (not user-facing).

## Habits (Core)
- `habits` (Active): main habit record (owner, title/emoji, type, timezone, visibility, vision group).
- `habit_schedule` (Active): optional time window for a habit (from/to).
- `habit_timer` (Active): duration-based habits (seconds).
- `habit_track_goal` (Active): goal-based habits (value + unit).
- `habit_recurrences` (Active): recurrence rules (frequency + optional JSON rules).
- `habit_recurrence_days` (Active): selected days of week for weekly recurrences.
- `habit_reminders` (Active): reminder times per habit.
- `habit_occurrences` (Active): per-day instance of a habit (start/end timestamps).
- `habit_progress` (Active): progress state for an occurrence (value, completed, skipped).
- `habit_blocks` (Active): app/domain/category blocks scoped to a habit.

## Vision Groups
- `vision_groups` (Active): group habits under a vision/goal.
- `vision_group_blocks` (Legacy): old vision-level blocking (replaced by `habit_blocks`).

## Social / Community
- `friends` (Active): friend requests + friendship status (used by friends/leaderboard).
- `vision_captures` (Active): daily capture marker for a vision group (camera/capture feature).
- `posts` (Legacy): feed posts (photo proofs).
- `comments` (Legacy): feed comments.
- `likes` (Legacy): feed likes.
- `boosts` (Legacy): feed boosts/encouragements.

## Users / System
- `user_profiles` (Active): app user profile (username, avatar, stats, settings).
- `device_tokens` (Active): push notification device tokens.
- `user_reports` (Admin): safety reports (user reporting/abuse).

## Views (Read-only Helpers)
- `habit_details`: joins habits + subtype tables into one read model (reads only).
- `v_habits_in_progress`: join of habits + occurrences + progress for quick "today" queries.
- `v_rls_status`: admin/debug view to check which tables have RLS enabled.
