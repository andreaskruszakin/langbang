# Feed Feature Removal - Complete Summary

> **Date**: January 14, 2026  
> **Author**: AI-assisted cleanup with human oversight

---

## 1. Why Feed Was Removed

### Business Decision
The Feed (Home Feed) feature was a social posting/photo-sharing feature that was **deprioritized** in favor of focusing on the core habit tracking functionality. The feature was:
- **Not actively used** by the current user base
- **Adding complexity** without delivering core value
- **Tightly coupled** to other features, creating maintenance burden

### Technical Drivers
- Feed code was responsible for ~30% of `SupabaseManager` service complexity
- Multiple orphaned services (`CommentsService`, `PostsService`, `LikesService`, `BoostsService`)
- Camera integration was a standalone module not used elsewhere
- Social feed models (`VisionFeedEntry`, `HabitPanel`) were bleeding into Profile feature

---

## 2. What Was Deleted

### Files Moved to `.TunnelVision/` (Archived, 52 Swift files)

```
.TunnelVision/Features/Feed/
├── Post/
│   ├── PostCreation/
│   │   ├── Camera/ (7 files: CameraViewModel, CameraSession, CaptureView, etc.)
│   │   ├── PostCompletion/ (5 files)
│   │   └── PostDataManager.swift
│   └── Domain/PostStorageService.swift
├── Activity/
│   ├── State/ActivityViewModel.swift
│   └── Views/ (4 files: NotificationsView, ActivityRow, etc.)
├── Comment/
│   ├── State/CommentsViewModel.swift
│   ├── Views/ (6 files)
│   └── Domain/CommentsService.swift
├── Dashboard/
│   ├── State/HomeViewModel.swift
│   └── Views/ (8 files: GreetingCardView, VisionPostRow, etc.)
├── Shared/Domain/
│   ├── VisionFeedModels.swift
│   ├── VisionFeedService.swift
│   ├── PostsService.swift
│   ├── LikesService.swift
│   ├── BoostsService.swift
│   └── LikesRealtimeService.swift
└── HomeView.swift
```

### Files Permanently Deleted

| File | Reason |
|------|--------|
| `CameraHost.swift` | UI integration for camera - orphaned |
| `CommentsSheetRoute.swift` | Comments routing - orphaned |
| `PostCard.swift` | Post display component - orphaned |
| `PostsGrid.swift` | Posts grid layout - orphaned |
| `VisionAppPickerSheet.swift` | Vision-level blocking (replaced by habit-level) |
| `VisionGroupBlockRow.swift` | Vision blocking model - orphaned |
| `DataCache.swift` | Global cache - unused |
| `ProfileUIModels.swift` | UserPost, Vision structs - orphaned |
| `PostRow.swift` | DB model - orphaned |
| `PostVisionRow.swift` | DB model - orphaned |
| `BoostRows.swift` | DB model - orphaned |
| `CommentRow.swift` | DB model - orphaned |
| `CommentWithProfileRow.swift` | DB model - orphaned |
| `VisionFeedRows.swift` | Feed models - orphaned |
| `SupabaseManager+Posts.swift` | Posts extension - orphaned |

### Code Removed from Existing Files

| File | Lines Removed | What |
|------|---------------|------|
| `SupabaseManager.swift` | ~20 | `commentsService`, `postsService`, `visionFeedService` lazy properties |
| `SupabaseManager+Social.swift` | ~50 | All comment-related methods |
| `SupabaseManager+Models.swift` | ~30 | `PostModel`, `LikeModel`, `CommentModel`, `PostLikeInfo`, `PostCommentInfo` |
| `SupabaseModels.swift` | ~40 | `DBPost`, `DBComment`, `DBLike`, `DBBoost` |
| `MainTabView.swift` | ~15 | `HomeViewModel`, camera overlay, post handlers |
| `TabScaffold.swift` | ~10 | `homeViewModel` parameter, HomeView tab |
| `ProfileViewModel.swift` | ~100 | `posts`, `makeEntry()`, `fetchUserPostsAsync()`, `deletePost()` |
| `SocialRepository.swift` | ~440 | All post/comment/like/boost/activity methods |
| `SocialRepositoryProtocol.swift` | ~77 | Matching protocol signatures |
| `VisionScreenTimeManager.swift` | ~50 | `VisionBlockPayload`, legacy encode/decode |
| `VisionService.swift` | ~20 | `replaceBlocks()`, `fetchBlocks()` methods |
| `VisionPickerViewModel.swift` | ~4 | Block-related protocol methods |
| `VisionRepositoryProtocol.swift` | ~4 | `replaceVisionGroupBlocks`, `fetchVisionGroupBlocks` |
| `VisionRepositories.swift` | ~40 | Block implementations, `VisionGroupBlockInsert` |

