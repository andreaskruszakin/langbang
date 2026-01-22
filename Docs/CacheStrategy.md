# Cache Strategy

This app uses in-app, repository-level caching with tag-based invalidation. Features should never own caches directly.

## Decisions
- Primary cache lives in the data layer (repository decorators).
- No database-level caching for now (materialized views/Redis/PostgREST cache headers) unless a feature requires it and is documented.
- Caches are transparent to features; cache metadata is optional and read-only.

## Ownership
- Repositories own cache behavior.
- Services consume repositories; they do not manage cache state.
- Features should not keep their own persistent caches.

## Cache Types
- CacheStore: local disk + in-memory cache with TTL and SWR support.
- CacheRegistry: global registry for manual cache clears (debug/support tools).

## Invalidation
- Tag-based invalidation is required for related reads.
- Example tags:
  - habit_{id}
  - user_{userId}
- Writes must invalidate all related list/detail caches.

## Stale-While-Revalidate
- Stale entries can be served immediately while a background refresh updates cache.
- Use cache metadata (isFromCache, isStale) for UI hints if needed.

## Adding a New Cached Repository
1. Wrap the remote repo with a cached decorator.
2. Define cache keys and tags.
3. Add invalidation on all write paths.
4. Ensure cache metadata is stripped before writing to cache.

## What To Avoid
- Feature-layer caches or static singletons inside views.
- Fetch-modify-send full models for small updates.
- Repositories returning stale data without SWR or explicit policy.
