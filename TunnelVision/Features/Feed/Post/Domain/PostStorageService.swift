import Foundation
import Supabase

struct UploadedPostImages {
    let backURL: URL
    let frontURL: URL?
}

/// Handles uploading post media to Supabase Storage.
final class PostStorageService {
    private let socialRepository: SocialRepositoryProtocol
    private let cacheControl = "public, max-age=604800, s-maxage=604800, immutable"

    init(socialRepository: SocialRepositoryProtocol) {
        self.socialRepository = socialRepository
    }

    func uploadImages(backImageData: Data, frontImageData: Data?, userId: UUID, postId: String) async throws -> UploadedPostImages {
        let userFolder = userId.uuidString.lowercased()
        let backFileName = "\(userFolder)/posts/\(postId)_back.jpg"
        let frontFileName = "\(userFolder)/posts/\(postId)_front.jpg"

        // Upload images in parallel for faster submission
        if let frontImageData {
            // Both images - upload in parallel using TaskGroup
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask {
                    try await self.socialRepository.uploadPostImage(
                        path: backFileName,
                        data: backImageData,
                        contentType: "image/jpeg",
                        cacheControl: self.cacheControl
                    )
                }
                group.addTask {
                    try await self.socialRepository.uploadPostImage(
                        path: frontFileName,
                        data: frontImageData,
                        contentType: "image/jpeg",
                        cacheControl: self.cacheControl
                    )
                }
                // Wait for both uploads to complete
                try await group.waitForAll()
            }
            
            let backURL = try self.socialRepository.getPostImageURL(path: backFileName)
            let frontURL = try self.socialRepository.getPostImageURL(path: frontFileName)
            
            return UploadedPostImages(backURL: backURL, frontURL: frontURL)
        } else {
            // Only back image
            try await self.socialRepository.uploadPostImage(
                path: backFileName,
                data: backImageData,
                contentType: "image/jpeg",
                cacheControl: cacheControl
            )
            
            let backURL = try self.socialRepository.getPostImageURL(path: backFileName)
            return UploadedPostImages(backURL: backURL, frontURL: nil)
        }
    }
}

