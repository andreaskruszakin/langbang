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

SwiftUI iOS 18.4+ habit tracking app using **Feature-Sliced Design** with clean MVVM architecture.

### Project Structure

```
TunnelVision/
├── App/                    # Root app, navigation, documentation
├── Core/                   # Shared infrastructure
│   ├── Auth/              # AuthStore, session management
│   ├── Cache/             # CacheStore, CacheRegistry
│   ├── Data/              # DTOs, Mappers, Repositories
│   ├── Domain/            # Interfaces (protocols), shared models
│   ├── Managers/          # App blocking, notifications
│   ├── Services/          # DeepLink, Storage
│   ├── Supabase/          # Client provider, realtime, services
│   └── Utils/             # Formatters, extensions, helpers
├── Features/              # Feature modules (see below)
└── DesignSystem/          # Tokens + atomic components
```

### Dependency Injection

`AppDependencies` is the composition root (non-observable, lazy services), created once and injected via SwiftUI Environment:

```swift
// Access in views
@Environment(\.appDependencies) private var deps

// ViewModels receive dependencies via init
init(habitRepository: HabitRepositoryProtocol, sessionProvider: AuthSessionProviding)
```

Key dependencies:
- `SupabaseClientProvider.shared` → Supabase client + realtime
- `RepositoryRegistry` → all data repositories
- `AuthStore` → auth state (`@Observable`)

### Feature Structure

Each feature in `Features/` follows a 3-layer pattern:

