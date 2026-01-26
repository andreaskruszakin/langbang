# Features Directory: Architectural Standards

All business domains in TunnelVision are organized using a **Feature-Sliced Design** pattern. This structure ensures high encapsulation, clear domain boundaries, and high scalability for production-grade development.

## Standard Feature Structure

Every folder within `Features/` must use a **singular name** (e.g., `Habit` instead of `Habits`) and contain the following sub-directories:

### 1. `Views/` (Presentation Layer)
- **Purpose:** Pure UI definition. No business logic or networking.
- **Contents:** 
    - SwiftUI `View` files.
    - Feature-specific `Components` (Cards, Rows, Buttons).
    - View-specific `Modifiers` and `Styles`.
    - Sheets and Navigational wrappers.

### 2. `State/` (State Management)
- **Purpose:** Bridges the Views and Domain layers. Manages UI state, user intent, and mappers.
- **Contents:**
    - `@MainActor` `ViewModel` classes.
    - Feature-scoped `Coordinators` or `FlowManagers`.
    - Input validation and Shadow Mapping logic (converting DB Rows to Domain Entities).

### 3. `Domain/` (Business Logic & Feature Entities)
- **Purpose:** The core data definitions and business rules unique to this feature.
- **Contents:**
    - **Shadow Entities:** Pure Swift structs that the UI/State layers consume.
    - **Data Operations:** Feature-specific Services or temporary Repository logic (eventually moving to `Core/Data`).
    - Business logic functions and local DTOs.

---

## Sub-Features & Nested Modules

Large domains (like `Social` or `Feed`) are partitioned into functional sub-features (e.g., `Social/Leaderboard`). 

- **Leaf Encapsulation:** Every sub-feature is an independent module following the same 3-layer pattern (`Views`, `State`, `Domain`).
- **Namespace Folders:** Parent folders (like `Social/`) act as namespaces and may contain a `Shared/` directory for entities used by multiple sub-features.

## Dependency Guidelines

To prevent circular dependencies and maintain a clean graph, follow the **Unidirectional Flow**:

1.  **Views** observe **State** (ViewModels).
2.  **State** interacts with **Domain** (Business Rules) or **Core Repositories**.
3.  **Domain** should have **zero dependencies** on the presentation layers.

## Adding a New Feature

When creating a new feature (e.g., `Achievement`):
1. Create the root folder: `Features/Achievement`.
2. Scaffolding the 3 layers: `Views`, `State`, `Domain`.
3. Define the Shadow Entity in `Domain/Achievement.swift`.
4. Create the `@Observable` state in `State/AchievementViewModel.swift`.
5. Render the data in `Views/AchievementView.swift`.

---

*Note: Global infrastructure (Centralized Repositories and Shared Entities) resides in `Core/Data` and `Core/Domain` respectively.*
