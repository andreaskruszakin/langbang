# Habit Feature

This feature follows a layered layout with a single data flow. Keep new code aligned to these rules to make navigation and ownership clear.

## Structure
- Views: SwiftUI views and feature components.
- State: ViewModels and UI state.
- Domain: feature models and business logic.
- Application: use-case services and orchestration.
- Data: feed/query services.
- Shared: UI components and preview data.

## Dependency flow
Views -> State -> Application -> Domain -> Core

## Rules
- Views and ViewModels do not call repositories directly.
- Repository access lives in Application or Data services via HabitServices.
- Shared models belong in Domain/Models (or Shared/Models if UI-only).

## Notes
- Some folders still use legacy names (ViewModel, Components) in subfeatures.
- New code should follow the State/Views/Domain pattern.