| Layer | Purpose | Contains |
|-------|---------|----------|
| **Views/** | Pure SwiftUI, no business logic | Views, Components, Sheets |
| **State/** | UI state management | `@MainActor` ViewModels with `@Published` |
| **Domain/** | Business logic | Shadow Entities, Services, Models |

**Dependency flow:** Views → State (ViewModels) → Domain (Services) → Core/Data

**Complex features** (like Habit) may have additional folders:
- `Application/` — orchestration services (blocking, mutation, retroactive)
- `Creation/` — creation flow views + viewmodel
- `Dashboard/` — main list views
- `Detail/` — detail views + services
- `Data/` — query services

### Key Patterns

| Pattern | Description |
|---------|-------------|
| **Shadow Entities** | Pure Swift structs for UI (e.g., `Habit`, `HabitOccurrence`). Never use DB types in Views. |
| **Mappers** | Convert DB responses → Domain models in `Core/Data/Mappers/` |
| **Repository Protocols** | Defined in `Core/Domain/Interfaces/`, implemented in `Core/Data/Repositories/` |
| **Cache-first** | `CachedHabitRepository` provides instant load with eventual consistency |
| **Optimistic UI** | Mutations update UI immediately, rollback on error |
| **Offline Queue** | `OfflineMutationQueue` — actor-backed, disk-persisted, auto-retry |

### ViewModel Pattern

```swift
@MainActor
@Observable
final class FeatureViewModel {
    private(set) var items: [Item] = []
    private(set) var isLoading = false
    var error: Error?
    
    private let repository: ItemRepositoryProtocol
    
    init(repository: ItemRepositoryProtocol) {
        self.repository = repository
    }
    
    func load() async { ... }
}
```

### Habit System

Three habit types:
- **Track** — count-based (reps). Progress = done/total
- **Timer** — duration-based. Progress = elapsed/total seconds
- **Schedule** — time window (8-9 AM). Progress = window remaining

**DayKey:** Always uses habit's timezone (`yyyy-MM-dd`), not device timezone.

**App Blocking:** Schedule/timer habits can block apps via Screen Time API. Components: `HabitBlockingService`, `AppBlockingManager`, `ScheduleBlockingManager`, `TunnelVisionMonitor` extension.

### DesignSystem

Token-based design system in `DesignSystem/`:

```
DesignSystem/
├── Tokens/         # Colors, Spacing, Typography, Dimensions
├── Buttons/        # PrimaryButton, SecondaryButton, GlassButton
├── Cards/          # GlassCardModifier, CardTokens
├── Inputs/         # StyledTextField, SearchField
├── Feedback/       # LoadingView, ErrorView, EmptyStateView
├── Rows/           # ListRow, ToggleRow, PickerRow
└── Sheets/         # SheetContainer, SheetHeader
```

Use design system components. Don't create custom buttons/cards/inputs unless necessary.

### Supabase Integration

```swift
// ✅ Correct: Use repository via AppDependencies
let habits = try await deps.repositoryRegistry.habitRepository.fetchHabits(for: userId)

// ✅ Correct: Decode with proper date handling
let decoder = JSONDecoder.tv()
```

- All repositories accessed via `RepositoryRegistry`
- Realtime via `SupabaseClientProvider.shared.realtimeRegistry`
- Decoding: Always use `JSONDecoder.tv()` for date handling

## Code Health Signals

| Signal | Action |
|--------|--------|
| Method too long (> ~40 LOC) | Extract helper functions |
| File hard to navigate | Split via extensions (`ViewModel+Section.swift`) |
| Too many init parameters | Use config struct or builder |
| Deeply nested logic | Early returns, guard statements |
| Repeated code | Extract to shared service or extension |
| Adding new files or large extensions | Add `// MARK: -` sections for navigation |

Use protocol-based DI for testability.

## View Logic Rules

**Views must be "dumb"** — render-only with no business logic. All logic belongs in ViewModels.

### Apple SwiftUI Best Practices

- Use `@State` for view-owned models.
- Use `@Bindable` only when a view needs bindings to an observable model.
- Use `@Environment(Type.self)` to read injected observable models.
- Avoid work in `View.init`; prefer `task`, `onAppear`, or ViewModel init for side effects.
- Keep observable state limited to UI-relevant fields to reduce re-render churn.
- Use `Binding` only for state owned by the parent (avoid back-door mutations).
- If a view’s identity should reset when inputs change, use `.id(...)` explicitly.

### Platform Requirement

- This project targets **iOS 18.4+** and uses the Observation model throughout.

### What Belongs in Views

| ✅ Allowed | Example |
|-----------|---------|
| Layout & styling | `VStack`, `padding`, `font` |
| Local UI state | `@State var isExpanded` |
| Animations | `withAnimation { }` |
| View composition | Breaking into smaller views |
| Simple conditional rendering | `if vm.isLoading { LoadingView() }` |

### What Must Move to ViewModel

| ❌ Not Allowed in Views | Move To |
|------------------------|---------|
| Date calculations | `ViewModel+Display.swift` |
| Business rule checks | ViewModel computed properties |
| Progress/state determination | ViewModel |
| Data filtering/sorting | ViewModel |
| Time parsing/formatting with logic | ViewModel |
| Anything that could be unit tested | ViewModel |

### Pattern: Thin View Extensions

When Views need computed properties, create thin delegation layers:

```swift
// ❌ Bad: Logic in View
extension HabitDetailView {
    var isScheduleActive: Bool {
        guard vm.kind == .schedule else { return false }
        return vm.currentInstance?.hasBeenStarted == true  // Logic!
    }
}

// ✅ Good: View delegates to ViewModel
extension HabitDetailView {
    var isScheduleActive: Bool { vm.isScheduleActive }  // Delegation only
}

// ✅ Good: Logic lives in ViewModel
extension HabitDetailViewModel {
    var isScheduleActive: Bool {
        guard kind == .schedule else { return false }
        return currentInstance?.hasBeenStarted == true
    }
}
```

### Benefits

- **Testable**: ViewModels can be unit tested without UI
- **Previewable**: Views work with mock data instantly
- **Maintainable**: Single source of truth for state
- **Debuggable**: Logic errors are in one place

## Testing

```swift
@testable import TunnelVision

@MainActor
final class FeatureViewModelTests: XCTestCase {
    func testLoad() async {
        let mockRepo = MockItemRepository()
        let vm = FeatureViewModel(repository: mockRepo)
        await vm.load()
        XCTAssertEqual(vm.items.count, 2)
    }
}
```

Test files in `TunnelVisionTests/`. Mock services injected into ViewModels.

## Adding a New Feature

1. Create `Features/FeatureName/` with `Views/`, `State/`, `Domain/`
2. Define Shadow Entity in `Domain/FeatureModels.swift`
3. Create ViewModel in `State/FeatureViewModel.swift`
4. Build views in `Views/FeatureView.swift`
5. If needed, add repository protocol to `Core/Domain/Interfaces/`
6. Add to Xcode project target

## Documentation

Feature specs in `TunnelVision/App/Documentation/features/`.
