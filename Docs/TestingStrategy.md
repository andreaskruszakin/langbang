# Testing Strategy

## Priorities
- Service logic and repository decorators.
- Cache invalidation and mutation flows.
- Critical UI flows (smoke tests).

## Minimum Baseline
- Unit tests for core services and view models.
- One smoke test per critical flow.
- Run tests in CI before release builds.

## Where Tests Live
- `TunnelVisionTests/` for unit tests and lightweight integration tests.
