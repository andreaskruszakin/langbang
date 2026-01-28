# Features Directory: Architectural Standards

Feature folders follow **Feature‑Sliced Design** with a lightweight MVVM split.

## Standard Feature Structure

```
Features/<Feature>/
├── Views/   # SwiftUI views + local components
├── State/   # @MainActor @Observable view models
└── Domain/  # Feature models + logic
```

## Optional Subfolders (large features)
- `Application/` — orchestration services, mutation pipelines
- `Data/` — feature‑specific query adapters (when Core repos aren’t enough)
- `Shared/` — shared UI components or preview data scoped to the feature

## Dependency Flow
Views → State → Domain/Application → Core

## Guidelines
- Views are render‑only.
- View models own logic and call services/repositories.
- Feature code never depends on other feature modules.
