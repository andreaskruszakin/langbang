# Habit Feature Structure

The Habit feature follows a layered structure:

- Domain: models and domain types.
- Data: repositories, feed/query services.
- Application: state, services, mutation, composition.
- UI: views and view models.

## Rules
- UI never calls repositories directly.
- Mutations go through HabitMutationService.
- Edit flows load via HabitDraftService.
- Any shared logic goes to Core, not other feature services.
