# TunnelVision Architecture: Layered Clean Architecture (Production Grade)

This document defines the strict boundaries for code placement. Adherence is mandatory to ensure modularity, prevent circular dependencies, and enable isolated testing.

---

## 🏗️ Layer Overview & Dependency Flow

We follow a strict **Unidirectional Dependency Graph**. Inner layers generally do not know about outer layers.

**The Flow of Control:** `App` (Root) → `Presentation` (UI) → `Domain` (Logic) ← `Data` (Impl)
**The Flow of Dependencies:**
1.  **App** imports `Presentation`, `Domain`, `Data`, `Core`. (The Assembler)
2.  **Presentation** imports `Domain`, `DesignSystem`. (The Consumer)
3.  **Data** imports `Domain`, `Core`. (The Provider)
4.  **Domain** imports **NOTHING**. (The Truth)
5.  **Core** imports **NOTHING**. (The Infra)

---

## 🧬 1. Domain Layer (The "Brain")
**Purpose:** Pure Business Logic and Interfaces.
- **Rule:** **Pure Swift.** No `SwiftUI`, no `CoreData`, no `Supabase` imports.
- **Contents:**
  - **Models:** Pure Structs (e.g., `Habit`, `UserProfile`).
  - **Interfaces (Protocols):** Defines *what* can be done.
      - *Mocks:* Every Protocol here requires a corresponding Mock in `Data` (for Tests) or `App/Mocks` (for Previews).
  - **Shared Interfaces:** `AnalyticsServiceProtocol`, `HapticServiceProtocol`.
  - **Use Cases (Optional):** Encapsulated logic for complex actions.
- **Why:** This allows us to swap the Database or Network stack without touching the Business Logic.

## 💾 2. Data Layer (The "Plumbing")
**Purpose:** Implementation of the Domain Interfaces.
- **Rule:** **Hidden from UI.** The View/ViewModel never imports this layer. Only the `App` layer sees it.
- **Contents:**
  - **Repositories:** `HabitRepository` (conforms to `HabitRepositoryProtocol`).
  - **DTOs:** JSON-matching structs (e.g., `HabitNetworkResponse`).
  - **Mappers:** Code to convert DTOs → Domain Models.
  - **System Wrappers:** `HapticService` (imports `UIKit`), `ContactsService` (imports `Contacts`).
  - **Parsers:** `NotificationParser` (Imports `UserNotifications`, returns Domain Model).
- **Why:** Isolates the "dirty work" of parsing JSON, managing DB contexts, and interacting with Apple Frameworks.

## 📱 3. Presentation Layer (Features)
**Purpose:** User Interface and State Management.
- **Rule:** **Dependency Injection (Factory Init).**
    - ViewModels must be injected via the View's `init`.
    - **Pattern:** `init(factory: AppContainer) { _vm = StateObject(wrappedValue: factory.makeVM()) }`
- **Contents:**
    - **Features/[Context]/Views:** SwiftUI Views.
    - **Features/[Context]/ViewModels:** Classes conforming to `ObservableObject` and `@MainActor`.
- **Constraint:** A ViewModel holds a reference to a **Protocol** (e.g., `let repo: HabitRepositoryProtocol`), never a concrete class.

### The "Hybrid Model" Strategy (Crucial)
To balance Performance vs. Safety, we use two different models based on context:

1.  **READING (The View):** Use **SwiftData Entities** (`@Query`).
    - *Why?* Performance and Reactivity. No need to map 1,000 items.
2.  **WRITING/LOGIC (The Service):** Use **Domain Models** (Pure Structs).
    - *Why?* Thread Safety (`Sendable`). Entities cannot safely cross actor boundaries.
3.  **THE BRIDGE:**
    - When a View calls a Service, it must map the Entity to Domain: `service.save(entity.toDomain())`.

## 🛠️ 4. Core Layer (Infrastructure)
**Purpose:** Generic, App-Agnostic Tools.
- **Rule:** **No Business Logic & No Hardcoded Config.**
- **Contents:**
  - `DatabaseContainer` (The generic SwiftData/CoreData stack).
  - `NetworkClient` (Generic URLSession wrapper).
  - `ConfigProtocols` (e.g., `NetworkConfigProtocol` that requires a URL).
  - `Logger`, `DateHelper`.
