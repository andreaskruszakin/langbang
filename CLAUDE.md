# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run Commands

```bash
# Build the main app
xcodebuild build -scheme TunnelVision

# Run all tests
xcodebuild test -scheme TunnelVision

# Build for release
xcodebuild build -scheme TunnelVision -configuration Release
```

**Targets**: TunnelVision (main app), TunnelVisionMonitor (DeviceActivityMonitor extension), TunnelVisionShield (ShieldConfiguration extension), TunnelVisionTests, TunnelVisionUITests

## Architecture Overview

TunnelVision is a SwiftUI iOS 18+ habit tracking app using **Feature-Sliced Design** with MVVM + PMR (Presentation-Model-Repository) patterns.

### Project Structure

```
TunnelVision/
├── App/                    # Root app, MainTab navigation, documentation
├── Core/                   # Shared infrastructure
│   ├── Supabase/          # Backend integration (SupabaseManager, services)
│   ├── Data/              # Repository layer (interfaces, DB entities)
│   ├── Domain/            # Shared business entities
│   └── Managers/          # Global managers (Auth, Notifications)
├── Features/              # Feature modules
│   ├── Habit/             # Complex habit system (track/timer/schedule types)
│   ├── Vision/            # Vision picker & grouping
│   ├── Feed/              # Home feed, posts, camera, comments
│   ├── Social/            # Friends, leaderboard
│   └── ...                # Auth, Profile, Settings, etc.
└── DesignSystem/          # Design components
```

### Feature Layer Structure (mandatory for each feature)

Every feature under `Features/` follows this 3-layer pattern:

1. **`Views/`** - Pure SwiftUI components, no business logic
2. **`State/`** - `@MainActor` ViewModels with `@Published` properties
3. **`Domain/`** - Shadow Entities (pure Swift structs), services, business rules

**Dependency flow**: Views → State (ViewModels) → Domain (Services) → Core/Data

### Key Patterns

- **Shadow Entities**: Pure Swift structs consumed by UI (e.g., `HabitInstance`, `HabitDayBundle`), mapped from DB rows
- **DB Entities**: `Codable` structs in `Core/Data/Entities/` mapping 1:1 to Supabase tables—never used directly in Views
- **Service Protocols**: Protocol-based dependency injection for testability (e.g., `HabitQueryServiceType`)
- **Cache-first rendering**: `HabitCacheService` provides instant load with eventual Supabase consistency
- **Optimistic UI**: Mutations update UI immediately, rollback on error
- **OfflineMutationQueue**: Actor-backed, disk-persisted, exponential backoff (5 retries), auto-flush via NWPathMonitor

### Habit System

Three habit types with different progress semantics:
- **Track**: Count-based (reps, glasses of water). Progress = `done/total`
- **Timer**: Duration-based focus. Progress = elapsed/total seconds with countdown
- **Schedule**: Time window occupancy (e.g., 8-9 AM workout). Progress = window remaining

**DayKey**: Always uses habit's timezone (`yyyy-MM-dd`), not device timezone.

**App Blocking**: Schedule/timer habits linked to Visions can block apps via Screen Time API. Components: `HabitBlockingService`, `AppBlockingManager`, `ScheduleBlockingManager`, `TunnelVisionMonitor` extension.

### Supabase Integration

- Single source: `SupabaseManager.shared` vends all services
- Realtime: Use `RealtimeHub.registry.makeSubscription()`, never call `client.realtimeV2.channel` directly
- Decoding: Always use `JSONDecoder.tv()` for date handling
- Services ≤ 300 LOC; methods ≤ 40 LOC

### Recurrence Formatting

`RecurrenceLabelFormatter` rules: Daily (7 days), Weekdays (1-5), Weekends (6-7), "Every Tue" (single), "Every Tue, Thu" (≤3), "N×/week" (4-6), "Custom" (empty).

Days use ISO standard: 1=Monday...7=Sunday. Week calculations use Monday as first day.

## Testing

Test files in `/TunnelVisionTests/`. Key test patterns:
- `@testable import TunnelVision`
- Mock services injected into ViewModels
- `@MainActor` annotation for UI tests

## Feature Documentation

Detailed specs live in `/TunnelVision/App/Documentation/features/`. Follow `FEATURE_TEMPLATE.md` when documenting new features.
