# Data Layer

The **"How"** of the application — Supabase integration and data transformation.

## Structure

```
Data/
├── DTOs/         # Auto-generated Supabase types
├── Mappers/      # DTO → Domain converters
└── Repositories/ # Protocol implementations
```

## DTOs

Auto-generated using Supabase CLI:

```bash
supabase gen types --lang=swift --project-id YOUR_PROJECT_ID > \
    TunnelVision/Core/Data/DTOs/SupabaseTypes.swift
```

**Do not edit manually.** Regenerate when schema changes.

## Mappers

Mappers convert database shapes into domain models without business logic.

Rules:
- Use static date formatters (never create in loops).
- Map nil → nil faithfully (no UI defaults here).
- Convert enum raw values safely.

## Repositories

Repositories implement Core/Domain protocols and encapsulate Supabase calls. Example pattern:

```swift
final class ProfileRepository: ProfileRepositoryProtocol {
    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    func fetchProfile(id: UUID) async throws -> AppUser {
        let dto: PublicSchema.UserProfilesSelect = try await client
            .from("user_profiles")
            .select()
            .eq("id", value: id)
            .single()
            .execute()
            .value

        return UserMapper.toDomain(dto)
    }
}
```

## Common Pitfalls

- Use `JSONDecoder.tv()` for Supabase decoding.
- Verify table names against the schema (see `Docs/DatabaseTables.md`).
- Email comes from auth session, not `user_profiles`.
