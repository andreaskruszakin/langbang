import Foundation
import UIKit

/// Centralized loader for avatar images with retries, connectivity waiting, and graceful fallback.
final class AvatarImageLoader {
    static let shared = AvatarImageLoader()

    private let session: URLSession
    private let cacheNamespace = "avatar_v2::"
    private let loggerPrefix = "🖼️ AvatarLoader"

    private init() {
        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        config.multipathServiceType = .handover
        session = URLSession(configuration: config)
    }

    /// Loads an avatar image from the rendered CDN URL, falling back to the original Storage URL on failure.
    /// - Parameters:
    ///   - transformedURL: CDN render URL (square, resize=cover).
    ///   - originalURL: Original `/storage/v1/object/public/...` URL used as fallback when render fails.
    ///   - forceRefresh: Skips cached bitmap when true.
    ///   - completion: Called on the main actor.
    func loadImage(transformedURL: String, originalURL: String?, forceRefresh: Bool = false, completion: @escaping (UIImage?) -> Void) {
        let cacheKey = cacheKey(for: transformedURL)

        if !forceRefresh, let cached = ImageCache.shared.getImage(for: cacheKey) {
            completion(cached)
            return
        }

        Task.detached(priority: .utility) { [weak self] in
            guard let self else { return }
            let image = await self.fetchImage(transformedURL: transformedURL, originalURL: originalURL)
            if let image {
                ImageCache.shared.setImage(image, for: cacheKey)
            }
            await MainActor.run {
                completion(image)
            }
        }
    }

    private func fetchImage(transformedURL: String, originalURL: String?) async -> UIImage? {
        let fallbackURL = originalURL ?? SupabaseImageURL.fallbackObjectURL(from: transformedURL)

        if let image = await downloadImage(from: transformedURL, label: "render") {
            return image
        }

        if let fallbackURL {
            if let image = await downloadImage(from: fallbackURL, label: "fallback") {
                return image
            }
        }

        // Final retry on the render URL in case fallback failed for transient reasons.
        return await downloadImage(from: transformedURL, label: "retry")
    }

    private func downloadImage(from urlString: String, label: String) async -> UIImage? {
        guard let url = URL(string: urlString) else { return nil }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData

        do {
            let (data, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse {
                log("host=\(url.host ?? "-") status=\(http.statusCode) label=\(label)")
                guard (200...299).contains(http.statusCode) else { return nil }
            }
            guard let image = UIImage(data: data) else {
                log("host=\(url.host ?? "-") label=\(label) warning=invalid-data")
                return nil
            }
            return image
        } catch {
            log("host=\(url.host ?? "-") label=\(label) error=\(error.localizedDescription)")
            return nil
        }
    }

    private func cacheKey(for url: String) -> String { cacheNamespace + url }

    private func log(_ message: String) {
        #if DEBUG
        print("\(loggerPrefix) \(message)")
        #endif
    }
}


