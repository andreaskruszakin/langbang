# Core Data: Infrastructure Layer

This directory centralizes all database-related operations and raw storage mappings. It is the "Engine Room" of the application.

## Sub-directories

### 1. `Repositories/`
- **Purpose:** Concrete implementations of data fetching and mutation logic.
- **Role:** These classes interface directly with the `SupabaseClient`. They are responsible for executing queries and handling raw backend responses.
- **Standard:** Every Repository should ideally conform to a Protocol defined in the corresponding Feature's `Domain` layer (or `Core/Domain`) to support dependency injection and mocking.

### 2. `Entities/`
- **Purpose:** Raw database models (DB Rows).
- **Role:** `Codable` structs that map 1:1 to Supabase tables (e.g., `DBHabit`, `DBPost`).
- **Constraint:** These should **never** be used directly in the `Views` layer. They are strictly for the `Data` and `State` (Mapping) layers.

---

*Note: Data from these repositories is mapped into clean **Domain Entities** before being consumed by the rest of the application.*