- **Why:** Core must be portable. It defines *what config it needs*, but doesn't define the values.

## 🎨 5. DesignSystem
**Purpose:** Visual Language.
- **Rule:** **Dumb UI.** No Logic.
- **Contents:** Colors, Fonts, Atomic Components (`PrimaryButton`).

---

## 🚀 6. App Layer (The Composition Root)
**Purpose:** Wiring Everything Together.
- **Rule:** **The Only Factory.**
- **Responsibilities:**
  1.  **Dependency Assembly:** Initialize `Core` (Singletons), `Data` (Repositories), and `Presentation` (ViewModels).
  2.  **App Lifecycle:** Delegate events (Push, Deep Link) to `Data Parsers`, then route via `Domain`.
      - *Example:* `App` receives Push -> calls `NotificationParser` (Data) -> gets `.friendRequest` -> calls `Router`.
  3.  **Config Implementation:** Define `LiveConfig: NetworkConfigProtocol` (reading Info.plist) and inject into Core.
  4.  **Mock Injection:** Provide `MockContainer` for SwiftUI Previews.
- **Mechanism:** `AppContainer` (Factory Pattern).

---

## ⚖️ Decision Matrix: "Where does this go?"

| Scenario | Destination | Why? |
| :--- | :--- | :--- |
| **The Protocol `HabitRepositoryProtocol`.** | `Domain/Habit/Interfaces` | It defines the contract. |
| **The concrete class `HabitRepository`.** | `Data/Habit` | It implements the contract. |
| **A struct `Habit` (Pure Swift).** | `Domain/Habit/Models` | It is the business entity. |
| **A struct `HabitDTO` (Codable).** | `Data/Habit/Models` | It is the API representation. |
| **The `HomeViewModel`.** | `Presentation/Home` | It manages UI state. |
| **Logic to "Calculate Streak".** | `Domain/Habit/Logic` | Pure business math. |
| **"Create Habit" Database Call.** | `Data/Habit/Repository` | Implementation details. |
| **Accessing `CNContactStore`.** | `Data/Shared/ContactsService` | System Frameworks are Data Sources. |
| **Parsing a Push Notification Payload.** | `Data/Lifecycle/NotificationParser` | Parsing raw JSON/Dict is a Data concern. |
| **The Supabase URL String.** | `App/Config/LiveConfig.swift` | App-specific configuration. |
| **The `NetworkConfigProtocol`.** | `Core/Network/Config.swift` | The generic requirement. |

---

## 📖 Implementation Guide

### 1. Directory Structure

```text
TunnelVision/
├── App/
│   ├── CompositionRoot/       # The Factory (AppContainer)
│   ├── Navigation/            # The Router
│   ├── Lifecycle/             # AppDelegate / SceneDelegate Delegates
│   └── Config/                # LiveConfig, DebugConfig
├── Domain/                    # INTERFACES & MODELS
│   ├── Habit/
│   │   ├── Models/
│   │   └── Interfaces/        # Protocols
│   └── User/
├── Data/                      # IMPLEMENTATIONS ( & System Wrappers)
│   ├── Habit/
│   │   ├── Repositories/      # The real code
│   │   └── DTOs/
│   ├── Lifecycle/             # Parsers (NotificationParser)
│   └── User/
├── Presentation/              # FEATURES (UI)
│   ├── Home/
│   └── Settings/
├── Core/                      # INFRASTRUCTURE
│   ├── Network/ (Defines Config Protocol)
│   └── Utils/ 
└── DesignSystem/
```

### 2. Dependency Injection Pattern

**BAD (God Object / Service Locator):**
```swift
class HomeViewModel {
    func save() {
        AppDependencies.shared.habitService.save() // ❌ Hidden dependency
    }
}
```

