# Core Architecture

Core contains shared infrastructure, models, and system services. It isolates external APIs (Supabase, system frameworks) from feature code.

## Directory Structure (current)

```
Core/
├── Auth/           # Auth store + session coordination
├── Cache/          # CacheStore + CacheRegistry
├── Data/           # DTOs, Mappers, Repositories
├── Dependencies/   # AppContainer (composition root)
├── Domain/         # Domain models + repository protocols
├── Managers/       # Notifications, blocking helpers
├── Persistence/    # Local persistence (shield repo, timers)
├── Services/       # Cross‑cutting app services (push, deep link, etc.)
├── Supabase/       # Supabase config + client provider + repository registry
├── SystemServices/ # Screen Time, DeviceActivity, orchestrators
└── Utils/          # Formatters, helpers, extensions
```

## Layer Responsibilities

### Domain (`Core/Domain`)
- **Models**: Pure Swift structs used by view models and features.
- **Interfaces**: Repository protocols (contracts) implemented in Core/Data.

### Data (`Core/Data`)
- **DTOs**: `SupabaseTypes.swift` (generated from Supabase schema).
- **Mappers**: DTO → domain conversions.
- **Repositories**: Supabase-backed implementations.

### Supabase (`Core/Supabase`)
- `SupabaseConfig.swift`: URL/key resolution.
- `SupabaseClientProvider.swift`: owns `SupabaseClient`.
- `RepositoryRegistry.swift`: repository wiring (includes cached decorators).

## Data Flow

```
Supabase -> DTO -> Mapper -> Domain Model -> Repository -> Service -> ViewModel -> View
```

## Date Handling

- Use `JSONDecoder.tv()` for decoding Supabase responses.
- DayKey format is `yyyy-MM-dd` in the habit’s timezone (not device timezone).

## Regenerating DTOs

```bash
supabase gen types --lang=swift --project-id YOUR_PROJECT_ID > \
    TunnelVision/Core/Data/DTOs/SupabaseTypes.swift
```

## Adding a New Entity (Checklist)
1. Add domain model in `Core/Domain/Models`.
2. Add protocol in `Core/Domain/Interfaces`.
3. Add mapper in `Core/Data/Mappers`.
4. Add repository in `Core/Data/Repositories`.
5. Register in `RepositoryRegistry`.

## Related Docs
- `agents.md` — project-wide conventions for AI agents
- `Docs/Architecture.md` — architectural guardrails
- `Docs/DatabaseTables.md` — tables referenced in code
