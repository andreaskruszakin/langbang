# CLAUDE.md

Guidance for AI assistants working with this iOS codebase.

## Build Commands

```bash
xcodebuild build -scheme TunnelVision                    # Build
xcodebuild test -scheme TunnelVision                     # Test
xcodebuild build -scheme TunnelVision -configuration Release  # Release
```

**Targets:** TunnelVision, TunnelVisionMonitor, TunnelVisionShield, TunnelVisionTests

## Architecture

SwiftUI iOS 18.4+ habit tracking app using Clean Architecture with strict Layered Boundaries.

### Layer Overview & Dependency Flow

`App` (Root) → `Presentation` (UI) → `Domain` (Logic) ← `Data` (Impl)

1.  **App** imports `Presentation`, `Domain`, `Data`, `Core`. (The Assembler)
2.  **Presentation** imports `Domain`, `DesignSystem`. (The Consumer)
3.  **Data** imports `Domain`, `Core`. (The Provider)
4.  **Domain** imports **NOTHING**. (The Truth)
5.  **Core** imports **NOTHING**. (The Infra)

### Dependency Injection (Factory Pattern)

`AppContainer` is the central composition root (non-observable, lazy services), created once in `TunnelVisionApp`.

```swift
// ❌ BAD: Hidden dependency via Environment
@Environment(\.appDependencies) private var deps

// ✅ GOOD: Explicit Factory pattern in Views
struct FeatureView: View {
    @State private var vm: FeatureViewModel
    private let factory: PresentationDependencyFactory

    init(factory: PresentationDependencyFactory) {
        self.factory = factory
        _vm = State(initialValue: factory.feature.makeFeatureViewModel())
    }
}

// ✅ GOOD: Protocol-based injection in ViewModels
init(repository: HabitRepositoryProtocol, authStore: AuthStoreProtocol)
```

Key dependencies:
- `AppContainer` → The main factory
- `HabitFacadeProtocol` → Orchestrates habit-related logic
- `AuthStoreProtocol` → Read-only auth state (`@Observable`)

### Directory Structure

```
TunnelVision/
├── App/                    # Composition Root, Navigation, Lifecycle, Config
├── Domain/                 # INTERFACES & MODELS (Pure Swift, No Imports)
│   ├── Habit/
│   ├── User/
│   └── Shared/
├── Data/                   # IMPLEMENTATIONS (Repositories, DTOs, Mappers)
├── Presentation/           # FEATURES (Views, ViewModels)
├── Core/                   # INFRASTRUCTURE (Network, Utils, Logger)
└── DesignSystem/           # Visual Language (Atomic components)
```

### Domain Utilities (No Core Imports)

- Use `DomainDateUtils` / `DomainDayKeyUtils` in `TunnelVision/Domain/Shared/Logic` for day-key, date, ISO, and time-range helpers.
- Do **not** use `AppFormatters`, `TimeFormatters`, or `Date`/`String` extensions from `Core` inside `Domain`.

### Key Patterns

| Pattern | Description |
|---------|-------------|
| **Domain Models** | Pure Swift structs (`Sendable`). Never use DB entities or DTOs in UI. |
| **Mappers** | Convert low-level data (DTO/Entity) → Domain models. Lives in **Data Layer**. |
| **Interfaces** | Protocols defined in `Domain`, implemented in `Data`. |
| **Hybrid Model** | Use SwiftData Entities for Reading (View), Domain Models for Writing (Logic). |
| **Optimistic UI** | ViewModels update state immediately, calling Domain in background. |

### ViewModel Pattern

```swift
@MainActor
@Observable
final class FeatureViewModel {
    // UI-relevant properties
    var items: [Item] = []
    var isLoading = false
    
    // Protocol-based dependencies
    private let repository: ItemRepositoryProtocol
    
    init(repository: ItemRepositoryProtocol) {
        self.repository = repository
    }
}
```

### Code Health Signals

| Signal | Action |
|--------|--------|
| Method too long (> ~40 LOC) | Extract helper functions |
| File hard to navigate | Split via extensions (`ViewModel+Section.swift`) |
| Concrete class in init | Change to Protocol |
| `import SwiftUI` in Domain | ❌ REJECT. Remove UI dependencies from Logic. |
| Hidden dependencies | Pass via init, avoid global Singletons in features. |

## View Logic Rules

**Views must be "dumb"** — render-only with no business logic. All logic belongs in ViewModels.

### SwiftUI Best Practices

- Use `@State` for view-owned objects.
- Use `@Bindable` only when a view needs bindings to an observable model.
- Use `@Environment(Type.self)` to read shared state (e.g., `AuthStore`).
- Avoid work in `View.init`; prefer `task`, `onAppear`, or ViewModel init for side effects.
- If a view’s identity should reset when inputs change, use `.id(...)` explicitly.

### What Must Move to ViewModel

| ❌ Not Allowed in Views | Move To |
|------------------------|---------|
| Date calculations | `ViewModel+Display.swift` |
| Business rule checks | ViewModel computed properties |
| Progress/state determination | ViewModel |
| Data filtering/sorting | ViewModel |
| Anything that could be unit tested | ViewModel |

### Benefits

- **Testable**: ViewModels can be unit tested without UI
- **Previewable**: Views work with mock data instantly
- **Maintainable**: Single source of truth for state
- **Debuggable**: Logic errors are in one place

## Testing

Test files in `TunnelVisionTests/`. Mock services injected into ViewModels.
Mirror the source structure in the Test Target.

## Adding a New Feature

1. Define Domain Model in `Domain/[Feature]/Models/`
2. Define Interface in `Domain/[Feature]/Interfaces/`
3. Implement in `Data/[Feature]/Repositories/`
4. Create ViewModel in `Presentation/[Feature]/State/`
5. Build views in `Presentation/[Feature]/Views/`
6. Add factory method to appropriate sub-factory (e.g. `HabitFactory.swift`) and its protocol.
