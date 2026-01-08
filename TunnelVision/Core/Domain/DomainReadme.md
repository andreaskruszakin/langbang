# Core Domain: The Business Heart

This directory contains the universal business entities and rules that are shared across multiple features. 

## Sub-directories

### 1. `Entities/`
- **Purpose:** Shadow Entities (Pure Swift Structs).
- **Role:** These are the clean, refined versions of database objects (e.g., `Habit`, `UserProfile`, `Post`). They are decoupled from the database schema and optimized for UI consumption.
- **Benefits:** If the backend schema changes, only the mapper in the `Data` layer needs to be updated. The rest of the app remains stable.

---

*Note: Feature-specific entities that are not used globally should reside in their respective `Features/[Name]/Domain` folders.*
