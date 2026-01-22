# Domain Layer

The **"What"** of the application — pure Swift with no external dependencies.

## 📁 Structure

```
Domain/
├── Models/         # Pure Swift structs (Domain Entities)
└── Interfaces/     # Repository protocols (Contracts)
```

---

## Models/

**Purpose:** Clean, UI-ready entities consumed by ViewModels and Views.

| Model | Description | Maps From |
|-------|-------------|-----------|
| `AppUser` | User profile (avoids `Auth.User` collision) | `PublicSchema.UserProfilesSelect` |
| `Friend` | Friendship with status | `PublicSchema.FriendsSelect` |
| `Habit` | Habit definition | `PublicSchema.HabitsSelect` |
| `HabitOccurrence` | Daily habit instance with progress | `PublicSchema.HabitOccurrencesSelect` |
| `VisionGroup` | Vision category for grouping habits | `PublicSchema.VisionGroupsSelect` |

### Conventions

```swift
struct ExampleModel: Identifiable, Codable, Equatable, Sendable {
    let id: UUID                    // Not String
    let displayName: String         // camelCase
    let createdAt: Date             // Not String
    var isActive: Bool = true       // Defaults where sensible
}
```

- **CamelCase** property names
- **Proper types** (`UUID`, `Date`, not `String`)
- **Minimal optionals** — provide defaults where possible
- **Sendable** for Swift 6 concurrency safety

---

## Interfaces/

**Purpose:** Contracts defining what data operations exist (not how they work).

### Naming Convention

All protocols **must** end with `Protocol`:

```swift
// ✅ Correct
protocol UserRepositoryProtocol { }

// ❌ Wrong
protocol UserRepository { }
```

### Standard Methods

```swift
protocol ExampleRepositoryProtocol {
    func fetch(id: UUID) async throws -> Example
    func fetchAll(userId: UUID) async throws -> [Example]
    func create(_ item: Example) async throws -> Example
    func update(_ item: Example) async throws -> Example
    func delete(id: UUID) async throws
}
```

### Current Protocols

| Protocol | Implementation |
|----------|----------------|
| `UserRepositoryProtocol` | `SupabaseUserRepository` |
| `FriendRepositoryProtocol` | `SupabaseFriendRepository` |
| `VisionGroupRepositoryProtocol` | `SupabaseVisionGroupRepository` |
| `HabitOccurrenceRepositoryProtocol` | `SupabaseHabitOccurrenceRepository` |
| `HabitRepositoryProtocol` | `HabitRepository` (legacy) |
| `ProfileRepositoryProtocol` | `ProfileRepository` (legacy) |
| `SocialRepositoryProtocol` | `SocialRepository` (legacy) |
| `VisionRepositoryProtocol` | `VisionRepository` (legacy) |

---

## Benefits

1. **Testability** — Mock repositories by implementing protocols
2. **Decoupling** — UI code never imports Supabase
3. **Stability** — Schema changes only affect mappers, not the whole app
4. **Swappability** — Could switch backends without touching ViewModels
