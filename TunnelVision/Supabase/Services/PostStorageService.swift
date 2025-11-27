import Foundation
import Supabase

struct UploadedPostImages {
    let backURL: URL
    let frontURL: URL?
}

/// Handles uploading post media to Supabase Storage.
final class PostStorageService {
    private let client: SupabaseClient
    private let cacheControl = "public, max-age=604800, s-maxage=604800, immutable"

    init(client: SupabaseClient) {
        self.client = client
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
                    _ = try await self.client.storage.from("posts").upload(
                        backFileName,
                        data: backImageData,
                        options: .init(cacheControl: self.cacheControl, contentType: "image/jpeg", upsert: true)
                    )
                }
                group.addTask {
                    _ = try await self.client.storage.from("posts").upload(
                        frontFileName,
                        data: frontImageData,
                        options: .init(cacheControl: self.cacheControl, contentType: "image/jpeg", upsert: true)
                    )
                }
                // Wait for both uploads to complete
                try await group.waitForAll()
            }
            
            let backURL = try client.storage.from("posts").getPublicURL(path: backFileName)
            let frontURL = try client.storage.from("posts").getPublicURL(path: frontFileName)
            
            return UploadedPostImages(backURL: backURL, frontURL: frontURL)
        } else {
            // Only back image
            _ = try await client.storage.from("posts").upload(
                backFileName,
                data: backImageData,
                options: .init(cacheControl: cacheControl, contentType: "image/jpeg", upsert: true)
            )
            
            let backURL = try client.storage.from("posts").getPublicURL(path: backFileName)
            return UploadedPostImages(backURL: backURL, frontURL: nil)
        }
    }
}