**GOOD (Constructor Injection):**
```swift
class HomeViewModel {
    let saveHabit: SaveHabitUseCaseProtocol // ✅ Explicit dependency

    init(saveHabit: SaveHabitUseCaseProtocol) {
        self.saveHabit = saveHabit
    }
}
```

### 3. The Composition Root (Factory)

The `AppContainer` is **NOT** a global variable used by Views. It is a **Factory** used by the Router/Entry Point to build screens.

```swift
class AppContainer {
    // 1. Core Engines (Injected with App Config)
    let config = LiveConfig() // From App Layer
    let network = NetworkClient(config: config) // Into Core Layer
    let db = DatabaseContainer()
    
    // 2. Factory
    func makeHomeViewModel() -> HomeViewModel {
        let repo = HabitRepository(db: db, network: network)
        return HomeViewModel(repository: repo)
    }
}
```

### 4. Scalability Strategy (AppContainer Evolution)

We intentionally start simple and evolve as complexity grows.

1.  **Phase 1: Stick to `AppContainer` (Current Strategy)**
    *   **Logic:** A single `AppContainer` class handles all factory methods.
    *   **Why?** It is the safest, most explicit, and easiest to debug approach. For a small team or solo developer, "Merge Conflicts" are not a major blocker.
    *   **Action:** Keep adding `make...()` methods to `AppContainer.swift`.

2.  **Phase 2: Upgrade to "Module Factory" Pattern**
    *   **Trigger:** When `AppContainer.swift` exceeds ~1,000 lines OR when you find yourself scrolling excessively to find a specific factory method.
    *   **Transition:** This is a **Refactor**, not a Rewrite.
        *   Create `HabitFactory`, `UserFactory`, etc.
        *   Cut-and-paste the relevant methods from `AppContainer` into these smaller factories.
        *   `AppContainer` then simply holds instances of these sub-factories.

3.  **Phase 3: State Synchronization (Risk Mitigation)**
    *   **Trigger:** When you notice Feature A updates data, but Feature B shows stale data.
    *   **Strategy:** "Reactive Repositories."
    *   **Action:** Update Repository Interfaces to return `AsyncStream<T>` or `AnyPublisher<T>` instead of static `T`. This ensures all features listen to a "Single Source of Truth" without needing a global event bus.

---

## 🚦 Information Flow Rules

These rules govern how data moves between layers.

### Rule 1: The "Mapping Boundary"
*   **Data Layer** is the **exclusive** location for mapping `DTO` (Network) or `Entity` (DB) to `Domain Model`.
*   **Clarification:** This includes mapping System Types (e.g., `CNContact`) to Domain Models. System Frameworks are considered "External Data".

### Rule 2: The "Protocol Handshake"
*   Layers must communicate via **Interfaces**, never concrete classes.
*   **Requirement:** ViewModels hold `let repo: HabitRepositoryProtocol`.
*   **Why:** Enables substituting real implementations with Mocks for testing.

### Rule 3: Error Translation
*   **Data Layer:** Catches Low-Level Errors (e.g., `SocketTimeout`) -> Maps to `DomainError` (`.networkFailure`).
*   **Presentation Layer:** Catches `DomainError` -> Maps to `User Message` ("Please check your connection").
*   **Why:** The UI layer should not possess knowledge of HTTP status codes or SQL error IDs.

---

## 🧩 Edge Cases & Solutions

### Case 1: "The Heavy Transformer" (Performance)
*   **Problem:** Mapping 5,000 DB entities to Domain Models freezes the UI.
*   **Solution:** **Background Mapping.** The Repository must perform mapping in a `Task.detached` context and yield results via `AsyncStream`.

### Case 2: "Optimistic Updates" (UX)
*   **Problem:** Waiting for Server/DB confirmation feels laggy.
*   **Solution:** **UI-Side State Injection.** The ViewModel immediately updates local state (`isLiked = true`) before calling the Domain. If the Domain call fails, the ViewModel reverts the state and shows an error.

