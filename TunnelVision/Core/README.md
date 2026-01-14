# Core Architecture

This folder implements **Clean Architecture** for TunnelVision, providing strict separation between the external Supabase API and internal app logic.

## 📁 Directory Structure

```
Core/
├── Domain/                     # PURE SWIFT (no external dependencies)
│   ├── Models/                 # Domain entities consumed by UI
│   └── Interfaces/             # Repository protocols (contracts)
│
├── Data/                       # IMPLEMENTATION (Supabase integration)
│   ├── DTOs/                   # Auto-generated types from Supabase
│   ├── Mappers/                # DTO → Domain converters
│   ├── Models/                 # Legacy Row types (being migrated)
│   └── Repositories/           # Concrete protocol implementations
│
├── Supabase/                   # Supabase client & registry
├── Managers/                   # Global managers (blocking, notifications)
├── Models/                     # Shared enums (HabitType, etc.)
└── Utils/                      # Shared utilities
```

---

## 🏛️ Layer Responsibilities

### Domain Layer (`Domain/`)

The **"What"** — defines capabilities without knowing implementation details.

| Folder | Purpose |
|--------|---------|
| `Models/` | Pure Swift structs used by ViewModels/UI. CamelCase, proper types (`Date`, `UUID`). |
| `Interfaces/` | Repository protocols defining data operations. **Must end with `Protocol`**. |

**Domain Models:**
- `AppUser` — User profile (named to avoid collision with `Auth.User`)
- `Friend` — Friendship with status
- `Habit` — Habit definition
- `HabitOccurrence` — Daily habit instance with progress
- `VisionGroup` — Vision category for habits

### Data Layer (`Data/`)

The **"How"** — implements protocols using Supabase SDK.

| Folder | Purpose |
|--------|---------|
| `DTOs/` | `SupabaseTypes.swift` — auto-generated from Supabase CLI |
| `Mappers/` | Static converters: `UserMapper.toDomain(dto)` |
| `Repositories/` | `SupabaseUserRepository` implements `UserRepositoryProtocol` |
| `Models/` | Legacy `*Row` types (prefer DTOs for new code) |

---

## 🔄 Data Flow

```
┌─────────────┐     ┌──────────────┐     ┌────────────┐     ┌──────────┐
│  Supabase   │ ──► │     DTO      │ ──► │   Mapper   │ ──► │  Domain  │
│  (Network)  │     │ (PublicSchema)│     │ (toDomain) │     │  Model   │
└─────────────┘     └──────────────┘     └────────────┘     └──────────┘
                                                                  │
                                                                  ▼
┌─────────────┐     ┌──────────────┐     ┌────────────┐     ┌──────────┐
│    View     │ ◄── │  ViewModel   │ ◄── │ Repository │ ◄───┤ Protocol │
│   (SwiftUI) │     │   (State)    │     │  (Supabase)│     │(Interface)│
└─────────────┘     └──────────────┘     └────────────┘     └──────────┘
```

---

## 📅 Date Handling (IMPORTANT)

### ISO8601 Format from Supabase

All dates from Supabase are **ISO8601 strings**. Use the standard parsing pattern:

```swift
// In Mappers — use STATIC formatters (never create in loops)
private static let iso8601Formatter: ISO8601DateFormatter = {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter
}()

// Fallback without fractional seconds
private static let iso8601FallbackFormatter: ISO8601DateFormatter = {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    return formatter
}()

private static func parseDate(_ dateString: String) -> Date {
    iso8601Formatter.date(from: dateString) 
        ?? iso8601FallbackFormatter.date(from: dateString) 
        ?? Date()
}
```

### DayKey Format

Habits use **`yyyy-MM-dd`** format in the habit's timezone (not device timezone):

```swift
// Example: "2026-01-14"
let dayKey = DateFormatter.dayKey.string(from: date)
```

### Timezone Handling

- Each habit stores its own `timezone` (e.g., `"America/New_York"`)
- Always use habit's timezone for DayKey calculations
- See `HabitTimezoneHelper` for utilities

---

## 🔧 Regenerating DTOs

When the database schema changes:

