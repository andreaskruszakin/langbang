# Supabase Module

Ownership and boundaries for TunnelVision's Supabase integration.

## Structure

- `SupabaseConfig.swift`: URL/key resolution from Info.plist/env.
- `SupabaseClientProvider.swift`: Owns `SupabaseClient` + realtime hub (core infrastructure).
- `AppDependencies.swift`: Composition root that wires repositories + services for the app.
- `Managers/`:
  - `AuthSessionManager.swift`: Auth bootstrap, listener wiring, Apple/email sign in/out flows.
  - `ProfileManager.swift`: Profile fetch/update + avatar caching.
  - `RealtimeHub.swift`: Shared realtime client + diagnostics/registry façade.
- `Protocols/`:
  - `SupabaseService.swift`: Base initializer pattern for services.
- `Services/`:
  - `AuthService.swift`: Apple/email auth, reset password, sign out.
  - `ProfileService.swift`: Fetch/update profile, username/display name, avatar upload + URL update.
  - `HabitDraftService.swift`: Load/cached drafts for editing (public.habits + child tables).
  - `HabitMutationService.swift`: Create/update/delete habits and child rows.
  - `PostsService.swift`: Create/list/pin/delete posts (delegates storage + likes to helpers).
  - `PostStorageService.swift`: Upload post media to Supabase Storage.
  - `LikesRealtimeService.swift`: Shared realtime wrapper for likes subscriptions.
  - `CommentsService.swift`: Add/list/count/delete comments + realtime.
  - `FriendsService.swift`: Search/users, requests, lists (typed decode).
- `Decoding/CommonDecoder.swift`: `JSONDecoder.tv()` with ISO‑8601 compatible parsing.
- `Errors/ServiceError.swift`: Shared service errors.

## Usage

Inject services from `AppDependencies` (composition root).

```swift
let deps = AppDependencies()
Task {
    // Auth
    try await deps.authService.resetPassword(email: "user@example.com")

    // Profile
    guard let userId = deps.authStore.currentUser?.id else { return }

    _ = try await deps.profileService.fetchProfile(id: userId)

    // Habits
    let services = HabitServices.live(deps: deps)
    let (bundle, _) = try await services.queryService.loadDayWithProgress(date: Date())
    let habits = bundle.now + bundle.upcoming + bundle.completed + bundle.skipped
}
```

UI should observe `AuthStore` for high‑level auth/profile state. All network calls reside in services with `async/await`.

## Realtime

- Request channels via `RealtimeHub.registry.makeSubscription(...)` (or use the wrappers in `HabitsViewModel`, `CommentsService`, or `LikesRealtimeService`). Do **not** call `client.realtimeV2.channel` directly.
- Always hold the returned `RealtimeSubscription` for the lifetime of the screen and call `cancel(reason:)` when tearing down.
- Use the debug logs (`📡 Realtime …`) from `RealtimeDiagnostics` to confirm every subscribe has a matching unsubscribe.
- Document each schema/table/filter combo in `Docs/RealtimeChecklist.md` when introducing new flows so we can track egress impact.

## Conventions

- Services ≤ 300 LOC; methods ≤ 40 LOC.
- Use `JSONDecoder.tv()` everywhere.
- No print debugging in services; surface errors via `throw`.
- Preserve table/column names and RLS policies.
