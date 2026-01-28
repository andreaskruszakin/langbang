# Supabase Module

Ownership and boundaries for TunnelVision's Supabase integration.

## Structure
- `SupabaseConfig.swift`: URL/key resolution (Info.plist/env).
- `SupabaseClientProvider.swift`: owns `SupabaseClient`.
- `RepositoryRegistry.swift`: wires repository implementations.
- `AppDependencies.swift`: composition root for app‑wide access.

## Usage

Inject repositories and services via `AppDependencies`:

```swift
let deps = AppDependencies()
let habits = try await deps.repositoryRegistry.habitRepository.fetchHabits(for: userId)
```

## Conventions
- Use `JSONDecoder.tv()` for Supabase decoding.
- Keep Supabase table/column names unchanged.
- Prefer repository protocols from `Core/Domain/Interfaces`.
