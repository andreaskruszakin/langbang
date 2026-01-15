# Feed Feature Removal - Error Analysis

## Summary
Moving the Feed feature to `.TunnelVision/Features/Feed/` caused **23 build errors**. This analysis categorizes each error and provides recommended fixes.

---

## 1. UI-Only References (Safe to Remove) ✅

These are view/navigation code that directly referenced Feed views. **Safe to delete or stub out.**

| File | Error | Type Needed | Fix |
|------|-------|-------------|-----|
| `CameraHost.swift` | Cannot find 'CameraViewModel' | `CameraViewModel` | Delete `CameraHost.swift` entirely |
| `CameraHost.swift` | Cannot find 'CameraCaptureView' | `CameraCaptureView` | Delete `CameraHost.swift` entirely |
| `CameraHost.swift` | Cannot find 'PostCompletionViewModel' | `PostCompletionViewModel` | Delete `CameraHost.swift` entirely |
| `TabScaffold.swift` | Cannot find 'HomeViewModel' | `HomeViewModel` | Remove `homeViewModel` parameter |
| `MainTabView.swift` | Cannot find 'HomeViewModel' | `HomeViewModel` | Remove `makeHomeViewModel()` and usages |

**Files to delete:**
- `TunnelVision/App/RootViews/MainTab/CameraHost.swift`

**Files to modify:**
- `TunnelVision/App/RootViews/MainTab/TabScaffold.swift` — Remove `homeViewModel` parameter
- `TunnelVision/App/RootViews/MainTabView.swift` — Remove camera/home references

---

## 2. Shared Services/Protocols (Should NOT Have Been Moved) ⚠️

These services are used by `SupabaseManager` and other parts of the app. **Must be restored or kept.**

| File | Error | Type Needed | Used By |
|------|-------|-------------|---------|
| `SupabaseManager.swift` | Cannot find 'CommentsService' | `CommentsService` | `SupabaseManager.commentsService` |
| `SupabaseManager.swift` | Cannot find 'PostsService' | `PostsService` | `SupabaseManager.postsService` |
| `SupabaseManager.swift` | Cannot find 'VisionFeedServiceProtocol' | `VisionFeedServiceProtocol` | `SupabaseManager.visionFeedService` |

**Decision needed:**
- **Option A:** Move these services back to active codebase (if social features might return)
- **Option B:** Remove the lazy properties from `SupabaseManager.swift` entirely (if social is permanently dead)

**Services to evaluate:**
- `CommentsService.swift` — Used for post comments
- `PostsService.swift` — Used for creating/fetching posts
- `VisionFeedService.swift` — Used for vision feed aggregation
- `LikesService.swift` — Used for post likes
- `BoostsService.swift` — Used for boosting friends

---

## 3. Data Models Used Across Features (Need Decision) 🤔

These types were moved but are referenced by other features.

| File | Error | Type Needed | Referenced In |
|------|-------|-------------|---------------|
| `ProfileViewModel.swift` | Cannot find 'VisionFeedEntry' | `VisionFeedEntry` | Profile feature |
| `ProfileViewModel.swift` | Cannot find 'HabitPanel' | `HabitPanel` | Profile feature |
| `CommentsSheetRoute.swift` | Cannot find 'VisionFeedEntry' | `VisionFeedEntry` | Profile routing |

**Source:** `.TunnelVision/Features/Feed/Shared/Domain/VisionFeedModels.swift`

**Options:**
1. **Move models to Core:** If `VisionFeedEntry` and `HabitPanel` are needed, move to `Core/Domain/Models/`
2. **Remove from Profile:** If Profile doesn't actually use these (dead code), remove the references
3. **Stub types:** Create minimal stubs if types are needed but functionality isn't

---

## 4. Feature Coupling (Bad Architecture Revealed) 🏗️

These errors reveal tight coupling between features that violates Feature-Sliced Design.

### A. Profile → Feed Coupling

```
ProfileViewModel.swift uses:
  - VisionFeedEntry (Feed model)
  - HabitPanel (Feed model)
  
CommentsSheetRoute.swift uses:
  - VisionFeedEntry (Feed model)
```

**Root cause:** Profile feature displays Feed data (posts, panels) instead of having its own models.

### B. Preview-Only Errors (Not Related to Feed Move)

| File | Error | Issue |
|------|-------|-------|
| `FriendsListRow.swift` | Extra arguments / missing parameters | Preview using non-existent initializer |
| `RequestCell.swift` | Extra arguments / missing parameters | Preview using non-existent initializer |

**These were pre-existing issues** — the `UserSearchResult.init(previewId:...)` doesn't exist.

---

## Recommended Fix Order

### Step 1: Delete Camera Integration (UI-only)
```bash
# Delete CameraHost entirely
rm TunnelVision/App/RootViews/MainTab/CameraHost.swift
```

### Step 2: Update MainTabView & TabScaffold
Remove all references to:
- `HomeViewModel`
- `CameraHost`
- `CameraController`
- `homePostCreatedHandler`
- `makeHomeViewModel()`

### Step 3: Decide on Services
**If removing social permanently:**
```swift
// In SupabaseManager.swift, delete:
lazy var commentsService: CommentsService = { ... }()
lazy var postsService: PostsService = { ... }()
lazy var visionFeedService: VisionFeedServiceProtocol = { ... }()
```

**If keeping social (disabled):**
Move services back to active code but keep them unused.

### Step 4: Fix Profile Feature
Either:
- Move `VisionFeedEntry` and `HabitPanel` to `Core/Domain/Models/`
- Or remove the Profile code that uses them (if it's dead)

### Step 5: Fix Preview Errors (Unrelated)
Fix `FriendsListRow` and `RequestCell` previews to use valid initializers.

---

## Files Summary

| Category | Count | Action |
|----------|-------|--------|
| UI to delete | 1 | `CameraHost.swift` |
| UI to modify | 2 | `MainTabView.swift`, `TabScaffold.swift` |
| Services to decide | 5 | CommentsService, PostsService, VisionFeedService, LikesService, BoostsService |
| Models to relocate | 2 | VisionFeedEntry, HabitPanel |
| Pre-existing bugs | 2 | FriendsListRow, RequestCell previews |
