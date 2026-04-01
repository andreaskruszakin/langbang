# agents.md

Project guidance for AI agents working in TunnelVision.

`Docs/Architecture.md` is the source of truth for architectural guardrails. If an older assistant doc or generic skill conflicts with this repo, follow the architecture doc and the local patterns in the touched area.

## Source of Truth

- Prefer official Apple guidance when making platform, API, UI, concurrency, Core Data, accessibility, or Human Interface decisions.
- If the agent is unsure, suspects guidance may have changed, or sees a conflict between memory and local habits, check Apple Developer Documentation, WWDC material, and Apple Human Interface Guidelines before making the change.
- Treat Apple’s official guidance as more authoritative than generic AI habits, blog posts, or stale examples.

## Project Snapshot

- Platform: iOS 18.4+
- UI: SwiftUI + Observation
- Concurrency: modern Swift concurrency and async/await
- Persistence: Core Data offline store in `TunnelVision/Data/Shared/Persistence`
- Composition root: `TunnelVision/App/CompositionRoot`

## Architecture Rules

- Layers:
  - App: entry points, navigation, dependency wiring
  - Core: shared models, repositories, utilities, system services
  - Features and Presentation: feature UI, view models, feature-scoped coordination
  - DesignSystem: reusable UI atoms and tokens
- Allowed dependencies:
  - Features/Presentation may depend on Core and DesignSystem
  - Features must not depend on other feature modules
  - Core must not depend on Features
- This repo currently has both `Features/` and `Presentation/`. Preserve the existing placement of the area you touch unless the task explicitly asks for a larger reorganization.

## SwiftUI Rules

- Views are render-focused. Keep business logic, filtering, sorting, state derivation, and async orchestration out of view bodies.
- View models own screen logic and state and should default to `@MainActor @Observable` when they are UI-facing.
- Views must not call repositories directly.
- Prefer modern SwiftUI APIs that fit the deployment target:
  - `NavigationStack`
  - semantic controls instead of gesture-only controls
  - `.task` / `.task(id:)` for lifecycle-bound async work
  - stable identity in `ForEach`
- Keep `body` cheap and side-effect free.
- Preserve local project conventions over generic MV-only SwiftUI advice. This repo explicitly uses view models.

## Dependency Injection

- `AppContainer` is the composition root.
- Pass dependencies explicitly through initializers and factory protocols.
- Use environment injection only for app-scoped shared observables already exposed by the container.
- Do not introduce new feature-level singletons or new `.shared` access patterns inside features.

## Repositories and Services

- Repositories live in `TunnelVision/Data` and implement domain/core protocols.
- Prefer partial updates instead of fetch-modify-send full-model writes when the code path supports it.
- Services are feature-scoped leaf nodes.
- Do not create service-to-service dependencies across features.
- Shared cross-feature logic belongs in Core utilities, mappers, or shared services.

## Core Data Rules

- Core Data is the primary offline source of truth for cached data in this app.
- Do not introduce parallel feature-owned persistence caches.
- Treat `NSManagedObject` and `NSManagedObjectContext` as isolation-bound.
- Do not pass managed objects or contexts across actor/task boundaries.
- Pass IDs or domain values across boundaries and refetch in the destination context when needed.
- Use background contexts for repository reads and writes.
- Reserve `viewContext` for main-actor UI-bound work.
- Prefer `await context.perform { ... }` for context work.
- Prefer the existing Core Data stack over introducing SwiftData into touched code unless the task explicitly asks for that migration.

## Swift Concurrency Rules

- Prefer async/await and structured concurrency over GCD and ad hoc `Task {}` usage.
- UI-bound types and mutations should stay on the main actor.
- Apply the smallest safe isolation fix when addressing concurrency issues.
- Avoid `@unchecked Sendable` unless the type is already proven thread-safe and there is no better structural fix.
- Do not move mutable shared state across tasks or actors without explicit isolation.

## Previews and Tests

- Use mocks, preview fixtures, or preview containers.
- Never hit production network or production persistence from previews.
- Add or update tests when changing view-model logic, domain rules, repository behavior, or persistence flows.

## Agent Workflow

- Make targeted changes. Avoid broad style churn.
- Check the nearest existing feature before introducing a new pattern.
- When architecture docs and local code differ, prefer `Docs/Architecture.md` and the established patterns in the files you are touching.
- When changing persistence or concurrency code, verify the build and the most relevant tests if feasible.
