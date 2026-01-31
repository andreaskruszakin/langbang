# Cache Strategy

This app uses a Hybrid Repository pattern (Remote → Local → Syncing) for primary data like Habits. Features should never own caches directly.

## Decisions
- Primary offline cache is Core Data (`LocalHabitRepository`).
- Syncing repositories orchestrate between Remote (Cloud) and Local (Disk) sources.
- No database-level caching for now (materialized views/Redis/PostgREST cache headers).
- Caches are transparent to features; cache metadata is optional and read-only.

## Ownership
- Repositories own cache behavior.
- Services consume repositories; they do not manage cache state.
- Features should not keep their own persistent caches.

## Cache Types
- Core Data: Primary persistence for Habits, Occurrences, and Progress.
- CacheStore: Secondary in-memory/disk cache for specific non-relational data (e.g., Leaderboard).
- CacheRegistry: Global registry for manual cache clears.

## Invalidation
- Local data is updated on every successful remote fetch.
- Relational integrity is managed by Core Data.

## Stale-While-Revalidate
- Local data is served immediately for "Instant UI".
- Remote fetches update Local data in the background.
- Use cache metadata (isFromCache, isStale) for UI hints if needed.

## Adding a New Hybrid Repository
1. Define a Protocol in Domain/Interfaces.
2. Implement Remote version in Data/Repositories/Remote.
3. Implement Local version in Data/Repositories/Local.
4. Implement Syncing version in Data/Repositories.
5. Register in Supabase/RepositoryRegistry.

## What To Avoid
- JSON-based caches for complex relational data.
- Feature-layer caches or static singletons inside views.
- Fetch-modify-send full models for small updates.
- Repositories returning stale data without SWR or explicit policy.
