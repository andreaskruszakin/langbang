import Foundation
import SwiftUI

/// Post-related methods for SupabaseManager.
extension SupabaseManager {
    
    // MARK: - Post Creation
    
    /// Creates a post with images (completion handler variant).
//    func createPost(
//        backImage: UIImage,
//        frontImage: UIImage?,
//        habitId: UUID,
//        visionGroupId: UUID,
//        completion: @escaping (Bool, String?) -> Void
//    ) {
//        Task {
//            do {
//                try await createPost(backImage: backImage, frontImage: frontImage, habitId: habitId, visionGroupId: visionGroupId)
//                await MainActor.run { completion(true, nil) }
//            } catch {
//                await MainActor.run { completion(false, error.localizedDescription) }
//            }
//        }
//    }
    
    /// Creates a post with images (async variant).
//    func createPost(
//        backImage: UIImage,
//        frontImage: UIImage?,
//        habitId: UUID,
//        visionGroupId: UUID
//    ) async throws {
//        enum PostCreationError: LocalizedError {
//            case imageProcessingFailed
//            var errorDescription: String? { "Unable to process images for upload." }
//        }
//        
//        guard currentUser?.id != nil else { throw ServiceError.notAuthenticated }
//        
//        await MainActor.run { self.isLoading = true }
//        defer { Task { @MainActor in self.isLoading = false } }
//        
//        guard let backData = ImageCompression.prepareImageForUpload(backImage) else {
//            throw PostCreationError.imageProcessingFailed
//        }
//        
//        let frontData = frontImage.flatMap { ImageCompression.prepareImageForUpload($0) }
//        if frontImage != nil && frontData == nil {
//            throw PostCreationError.imageProcessingFailed
//        }
//        
//        do {
//            let dayKey = Date().tv_dayKey()
//            #if DEBUG
//            print("[SupabaseManager] createPost dayKey=\(dayKey)")
//            #endif
//            
//            let capture = try await visionCaptureService.ensureCaptureForCurrentUser(
//                visionGroupId: visionGroupId,
//                dayKey: dayKey
//            )
//            
//            try await postsService.createPost(
//                backImageData: backData,
//                frontImageData: frontData,
//                visionId: habitId,
//                visionCaptureId: capture.id
//            )
//        } catch {
//            await MainActor.run { self.error = error.localizedDescription }
//            throw error
//        }
//    }
    
    /// Optimized post creation with pre-compressed image data.
//    func createPostOptimized(
//        backImageData: Data,
//        frontImageData: Data?,
//        habitId: UUID,
//        visionGroupId: UUID
//    ) async throws {
//        guard currentUser?.id != nil else { throw ServiceError.notAuthenticated }
//        
//        let dayKey = Date().tv_dayKey()
//        let capture = try await visionCaptureService.ensureCaptureForCurrentUser(
//            visionGroupId: visionGroupId,
//            dayKey: dayKey
//        )
//        
//        try await postsService.createPost(
//            backImageData: backImageData,
//            frontImageData: frontImageData,
//            visionId: habitId,
//            visionCaptureId: capture.id
//        )
//        
//        #if DEBUG
//        print("[SupabaseManager] createPostOptimized completed")
//        #endif
//    }
//    
    // MARK: - Post Fetching
    
    /// Fetches posts for the home feed (friends + own posts).
    // func fetchFriendsPosts(completion: @escaping ([PostModel]?, String?) -> Void) {
    //     Task {
    //         do {
    //             let posts = try await postsService.fetchFriendsPosts()
    //             completion(posts, nil)
    //         } catch {
    //             completion(nil, error.localizedDescription)
    //         }
    //     }
    // }
    
    /// Fetches all posts (admin/debug only).
    // func fetchAllPosts(completion: @escaping ([PostModel]?, String?) -> Void) {
    //     Task {
    //         do {
    //             let posts = try await postsService.fetchAllPosts()
    //             completion(posts, nil)
    //         } catch {
    //             completion(nil, error.localizedDescription)
    //         }
    //     }
    // }
    
    /// Fetches today's posts for a specific vision.
    // func fetchTodaysPosts(for visionId: UUID, completion: @escaping ([PostModel]?, String?) -> Void) {
    //     guard let userId = currentUser?.id else {
    //         completion(nil, "User not authenticated")
    //         return
    //     }
    //     Task {
    //         do {
    //             let posts = try await postsService.fetchTodaysPosts(for: visionId, userId: userId)
    //             completion(posts, nil)
    //         } catch {
    //             completion(nil, error.localizedDescription)
    //         }
    //     }
    // }
    
    /// Fetches user's own posts.
    func fetchUserPosts(userId: UUID? = nil, completion: @escaping ([PostModel]?, String?) -> Void) {
        let target = userId ?? currentUser?.id
        guard let uid = target else {
            completion(nil, "User not authenticated")
            return
        }
        Task {
            do {
                let posts = try await postsService.fetchUserPosts(userId: uid)
                completion(posts, nil)
            } catch {
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Post Deletion
    
    /// Deletes a post.
    func deletePost(_ post: PostModel, completion: @escaping (Bool, String?) -> Void) {
        Task { @MainActor in
            do {
                try await postsService.deletePost(post: post)
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Like System
    
    /// Likes a post.
    func likePost(postId: UUID, completion: @escaping (Bool, String?) -> Void) {
        Task {
            do {
                try await postsService.likePost(postId: postId)
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Unlikes a post.
    func unlikePost(postId: UUID, completion: @escaping (Bool, String?) -> Void) {
        Task {
            do {
                try await postsService.unlikePost(postId: postId)
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Fetches like info for a post.
    func fetchPostLikeInfo(postId: UUID, completion: @escaping (PostLikeInfo?, String?) -> Void) {
        guard let uid = currentUser?.id else {
            completion(nil, "User not authenticated")
            return
        }
        Task {
            do {
                let info = try await postsService.fetchLikeInfo(postId: postId, userId: uid)
                completion(info, nil)
            } catch {
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Fetches users who liked a post.
    func fetchPostLikers(postId: UUID, limit: Int = 30, completion: @escaping ([UserSearchResult]?, String?) -> Void) {
        Task { @MainActor in
            do {
                let users = try await postsService.fetchPostLikers(postId: postId, limit: limit)
                completion(users, nil)
            } catch {
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Realtime: Likes
    
    /// Starts listening to like changes for a post.
    func startLikesStream(postId: UUID, onChange: @escaping () -> Void) {
        postsService.startLikesStream(postId: postId, onChange: onChange)
    }
    
    /// Stops listening to like changes.
    func stopLikesStream() {
        postsService.stopLikesStream()
    }
}