### Case 3: "Cross-Domain Dependency"
*   **Problem:** Completing a `Habit` needs to update `User` XP.
*   **Solution:** **Domain Service Orchestrator.** Do not coordinate this in the ViewModel. Create a `LevelingService` in `Domain` that imports both `HabitRepositoryProtocol` and `UserRepositoryProtocol` to handle the multi-step transaction.

---

## 🛠️ 6. Cross-Cutting Concerns & System Integration

This section defines where to place "Utils", System APIs, and Engines.

### A. The "Utils" & "Constants" Categorization
We do not dump everything into a global `Utils` folder. Use Context:

| Type | Location | Example | Import Rules |
| :--- | :--- | :--- | :--- |
| **Generic Helpers** | `Core/Utils` | `Date+Ext.swift`, `Logger.swift` | `Foundation` only. |
| **Domain Logic** | `Domain/[Concept]/Logic` | `StreakCalculator.swift` | `Foundation` + Domain Models. |
| **Business Constants** | `Domain/[Concept]/Constants` | `static let maxHabits = 5` | Pure Swift. |
| **UI Helpers** | `DesignSystem/Utils` | `Color+Hex.swift` | `SwiftUI`, `UIKit`. |

### B. System APIs (The "Data Wrapper" Pattern)
**Problem:** Domain Logic needs Haptics, Permissions, or Keychain, but cannot import `UIKit` or `Security`.
**Solution:** Treat System Frameworks as "External Data Providers".

1.  **Domain:** Defines the Interface (`protocol HapticServiceProtocol`).
2.  **Data:** Implements it using the System Framework (`class HapticService: HapticServiceProtocol` imports `UIKit`).
3.  **Presentation:** Uses the Interface.

*Result:* The Domain remains Pure Swift, but the app has full system access.

### C. Engines vs. Services
We distinguish between "Infrastructure" and "Business Logic".

*   **Engines (Core/Engines):** Heavy, low-level machinery (e.g., `AudioEngine`, `MetalRenderer`). They have no idea what a "Habit" is.
*   **Services (Domain/Services):** Business orchestrators (e.g., `ScoringService`). They use Engines to achieve a business goal.

### D. Enforcement Checklist (How to spot violations)
1.  **The "Import Check":**
    *   `Domain` file importing `SwiftUI`? ❌ **REJECT.**
    *   `Domain` file importing `CoreData`? ❌ **REJECT.**
    *   `Core` file importing `Domain`? ❌ **REJECT.**
2.  **The "Init Check":**
    *   `ViewModel` calling `HapticService()` directly? ❌ **REJECT.** (Must inject `HapticServiceProtocol`).
3.  **The "DTO Check":**
        *   `Domain Service` returning a struct with `CodingKeys`? ⚠️ **WARNING.** (Leaking API implementation details).
    
    ---
    
    ## ⚡️ 7. Concurrency & Testing Standards (Swift 6)
    
    ### A. Concurrency Rules
    To ensure thread safety and Swift 6 compliance:
    
    1.  **Domain Models:** Must be `Sendable` (Use `struct`, not `class`).
    2.  **ViewModels:** Must be annotated with `@MainActor`.
    3.  **Repositories/Services:** Should generally be `actors` or internally manage their own queues.
    4.  **The Handover:**
        *   `Data` -> `Domain` -> `Presentation`: Data passed up must be `Sendable`.
        *   `Presentation` -> `Domain`: Calls should be `await`ed.
    
    ### B. Testing Strategy
    We mirror the source structure in the Test Target.
    
    *   **TunnelVisionTests/**
        *   `Domain/` (Unit Tests for Use Cases/Logic). *Fastest.*
        *   `Data/` (Integration Tests with Mocks).
        *   `Presentation/` (Snapshot Tests or ViewModel Logic tests).
    
    ### C. The "Mapping Direction" Rule (Crucial)
    *   **Location:** Mappers live in **Data Layer**.
    *   **Why?** `Domain` cannot see `Data`. `Data` sees `Domain`.
    *   **Implementation:**
        *   *Correct:* `Data/Habit/Mappers/HabitMapper.swift`
        *   *Incorrect:* `Domain/Habit/Models/Habit+Init.swift` (Cannot import DTOs here).
    