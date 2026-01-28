# PR Checklist

Use this checklist before merging any change.

- [ ] No service-to-service calls across features
- [ ] Repositories are used only in services
- [ ] Mutations use partial update APIs (no full model update)
- [ ] Caching lives in repositories only; features do not add persistent caches
- [ ] Write operations invalidate related cache tags
- [ ] Realtime additions are justified and documented
- [ ] No new .shared usage in feature code
- [ ] AppDependencies used only as composition root
- [ ] Auth logic stays in Core/Auth or Features/Auth
- [ ] Shared logic moved to Core (not duplicated in features)
- [ ] Views are render-only; logic lives in `@MainActor @Observable` view models
- [ ] UI atoms promoted to DesignSystem when reused
- [ ] New services include unit tests where feasible
- [ ] Observability hooks added for cache/query-heavy paths
- [ ] Previews/tests use mocks or preview dependencies
- [ ] Dead code removed after refactors
