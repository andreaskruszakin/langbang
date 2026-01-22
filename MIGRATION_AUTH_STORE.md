# Migration Plan: AuthStore Refactor

This document tracks the progress of decoupling authentication state from `SupabaseManager` into a lightweight `AuthStore`.

## Status Overview
- [x] **Phase 1: Foundation**
- [x] **Phase 2: Integration**
- [x] **Phase 3: Refactoring Producers**
- [x] **Phase 4: Consumer Migration**
- [x] **Phase 5: Actor Isolation & Hardening**
- [x] **Phase 6: Advanced Refactor (COMPLETE)**
- [x] **Phase 7: Ownership Handover (Decoupling)**
- [x] **Phase 8: Sub-Manager Isolation**
- [x] **Phase 9: Final Cleanup (The Burn)**
- [x] **Phase 10: Dependency Hardening (Isolation Fixes)**
- [x] **Phase 11: Final Isolation Hardening**
- [x] **Phase 14: Coordination Layer Hardening**

---

## The "Bridge & Burn" Strategy
- **Status**: COMPLETE. The bridge has been removed.
- **Result**: `SupabaseManager` is now a stateless worker class. `AuthStore` is the independent source of truth.

---

## Detailed Execution Steps (COMPLETED)

### Phase 10: Dependency Hardening (Isolation Fixes)
*Goal: Resolve Swift 6 isolation errors by removing "singleton-reaching" default parameters.*

- [x] **10.1 Refactor Service Initializers**
    - **Action:** Removed `= SupabaseManager.shared...` default values from `init` in `HabitService`, `HabitServices`, `HabitFeedMappingService`, `HabitOccurrencesService`, `BoostsService`, `FriendsService`, `ProfileService`, `VisionCaptureService`, `VisionGroupsService`, etc.
- [x] **10.2 Update SupabaseManager Factory**
    - **Action:** Explicitly pass repositories in `SupabaseManager`'s lazy initializers.
- [x] **10.3 ViewModel Dependency Updates**
    - **Action:** Ensure ViewModels (like `HabitsViewModel`, `AuthViewModel`, `SettingsViewModel`, `ProfileViewModel`, `PublicProfileViewModel`) provide necessary repositories when creating services or internalize singleton resolution in their bodies.

---

## Phase 11: Final Isolation Hardening
*Goal: Resolve remaining Swift 6 errors by moving singleton access into init bodies.*

- [x] **11.1 Remove Static Defaults**
    - **Action:** Removed `= .shared` and `= SupabaseManager.shared...` from all initializer signatures.
- [x] **11.2 Internalize Singleton Resolution**
    - **Action:** Moved the `.shared` or `repositoryRegistry` access into the `init` body where `@MainActor` context is inherited.
    - **Isolation Note:** Adopted `@MainActor` for all coordination services (`HabitService`, `AnalyticsService`, etc.) to ensure initializers inherit the correct context and internal caches (static/instance) are thread-safe.
- [x] **11.3 Fix Remaining Mutation Logic**
    - **Action:** Added `await` to `AuthStore.shared` calls where necessary (already implemented in `HabitOccurrenceMutationService`).

---

## Phase 14: Coordination Layer Hardening
*Goal: Resolve remaining Swift 6 isolation errors in AuthFlowManager and LoginStreakService.*

- [x] **14.1 Isolate `AuthFlowManager`**
    - **Action:** Mark `AuthFlowManager` as `@MainActor`.
- [x] **14.2 Isolate `LoginStreakService`**
    - **Action:** Mark `LoginStreakService` as `@MainActor`.
    - **Action:** Removed "magic" default parameters reaching into singletons.
- [x] **14.3 Resolve Singleton Initialization Trap**
    - **Action:** Fixed static `shared` initializers that access isolated managers synchronously by moving access into the `init` body.

---

