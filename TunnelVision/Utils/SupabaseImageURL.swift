import Foundation
import UIKit

/// Utilities to generate transformed (resized/compressed) Supabase Storage image URLs via the render endpoint
enum SupabaseImageURL {
    /// Builds a CDN-rendered image URL from a Storage public object URL.
    /// - Parameters:
    ///   - original: The original public URL ("/storage/v1/object/public/..." path) or an existing /render URL
    ///   - width: Target width in pixels (square if `height` nil)
    ///   - height: Target height in pixels. If nil, uses width (square)
    ///   - quality: JPEG/WebP quality (1-100)
    ///   - resize: Resize strategy (contain, cover, fill)
    ///   - format: Output format (e.g., webp, jpeg)
    ///   - dpr: Optional display scale (e.g., 2 for Retina). If nil, not set.
    static func transformed(
        _ original: String,
        width: Int,
        height: Int? = nil,
        quality: Int = 60,
        resize: String = "contain",
        format: String? = nil,
        dpr: Int? = nil
    ) -> String {
        guard let url = URL(string: original),
              var comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return original
        }

        // Only handle Supabase Storage paths; otherwise return as-is
        let isStorage = comps.path.contains("/storage/v1/")
        guard isStorage else { return original }

        let renderPrefix = "/storage/v1/render/image/public/"
        let objectPrefix = "/storage/v1/object/public/"

        // Convert object URL to render URL, or update existing render URL
        if comps.path.hasPrefix(renderPrefix) == false {
            guard let range = comps.path.range(of: objectPrefix) else { return original }
            let rest = comps.path[range.upperBound...]
            comps.path = renderPrefix + rest
        }

        var items: [URLQueryItem] = [
            URLQueryItem(name: "width", value: String(width)),
            URLQueryItem(name: "quality", value: String(quality)),
            URLQueryItem(name: "resize", value: resize)
        ]
        let targetHeight = height ?? width
        items.append(URLQueryItem(name: "height", value: String(targetHeight)))
        if let format, !format.isEmpty {
            items.append(URLQueryItem(name: "format", value: format))
        }
        if let dpr = dpr, dpr > 1 { items.append(URLQueryItem(name: "dpr", value: String(dpr))) }
        comps.queryItems = items

        return comps.string ?? original
    }

    /// Convenience builder for avatars using size tokens.
    /// Applies display scale so small icons stay sharp on retina screens.
    static func avatar(_ original: String, size: AvatarSize, scale: CGFloat = UIScreen.main.scale) -> String {
        let baseDimension = Int(size.rawValue)
        let scaleFactor = max(Int(ceil(scale)), 1)
        let dimension = baseDimension * scaleFactor
        return transformed(
            original,
            width: dimension,
            height: dimension,
            quality: 85,
            resize: "cover"
        )
    }

    /// Reverts a render URL to its original Storage object URL (used as fallback).
    static func fallbackObjectURL(from renderURL: String) -> String? {
        guard var comps = URLComponents(string: renderURL) else { return nil }
        let renderPrefix = "/storage/v1/render/image/public/"
        let objectPrefix = "/storage/v1/object/public/"
        guard comps.path.hasPrefix(renderPrefix) else { return nil }
        let rest = comps.path.dropFirst(renderPrefix.count)
        comps.path = objectPrefix + rest
        comps.queryItems = nil
        return comps.string
    }
}
