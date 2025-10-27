# Supabase Module

Ownership and boundaries for TunnelVision's Supabase integration.

## Structure

- `SupabaseConfig.swift`: URL/key resolution from Info.plist/env.
- `SupabaseManager.swift`: Initializes `SupabaseClient`, exposes services, and holds auth/profile state used by UI.
- `Protocols/`:
  - `SupabaseService.swift`: Base initializer pattern for services.
- `Services/`:
  - `AuthService.swift`: Apple/email auth, reset password, sign out.
  - `ProfileService.swift`: Fetch/update profile, username/display name, avatar upload + URL update.
  - `HabitService.swift`: List/read/create/update habits (public.habits).
  - `PostsService.swift`: Create/list/pin/delete posts and realtime likes.
  - `CommentsService.swift`: Add/list/count/delete comments + realtime.
  - `FriendsService.swift`: Search/users, requests, lists (typed decode).
- `Decoding/CommonDecoder.swift`: `JSONDecoder.tv()` with ISO‑8601 compatible parsing.
- `Errors/ServiceError.swift`: Shared service errors.

## Usage

Inject services from `SupabaseManager.shared`.

```swift
let manager = SupabaseManager.shared
Task {
    // Auth
    try await manager.authService.resetPassword(email: "user@example.com")

    // Profile
    if let uid = manager.currentUser?.id { _ = try await manager.profileService.fetchProfile(id: uid) }

    // Habits
    let habits = try await manager.habitsService.listHabits()
}
```

UI should observe `SupabaseManager` for high‑level auth/profile state. All network calls reside in services with `async/await`.

## Conventions

- Services ≤ 300 LOC; methods ≤ 40 LOC.
- Use `JSONDecoder.tv()` everywhere.
- No print debugging in services; surface errors via `throw`.
- Preserve table/column names and RLS policies.
