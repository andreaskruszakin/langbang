# Architecture Guardrails

These guardrails keep the app predictable, testable, and production‑safe.

## Platform + UI
- Target: iOS 18.4+
- UI: SwiftUI + Observation (`@Observable` view models)

## Layers
- **App**: entry points, navigation, dependency wiring.
- **Core**: shared models, repositories, system services, utilities.
- **Features**: business logic + UI per domain (Auth, Habit, Social, etc.).
- **DesignSystem**: reusable UI atoms and tokens.

## Dependency Rules
- Features may depend on Core and DesignSystem.
- Features must not depend on other feature modules.
- Core must not depend on Features.

## View / State Rules
- Views are render‑only (layout + styling).
- View models own logic and state, are `@MainActor @Observable`.
- Views do not call repositories directly.

## Services
- Services are feature‑scoped leaf nodes.
- No service‑to‑service calls across features.
- Shared logic moves to Core utilities or mappers.

## Repositories
- Repositories live in Core/Data and implement Core/Domain protocols.
- Prefer partial updates instead of fetch‑modify‑send full models.

## Caching
- Cache behavior lives in Core/Data/Repositories via the Hybrid Pattern (SyncingRepository).
- Core Data (LocalRepository) is the primary source of truth for offline data.
- Features should not create their own persistent caches.

## Dependency Injection
- `AppDependencies` is the composition root.
- Pass dependencies explicitly; avoid new `.shared` usage in features.

## Realtime
- Realtime is not used by default.
- If introduced, document schema/table/filter + teardown path.

## Previews and Tests
- Use mocks or preview dependencies.
- Never hit production DB/network in previews.
