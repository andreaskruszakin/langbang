# Habit Feature

The Habit feature is the largest domain and follows a layered structure with feature‑specific subfolders.

## Structure
- `Application/` — orchestration services (mutation, retroactive, offline queue)
- `Creation/` — creation flow UI + view models
- `Dashboard/` — main list views + view models
- `Detail/` — detail views + view models
- `Data/` — query adapters and feed mapping
- `Inspiration/` — inspiration generation (static/AI)
- `Streak/` — streak UI helpers
- `Shared/` — shared UI components, formatting, and helpers

## Dependency Flow
Views → State → Application/Domain → Core

## Key Facade
- `HabitServices` (in `Application/Composition/`) groups habit‑related services from `AppDependencies`.

## Rules
- Views and view models do not call repositories directly.
- Repository access goes through `HabitServices` or feature services.
- Shared UI components stay in `Shared/`; reusable atoms go to `DesignSystem`.