**Estimated total**: ~900 lines of code removed from active codebase

---

## 3. What Was Preserved

### Features Kept Active

| Feature | Status | Notes |
|---------|--------|-------|
| **Habits** | ✅ Active | Core feature - track/timer/schedule |
| **Visions** | ✅ Active | Group habits by vision/goal |
| **Friends** | ✅ Active | Friend requests, friends list |
| **Leaderboard** | ✅ Active | Competition with friends |
| **Profile** | ✅ Active | User profile, settings |
| **App Blocking** | ✅ Active | Per-habit blocking (Screen Time API) |

### Services Preserved

```swift
// SupabaseManager.swift - KEPT:
lazy var friendsService: FriendsService
lazy var habitsService: HabitsService  
lazy var habitsCrudService: HabitsCrudService
lazy var habitsFeedService: HabitsFeedService
lazy var visionGroupsService: VisionGroupsService
lazy var visionCaptureService: VisionCaptureService
lazy var profileService: ProfileService
lazy var leaderboardService: LeaderboardSupabaseService
```

### Models Preserved

```swift
// SupabaseModels.swift - KEPT:
DBUserProfile, DBHabit, DBHabitRecurrence, DBHabitRecurrenceDay
DBHabitReminder, DBHabitSchedule, DBHabitTimer, DBHabitTrackGoal
HabitOccurrenceRow, DBHabitProgress, DBFriend, FriendshipRow
DBVisionCapture, DBVisionGroup

// SupabaseManager+Models.swift - KEPT:
FriendRequest, UserSearchResult
```

---

## 4. Before/After Architecture

### Before: Tightly Coupled

```
┌─────────────────────────────────────────────────────────┐
│                    SupabaseManager                       │
├─────────────────────────────────────────────────────────┤
│ • habitsService          • commentsService ❌           │
│ • visionGroupsService    • postsService ❌              │
│ • friendsService         • likesService ❌              │
│ • profileService         • boostsService ❌             │
│ • leaderboardService     • visionFeedService ❌         │
└─────────────────────────────────────────────────────────┘
         ↓                           ↓
┌──────────────────┐        ┌──────────────────┐
│   Habits Feature │◄──────►│   Feed Feature   │
│   Profile Feature│◄──────►│   (VisionFeed    │
│   (Posts display)│        │    HabitPanel)   │
└──────────────────┘        └──────────────────┘
```

### After: Clean Separation

```
┌─────────────────────────────────────────────────────────┐
│                    SupabaseManager                       │
├─────────────────────────────────────────────────────────┤
│ • habitsService          • habitsFeedService            │
│ • habitsCrudService      • visionGroupsService          │
│ • friendsService         • visionCaptureService         │
│ • profileService         • leaderboardService           │
└─────────────────────────────────────────────────────────┘
         ↓
┌──────────────────┐   ┌──────────────────┐   ┌──────────────────┐
│   Habits Feature │   │   Social Feature │   │   Profile Feature│
│   (isolated)     │   │   (Friends only) │   │   (isolated)     │
└──────────────────┘   └──────────────────┘   └──────────────────┘
```

### App Blocking: Before vs After

```
BEFORE (Vision-level):
Vision → apps blocked → all habits under vision blocked

AFTER (Habit-level):
Habit → apps blocked → only that habit's timer/schedule blocks apps
```

---

## 5. Lessons Learned

### Architecture
1. **Feature coupling is expensive** - Profile displaying Feed data created hidden dependencies
2. **Shadow models matter** - Having UI models (`VisionFeedEntry`) separate from DB models is good, but they shouldn't cross feature boundaries
3. **Services should be scoped** - `SupabaseManager` became a God Object; services should live closer to features

