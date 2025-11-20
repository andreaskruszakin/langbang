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

        try await client.storage.from("posts").upload(
            backFileName,
            data: backImageData,
            options: .init(cacheControl: cacheControl, contentType: "image/jpeg", upsert: true)
        )

        var frontURL: URL?
        if let frontImageData {
            try await client.storage.from("posts").upload(
                frontFileName,
                data: frontImageData,
                options: .init(cacheControl: cacheControl, contentType: "image/jpeg", upsert: true)
            )
            frontURL = try client.storage.from("posts").getPublicURL(path: frontFileName)
        }

        let backURL = try client.storage.from("posts").getPublicURL(path: backFileName)

        return UploadedPostImages(backURL: backURL, frontURL: frontURL)
    }
}

