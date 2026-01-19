# Feature Template

## Suggested Structure
- Domain
  - Models
  - Interfaces
- Data
  - Repositories
  - Network services
- Application
  - Services
  - State
  - Composition
- UI
  - Views
  - ViewModels

## Checklist
- Define feature protocols in Domain.
- Keep repositories in Core/Data.
- Services own business logic, no service-to-service calls.
- UI uses services via DI.
- Add unit tests for services.