### Process
1. **Move before delete** - Moving to `.TunnelVision/` preserved code for reference without breaking builds
2. **Analyze errors systematically** - Categorizing 23 errors into UI/Services/Models/Coupling revealed the real architecture issues
3. **Test after each phase** - Running `xcodebuild` after each cleanup phase caught regressions early
4. **Static analysis helps** - Periphery scan found additional orphaned code that manual review missed

### Technical Debt
1. **Vision-level blocking was legacy** - It existed but was never actually used; habit-level blocking replaced it
2. **Preview initializers broke** - `UserSearchResult.init(previewId:)` was dead code in previews
3. **DataCache was zombie code** - Instantiated in App but never used

---

## 6. Process Used

### Phase 1: Move (Preserve)
```bash
# Moved 52 Feed-related files to archive folder
mv TunnelVision/Features/Feed .TunnelVision/Features/Feed
```

### Phase 2: Analyze
- Ran `xcodebuild` → 23 build errors
- Created `FEED_REMOVAL_ANALYSIS.md` categorizing errors:
  - UI-only references (5 errors)
  - Shared services (3 errors)
  - Cross-feature models (3 errors)
  - Feature coupling (12 errors)

### Phase 3: Clean (Iterative)
1. **Delete UI integration** - `CameraHost.swift`, `CommentsSheetRoute.swift`
2. **Update navigation** - Remove HomeViewModel from `MainTabView`, `TabScaffold`
3. **Remove services** - Delete service lazy properties from `SupabaseManager`
4. **Clean models** - Remove `DBPost`, `DBComment`, `DBLike`, `DBBoost`
5. **Clean repositories** - Remove 440 lines from `SocialRepository`
6. **Remove vision blocking** - Delete legacy `VisionBlockPayload`, `VisionAppPickerSheet`

### Phase 4: Test
```bash
# After each phase:
xcodebuild build -scheme TunnelVision
```

### Phase 5: Scan for Orphans
```bash
# Periphery scan for unused code
periphery scan --project TunnelVision.xcodeproj --schemes TunnelVision

# Search for TODO/FIXME comments
grep -rn "TODO\|FIXME" TunnelVision/ --include="*.swift"

# Check git log for stale files
git log --since="6 months ago" --name-only -- "*.swift"
```

### Phase 6: Document
- Created `FEED_REMOVAL_ANALYSIS.md` (error breakdown)
- Created `ORPHANED_CODE_ANALYSIS.md` (dead code inventory)
- Created `FEED_REMOVAL_SUMMARY.md` (this document)

---

## 7. Dependencies Review

### Swift Packages (No Changes Needed)

| Package | Used By | Status |
|---------|---------|--------|
| `supabase-swift` | All features | ✅ Keep |
| `rive-ios` | Animations | ✅ Keep |
| `Superwall-iOS` | Monetization | ✅ Keep |

Feed feature did not have exclusive dependencies on any Swift packages.

### Database Tables (Schema Unchanged)

Feed-related tables remain in schema but are no longer queried:
- `posts` - No longer queried
- `comments` - No longer queried  
- `likes` - No longer queried
- `boosts` - No longer queried
- `vision_group_blocks` - No longer queried (replaced by `habit_blocks`)

Active tables:
- `habits`, `habit_occurrences`, `habit_progress`, `habit_blocks`
- `vision_groups`, `vision_captures`
- `friends`, `user_profiles`

---

## 8. Future Considerations

### If Feed Returns
1. Files are preserved in `.TunnelVision/Features/Feed/`
2. Database schema is unchanged
3. Would need to:
   - Move files back to `TunnelVision/Features/Feed/`
   - Re-add service lazy properties to `SupabaseManager`
   - Re-integrate `HomeView` into navigation

### Technical Debt Remaining
1. `vision_group_blocks` table exists but is unused (can be dropped in migration)
2. Some TODO comments remain in Social features
3. Echo feature also archived in `.TunnelVision/` - similar removal possible

---

## 9. Verification Checklist

- [x] Build succeeds: `xcodebuild build -scheme TunnelVision`
- [x] No Feed imports in active code
- [x] No orphaned services in `SupabaseManager`
- [x] No Feed models in `SupabaseModels.swift`
- [x] App blocking works per-habit (not per-vision)
- [x] Friends feature still functional
- [x] Profile feature still functional (without posts)
- [x] Habits feature fully operational

---

*This document serves as the definitive record of the Feed feature removal.*
