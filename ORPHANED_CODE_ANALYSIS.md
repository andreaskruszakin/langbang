# Orphaned Code Analysis

After removing the Feed feature, the following code is now orphaned (defined but not used).

## Summary

| Category | Files/Items | Action |
|----------|-------------|--------|
| Model Files | 7 files | Can be deleted |
| SupabaseManager Models | 5 types | Can be removed |
| SocialRepository Methods | ~20 methods | Can be removed |
| DataCache | Most methods | File can be simplified or deleted |
| ProfileUIModels | `UserPost` struct | Can be removed |

---

## 1. Orphaned Model Files (`Core/Data/Models/`)

These files define types that are no longer referenced anywhere:

| File | Reason |
|------|--------|
| `PostRow.swift` | Only referenced in SocialRepository (orphaned methods) |
| `PostVisionRow.swift` | No references |
| `BoostRows.swift` | Only referenced in SocialRepository (orphaned methods) |
| `CommentRow.swift` | Only referenced in SocialRepository (orphaned methods) |
| `CommentWithProfileRow.swift` | Only referenced in SocialRepository (orphaned methods) |
| `VisionCaptureRow.swift` | No references |
| `VisionFeedRows.swift` | No references |

---

## 2. Orphaned Models in `SupabaseManager+Models.swift`

These types inside `SupabaseManager` are no longer used:

```swift
// ORPHANED - Remove these:
struct PostModel          // Used only in orphaned DataCache, ProfileUIModels
struct LikeModel          // No references
struct CommentModel       // No references
struct PostLikeInfo       // No references
struct PostCommentInfo    // No references

// KEEP - Still used by Friends feature:
struct FriendRequest
struct UserSearchResult
```

---

## 3. Orphaned Methods in `SocialRepository.swift`

The following methods are defined but never called:

### Comment Methods (Lines 14-91)
- `insertComment(postId:userId:text:visionCaptureId:)`
- `fetchComments(postId:visionCaptureId:beforeCreatedAtISO:limit:)`
- `countComments(postId:visionCaptureId:)`
- `deleteComment(commentId:userId:)`

### Post Methods (Lines 93-214)
- `fetchPost(id:)`
- `fetchPosts(userId:captureId:)`
- `fetchPosts(visionId:userId:userIds:startAt:endAt:limit:offset:)`
- `insertPost(userId:visionId:backURL:frontURL:expiresAt:visionCaptureId:)`
- `deletePost(postId:)`
- `updatePostCaptureId(postId:captureId:)`
- `fetchVisionPostsLite(userId:startAt:endAt:)`
- `getPostImageURL(path:)`
- `deletePostImage(path:)`
- `uploadPostImage(path:data:contentType:cacheControl:)`

### Like Methods (Lines 218-330)
- `createLike(postId:userId:)`
- `deleteLike(postId:userId:)`
- `checkLikeExists(postId:visionCaptureId:userId:)`
- `insertLike(postId:userId:visionCaptureId:)`
- `deleteLike(postId:visionCaptureId:userId:)`
- `fetchLikeInfo(postId:visionCaptureId:userId:)`
- `fetchLikes(postId:limit:)`
- `fetchLikesByCaptures(captureIds:)`
- `fetchLikesByPosts(postIds:)`
- `fetchRecentLikes(ownerId:since:)`
- `fetchPostLikers(postId:visionCaptureId:limit:)`

### Activity Methods (Lines 332-371)
- `fetchRecentComments(ownerId:since:)`
- `fetchRecentBoosts(ownerId:since:)`

### Boost Methods (Lines 497-525)
- `tapBoost(visionId:targetUserId:boosterId:)`
- `fetchBoosts(targetUserId:dayKey:habitIds:)`
- `fetchBoostsByUsers(userIds:dayKey:)`

---

## 4. DataCache (`Core/Utils/DataCache.swift`)

Almost all methods in this file are orphaned:

### Orphaned Cache Methods
- `getCachedFriendsPosts()` / `cacheFriendsPosts(_:)`
- `getCachedTodaysPosts(for:)` / `cacheTodaysPosts(_:for:)`
- `getCachedUserVisions()` / `cacheUserVisions(_:)`
- Various commented-out fetch methods

### Status
The file is instantiated in `TunnelVisionApp.swift` but none of its methods are called.

**Recommendation**: Delete the entire `DataCache.swift` file and remove the reference in `TunnelVisionApp.swift`.

---

## 5. ProfileUIModels (`Features/Profile/Domain/ProfileUIModels.swift`)

### Orphaned
- `UserPost` struct (lines 10-29) - not used anywhere
- `PostType` enum (lines 5-8) - only used by `UserPost`

### Keep
- `Vision` struct (lines 32-93) - check if still used

---

## 6. SocialRepositoryProtocol

The protocol in `Core/Domain/Interfaces/SocialRepositoryProtocol.swift` likely has orphaned method signatures matching the orphaned implementations.

---

## Recommended Cleanup Order

1. **Delete orphaned model files** (7 files)
2. **Clean SupabaseManager+Models.swift** (remove 5 types)
3. **Clean SocialRepository.swift** (remove ~20 methods)
4. **Clean SocialRepositoryProtocol.swift** (remove matching signatures)
5. **Delete DataCache.swift** + remove from TunnelVisionApp.swift
6. **Clean ProfileUIModels.swift** (remove UserPost, PostType)
7. **Build and verify**

---

## Files to Delete

```
TunnelVision/Core/Data/Models/PostRow.swift
TunnelVision/Core/Data/Models/PostVisionRow.swift
TunnelVision/Core/Data/Models/BoostRows.swift
TunnelVision/Core/Data/Models/CommentRow.swift
TunnelVision/Core/Data/Models/CommentWithProfileRow.swift
TunnelVision/Core/Data/Models/VisionCaptureRow.swift
TunnelVision/Core/Data/Models/VisionFeedRows.swift
TunnelVision/Core/Utils/DataCache.swift
```

---

*Generated: 2026-01-14*
