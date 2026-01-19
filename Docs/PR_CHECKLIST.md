# PR Checklist

Use this checklist before merging any change.

- [ ] No service-to-service calls across features
- [ ] Repositories are used only in services
- [ ] Mutations use partial update APIs (no full model update)
- [ ] Caching lives in repositories only; features do not add caches
- [ ] Write operations invalidate related cache tags
- [ ] No new .shared usage in feature code
- [ ] AppDependencies used only as composition root
- [ ] Auth logic stays in Core/Auth or Features/Auth
- [ ] Shared logic moved to Core (not duplicated in features)
- [ ] No global dependency containers; app delegate receives dependencies directly
- [ ] UI atoms promoted to DesignSystem when reused
- [ ] Previews/tests use mocks or preview dependencies
- [ ] Dead code removed after refactors
