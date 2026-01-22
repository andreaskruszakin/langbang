# Data Layer

The **"How"** of the application — Supabase integration and data transformation.

## 📁 Structure

```
Data/
├── DTOs/           # Auto-generated Supabase types
├── Mappers/        # DTO → Domain converters
├── Repositories/   # Protocol implementations
└── Models/         # Legacy Row types (migrating away)
```

---

## DTOs/

**Purpose:** Data Transfer Objects that match Supabase tables exactly.

### SupabaseTypes.swift

Auto-generated using Supabase CLI:

```bash
supabase gen types --lang=swift --project-id YOUR_PROJECT_ID > \
    TunnelVision/Core/Data/DTOs/SupabaseTypes.swift
```

Contains:
- `PublicSchema.*Select` — Read operations
- `PublicSchema.*Insert` — Create operations  
- `PublicSchema.*Update` — Update operations
- Enums: `FrequencyType`, `HabitType`, `ProgressUnit`, `FriendStatus`

**Never edit manually** — regenerate when schema changes.

---

## Mappers/

**Purpose:** Transform ugly database format → clean app format.

### Pattern

```swift
enum UserMapper {
    // STATIC formatter (never instantiate in loops!)
    private static let iso8601Formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    
    static func toDomain(_ dto: PublicSchema.UserProfilesSelect) -> AppUser {
        // Faithful translation only — NO business logic
        AppUser(
            id: dto.id,
            username: dto.username,
            displayName: dto.displayname ?? dto.username,
            // ...
        )
    }
}
```

### Rules

| ✅ Do | ❌ Don't |
|-------|----------|
| Use static DateFormatters | Create formatters in functions |
| Map nil → nil faithfully | Apply defaults like "Guest" |
| Convert types (String → Date) | Add business logic |
| Use raw value conversion for enums | Assume enum values |

### Current Mappers

| Mapper | DTO | Domain |
|--------|-----|--------|
| `UserMapper` | `UserProfilesSelect` | `AppUser` |
| `FriendMapper` | `FriendsSelect` | `Friend` |
| `HabitMapper` | `HabitsSelect` | `Habit` |
| `HabitOccurrenceMapper` | `HabitOccurrencesSelect` | `HabitOccurrence` |
| `VisionGroupMapper` | `VisionGroupsSelect` | `VisionGroup` |

---

## Repositories/

**Purpose:** Concrete implementations that talk to Supabase.

### Clean Architecture Pattern

```swift
final class SupabaseUserRepository: UserRepositoryProtocol {
    private let client: SupabaseClient
    
    init(client: SupabaseClient) {
        self.client = client
    }
    
    func fetchUser(id: UUID) async throws -> AppUser {
        // 1. Fetch DTO
        let dto: PublicSchema.UserProfilesSelect = try await client
            .from("user_profiles")
            .select()
            .eq("id", value: id)
            .single()
            .execute()
            .value
        
        // 2. Map to Domain
        return UserMapper.toDomain(dto)
    }
}
```

### Repository Types

| Type | Pattern | Returns |
|------|---------|---------|
| `Supabase*Repository` | Clean Architecture | Domain Models |
| Legacy (`HabitRepository`, etc.) | Direct | Row types |

---

## Models/ (Legacy)

**Purpose:** Legacy `*Row` types from before Clean Architecture migration.

### Status

These are being **phased out**. For new code:
- ✅ Use `PublicSchema.*Select` DTOs
- ✅ Map to Domain models
- ❌ Don't create new `*Row` types

### Migration Path

```
Legacy:                          Clean Architecture:
HabitRow                    →    PublicSchema.HabitsSelect → HabitMapper → Habit
UserProfileRow              →    PublicSchema.UserProfilesSelect → UserMapper → AppUser
```

---

## ⚠️ Common Pitfalls

### 1. Wrong Table Names

```swift
// ✅ Verify against actual database
.from("habit_blocks")

// ❌ Old/wrong names cause runtime errors
.from("habit_block_config")
```

### 2. Date Parsing

```swift
// ✅ Two formatters for Supabase variants
private static let iso8601Formatter: ISO8601DateFormatter = { ... }()
private static let iso8601FallbackFormatter: ISO8601DateFormatter = { ... }()

// ❌ Single formatter may fail on some dates
```

### 3. Email from Auth

```swift
// ✅ Email comes from Auth, not user_profiles
let email = try? await client.auth.session.user.email
return UserMapper.toDomain(dto, email: email ?? "")

// ❌ dto.email doesn't exist
```

### 4. Enum Conversion

```swift
// ✅ Safe conversion via raw values
let habitType: HabitType = dto.habitType
    .flatMap { HabitType(rawValue: $0.rawValue) } ?? .track

// ❌ Direct cast may crash
let habitType = dto.habitType as! HabitType
```
