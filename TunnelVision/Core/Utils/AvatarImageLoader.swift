import Foundation
import UIKit

/// Centralized loader for avatar images using ImageCache with fallback support.
final class AvatarImageLoader {
    static let shared = AvatarImageLoader()

    private init() {}

    /// Loads an avatar image from the rendered CDN URL, falling back to the original Storage URL on failure.
    /// - Parameters:
    ///   - transformedURL: CDN render URL (square, resize=cover).
    ///   - originalURL: Original `/storage/v1/object/public/...` URL used as fallback when render fails.
    ///   - forceRefresh: Skips cached bitmap when true.
    /// - Returns: The resolved avatar image, if any.
    func loadImage(transformedURL: String, originalURL: String?, forceRefresh: Bool = false) async -> UIImage? {
        if forceRefresh {
            ImageCache.shared.removeImage(for: transformedURL)
            if let originalURL { ImageCache.shared.removeImage(for: originalURL) }
        }

        if let cached = ImageCache.shared.getImage(for: transformedURL) {
            return cached
        }

        return await withCheckedContinuation { continuation in
            ImageCache.shared.downloadAndCache(url: transformedURL) { image in
                if let image {
                    continuation.resume(returning: image)
                } else if let originalURL {
                    // Try fallback to original URL if render fails
                    ImageCache.shared.downloadAndCache(url: originalURL) { fallbackImage in
                        continuation.resume(returning: fallbackImage)
                    }
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}