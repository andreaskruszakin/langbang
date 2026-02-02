import Foundation
import UIKit

// MARK: - AvatarImageLoader
// TODO: Move to Data/User/AvatarImageLoader.swift

final class AvatarImageLoader {
    public init() {}

    func loadImage(transformedURL: String, originalURL: String?, cache: any ImageCaching, forceRefresh: Bool = false) async -> UIImage? {
        if forceRefresh {
            cache.removeImage(for: transformedURL)
            if let originalURL { cache.removeImage(for: originalURL) }
        }

        if let cached = cache.getImage(for: transformedURL) {
            return cached
        }

        return await withCheckedContinuation { continuation in
            cache.downloadAndCache(url: transformedURL, offlineFallback: false) { image in
                if let image {
                    continuation.resume(returning: image)
                } else if let originalURL {
                    cache.downloadAndCache(url: originalURL, offlineFallback: false) { fallbackImage in
                        continuation.resume(returning: fallbackImage)
                    }
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}

// MARK: - SupabaseImageURL
// TODO: Move to Data/Infrastructure/Supabase/SupabaseImageURL.swift

enum SupabaseImageURL {
    static func transformed(_ original: String, width: Int, height: Int? = nil, quality: Int = 60, resize: String = "contain", format: String? = nil, dpr: Int? = nil) -> String {
        guard let url = URL(string: original), var comps = URLComponents(url: url, resolvingAgainstBaseURL: false), comps.path.contains("/storage/v1/") else { return original }

        let renderPrefix = "/storage/v1/render/image/public/"
        let objectPrefix = "/storage/v1/object/public/"

        if !comps.path.hasPrefix(renderPrefix) {
            guard let range = comps.path.range(of: objectPrefix) else { return original }
            comps.path = renderPrefix + comps.path[range.upperBound...]
        }

        var items = [URLQueryItem(name: "width", value: String(width)), URLQueryItem(name: "quality", value: String(quality)), URLQueryItem(name: "resize", value: resize), URLQueryItem(name: "height", value: String(height ?? width))]
        if let format, !format.isEmpty { items.append(URLQueryItem(name: "format", value: format)) }
        if let dpr = dpr, dpr > 1 { items.append(URLQueryItem(name: "dpr", value: String(dpr))) }
        comps.queryItems = items
        return comps.string ?? original
    }

    static func avatar(_ original: String, size: AvatarSize, scale: CGFloat = UIScreen.main.scale) -> String {
        let dimension = Int(size.rawValue) * Int(max(ceil(scale), 1))
        return transformed(original, width: dimension, height: dimension, quality: 85, resize: "cover")
    }

    static func fallbackObjectURL(from renderURL: String) -> String? {
        guard var comps = URLComponents(string: renderURL) else { return nil }
        let renderPrefix = "/storage/v1/render/image/public/"
        guard comps.path.hasPrefix(renderPrefix) else { return nil }
        comps.path = "/storage/v1/object/public/" + comps.path.dropFirst(renderPrefix.count)
        comps.queryItems = nil
        return comps.string
    }
}