```bash
# From project root
supabase gen types --lang=swift --project-id YOUR_PROJECT_ID > \
    TunnelVision/Core/Data/DTOs/SupabaseTypes.swift
```

Then:
1. Comment out `VRlsStatusSelect` (uses unsupported type)
2. Verify mappers still compile
3. Update mappers if fields changed

---

## 📝 Adding a New Entity

Follow this checklist for each new entity:

### 1. Domain Model (`Domain/Models/NewEntity.swift`)
```swift
struct NewEntity: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let name: String
    let createdAt: Date
    // Use camelCase, proper types, minimal optionals
}
```

### 2. Domain Protocol (`Domain/Interfaces/NewEntityRepositoryProtocol.swift`)
```swift
protocol NewEntityRepositoryProtocol {
    func fetch(id: UUID) async throws -> NewEntity
    func fetchAll(userId: UUID) async throws -> [NewEntity]
    func create(_ entity: NewEntity) async throws -> NewEntity
    func update(_ entity: NewEntity) async throws -> NewEntity
    func delete(id: UUID) async throws
}
```

### 3. Mapper (`Data/Mappers/NewEntityMapper.swift`)
```swift
enum NewEntityMapper {
    private static let iso8601Formatter: ISO8601DateFormatter = { ... }()
    
    static func toDomain(_ dto: PublicSchema.NewEntitiesSelect) -> NewEntity {
        // Faithful translation only — no business logic!
        NewEntity(
            id: dto.id,
            name: dto.name,
            createdAt: parseDate(dto.createdat)
        )
    }
}
```

### 4. Repository (`Data/Repositories/SupabaseNewEntityRepository.swift`)
```swift
final class SupabaseNewEntityRepository: NewEntityRepositoryProtocol {
    private let client: SupabaseClient
    
    init(client: SupabaseClient) {
        self.client = client
    }
    
    func fetch(id: UUID) async throws -> NewEntity {
        let dto: PublicSchema.NewEntitiesSelect = try await client
            .from("new_entities")
            .select()
            .eq("id", value: id)
            .single()
            .execute()
            .value
        
        return NewEntityMapper.toDomain(dto)
    }
}
```

### 5. Register in `RepositoryRegistry`
```swift
lazy var newEntityRepository: NewEntityRepositoryProtocol = 
    SupabaseNewEntityRepository(client: client)
```

---

## ⚠️ Special Cases & Gotchas

### 1. Table Name Mismatches
Always verify table names match the database:
```swift
// ✅ Correct
.from("habit_blocks")

// ❌ Wrong (old name)
.from("habit_block_config")
```

### 2. Email Not in user_profiles
Email comes from `Auth.User`, not the `user_profiles` table:
```swift
let email = try? await client.auth.session.user.email
return UserMapper.toDomain(dto, email: email ?? "")
```

### 3. HabitType Ambiguity
Two `HabitType` exist:
- `PublicSchema.HabitType` — DTO enum from Supabase
- `HabitType` — App enum in `Core/Models/HabitModels.swift`

Convert via raw values in mappers:
```swift
let habitType: HabitType = dto.habitType
    .flatMap { HabitType(rawValue: $0.rawValue) } ?? .track
```

### 4. Legacy Row Types
`Data/Models/` contains legacy `*Row` types. For new code:
- Prefer `PublicSchema.*Select` DTOs
- Map to Domain models via Mappers

### 5. JSONB Fields
Some columns (`stats`, `identifiers`) use `AnyJSON`:
```swift
// Cast in mapper if needed
let stats = dto.stats as? [String: Any] ?? [:]
```

---

## 🧪 Testing

Repositories are protocol-based for easy mocking:

```swift
class MockUserRepository: UserRepositoryProtocol {
    var mockUser: AppUser?
    
    func fetchUser(id: UUID) async throws -> AppUser {
        guard let user = mockUser else { throw TestError.notFound }
        return user
    }
    // ...
}
```

---

## 📚 Related Documentation

- [CLAUDE.md](../../CLAUDE.md) — Project-wide conventions
- [DATABASE_ARCHITECTURE_PLAN.md](../../DATABASE_ARCHITECTURE_PLAN.md) — Original architecture plan
- [Feature Documentation](../App/Documentation/features/) — Feature-specific specs
