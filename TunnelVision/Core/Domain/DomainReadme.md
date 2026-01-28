# Domain Layer

The **"What"** of the application — pure Swift models and repository contracts.

## Structure

```
Domain/
├── Models/      # Domain entities
└── Interfaces/  # Repository protocols
```

## Models

Domain models are UI‑ready value types (e.g., `Habit`, `HabitOccurrence`, `VisionGroup`, `AppUser`).

Conventions:
- CamelCase property names.
- Use proper types (`UUID`, `Date`) instead of strings.
- Conform to `Sendable` where safe.

## Interfaces

Protocols define the data operations without implementation details.

Current protocols and implementations:
- `HabitRepositoryProtocol` → `HabitRepository` (+ `CachedHabitRepository` decorator)
- `HabitSummaryRepositoryProtocol` → `HabitSummaryRepository`
- `HabitFeedRepository` → feature-scoped implementations
- `ProfileRepositoryProtocol` → `ProfileRepository`
- `VisionRepositoryProtocol` → `VisionRepository`
- `FriendRepositoryProtocol` → `SupabaseFriendRepository`
- `EdgeRepositoryProtocol` → `EdgeRepository`

## Benefits
- Testability via mocks.
- Feature code doesn’t import Supabase.
- Schema changes are localized to mappers/repositories.
