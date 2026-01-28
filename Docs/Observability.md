# Observability

## Goals
- Understand query counts per operation.
- Identify cache hit/miss behavior.
- Track slow or failing flows during development.

## Current Tools
- `DBCallCounter` for query counting in repositories and mutation services.
- `CacheStore` debug logging on persistence errors (`#if DEBUG`).
- Feature‑scoped debug prints gated by `#if DEBUG` (use sparingly).

## When adding new flows
- Add `DBCallCounter` coverage for multi‑step mutations.
- Log cache hit/miss paths where it affects UI behavior.
- Prefer structured logging and remove noisy prints before shipping.
