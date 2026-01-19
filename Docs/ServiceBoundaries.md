# Service Boundaries

Services are feature-scoped leaf nodes.

## Rules
- Services do not depend on other feature services.
- Shared logic moves to Core utilities or mappers.
- Avoid pass-through wrappers; services should own logic.
- Repositories are used only inside services.
