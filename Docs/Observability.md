# Observability

## Goals
- Understand query counts per operation.
- Identify cache hits/misses.
- Track slow operations.

## Current Tools
- Cache logging (CacheStore + CacheLogging).
- Debug query counting (DBCallCounter).

## When adding new flows
- Log cache hit/miss paths where relevant.
- Track query count for multi-step mutations.
