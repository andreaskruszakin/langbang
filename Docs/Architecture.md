# Architecture Guardrails

This document defines the boundaries for a production-safe codebase. All features should follow these rules.

## Layers
- Core: shared models, utilities, repositories, cache, platform services.
- Features: business logic and UI for a specific domain (Habit, Profile, Auth, etc.).
- DesignSystem: reusable UI atoms and tokens.

## Dependency Rules
- Features may depend on Core and DesignSystem.
- Features must not depend on other feature modules.
- Core must not depend on Features.

## Services
- Services are leaf nodes: no service-to-service calls across features.
- If shared logic is needed by multiple services, move it to Core.
- A service should own its own domain logic; avoid pass-through wrappers.

## Repositories
- Repositories are accessed only from services.
- Views and view models should never call repositories directly.
- Use partial updates; avoid fetch-modify-send full models.

## Caching
- Cache behavior lives in repository decorators only.
- Features and services do not own caches.
- Tag-based invalidation is required for related reads.

## Dependency Injection
- AppDependencies is the composition root only.
- Features receive explicit protocols or service bundles.
- Avoid .shared usage in feature code.
- Avoid global dependency containers; pass dependencies explicitly at app entry points.

## Auth Isolation
- All auth logic lives in Core/Auth or Features/Auth.
- Other features consume AuthSessionProviding or AuthStoreProtocol only.

## Realtime
- Realtime is disabled by default and must be justified per feature.
- If added, document schema/table/filter and teardown behavior.

## Previews and Tests
- Use mocks or preview dependencies.
- Do not access production DB or network in previews.