## Refactoring Log (Summary of Recent Changes)
| File Path | Progress | Notes |
| :--- | :--- | :--- |
| `TunnelVision/Features/Feed/Shared/Domain/BoostsService.swift` | [x] 100% | Marked @MainActor, removed default params, internalized singleton resolution. |
| `TunnelVision/Features/Profile/Domain/AnalyticsService.swift` | [x] 100% | Marked @MainActor, internalized singleton resolution in private init. |
| `TunnelVision/Features/Profile/State/PublicProfileViewModel.swift` | [x] 100% | Refactored designated and convenience inits with explicit assignments. |
| `TunnelVision/Features/Social/Friend/Domain/FriendsService.swift` | [x] 100% | Marked @MainActor, internalized singleton resolution. |
| `TunnelVision/Features/Social/Leaderboard/Domain/LeaderboardSupabaseService.swift` | [x] 100% | Marked @MainActor, internalized singleton resolution. |
| `TunnelVision/Features/Habit/Dashboard/State/HabitsViewModel.swift` | [x] 100% | Fixed initialization order and internalized singleton resolution. |
| `TunnelVision/Core/Supabase/Managers/AuthSessionManager.swift` | [x] 100% | Fixed static property isolation for Swift 6. |
| `TunnelVision/Features/Profile/Domain/ProfileService.swift` | [x] 100% | Marked @MainActor, internalized singleton resolution. |
| `TunnelVision/Features/Profile/State/ProfileViewModel.swift` | [x] 100% | Internalized singleton resolution. |
| `TunnelVision/Features/Vision/Domain/VisionCaptureService.swift` | [x] 100% | Marked @MainActor, internalized singleton resolution. |
| `TunnelVision/Features/Vision/Domain/VisionGroupsService.swift` | [x] 100% | Marked @MainActor, internalized singleton resolution. |
| `TunnelVision/Features/Settings/State/SettingsViewModel.swift` | [x] 100% | Internalized singleton resolution. |
| `TunnelVision/Features/Auth/Domain/LoginStreakService.swift` | [x] 100% | Fixed singleton initialization trap. |
| `TunnelVision/Features/Auth/State/AuthFlowManager.swift` | [x] 100% | Fixed singleton initialization trap. |
| `TunnelVision/Features/Auth/State/AuthViewModel.swift` | [x] 100% | Internalized singleton resolution with explicit assignments. |
| `TunnelVision/Core/Utils/DataCache.swift` | [x] 100% | Marked @MainActor and internalized singleton resolution. |
| `TunnelVision/Features/Habit/Shared/Domain/HabitBlockConfigService.swift` | [x] 100% | Internalized singleton resolution. |
| `TunnelVision/Features/Habit/Shared/Domain/HabitSupportServices.swift` | [x] 100% | Marked HabitRealtimeService, HabitCacheService, HabitStatsService as @MainActor. |
| `TunnelVision/Core/Supabase/Realtime/RealtimeHub.swift` | [x] 100% | Marked @MainActor, internalized singleton resolution for diagnostics. |
| `TunnelVision/Features/Echo/State/EchoMirrorViewModel.swift` | [x] 100% | Internalized singleton resolution with explicit assignments. |
| `TunnelVision/Features/Vision/Domain/VisionService.swift` | [x] 100% | Fixed singleton trap and internalized resolution. |
| `TunnelVision/Features/Feed/Comment/Domain/CommentsService.swift` | [x] 100% | Marked @MainActor, internalized singleton resolution for realtimeRegistry. |
| `TunnelVision/Features/Feed/Shared/Domain/VisionFeedService.swift` | [x] 100% | Marked @MainActor to allow calling isolated initializers. |
| `TunnelVision/Features/Habit/Shared/Domain/HabitService.swift` | [x] 100% | Marked @MainActor, injected VisionGroupsService with explicit assignment. |
| `TunnelVision/Features/Habit/Shared/Domain/HabitServices.swift` | [x] 100% | Marked all adapter services as @MainActor. |
| `TunnelVision/Features/Habit/Shared/Domain/HabitFeedQueryService.swift` | [x] 100% | Marked @MainActor. |
| `TunnelVision/Features/Habit/Shared/Domain/HabitScheduleAutoStartService.swift` | [x] 100% | Marked @MainActor. |
| `TunnelVision/Features/Habit/Shared/Domain/HabitFeedMappingService.swift` | [x] 100% | Marked @MainActor. |
| `TunnelVision/Features/Profile/Domain/ProfileService.swift` | [x] 100% | Marked @MainActor, internalized singleton resolution. |
| `TunnelVision/Core/Auth/AuthStore.swift` | [x] 100% | Fixed nonisolated access to session and invalid map call. |
| `TunnelVision/Features/Habit/Dashboard/State/HabitCreationViewModel.swift` | [x] 100% | Internalized commandService resolution with explicit assignments. |

---

## Notes & Remarks
- **Thread Safety:** All coordination services are now `@MainActor` to prevent data races on internal caches and simplify UI integration.
- **Explicit Assignments:** Replaced nil-coalescing (`??`) singleton reaching with explicit `if-let` assignments in initializers to satisfy Swift 6 `@autoclosure` isolation rules.
- **Reference Tracking:** Removed all "singleton-reaching" default parameters from signatures.