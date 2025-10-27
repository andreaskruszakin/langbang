import Foundation
import UIKit

/// Utilities to generate transformed (resized/compressed) Supabase Storage image URLs via the render endpoint
enum SupabaseImageURL {
    /// Builds a CDN-rendered image URL from a Storage public object URL.
    /// - Parameters:
    ///   - original: The original public URL ("/storage/v1/object/public/..." path) or an existing /render URL
    ///   - width: Target width in pixels
    ///   - quality: JPEG/WebP quality (1-100)
    ///   - resize: Resize strategy (contain, cover, fill)
    ///   - format: Output format (e.g., webp, jpeg)
    ///   - dpr: Optional display scale (e.g., 2 for Retina). If nil, not set.
    static func transformed(
        _ original: String,
        width: Int,
        quality: Int = 60,
        resize: String = "contain",
        format: String = "webp",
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
            URLQueryItem(name: "resize", value: resize),
            URLQueryItem(name: "format", value: format)
        ]
        if let dpr = dpr, dpr > 1 { items.append(URLQueryItem(name: "dpr", value: String(dpr))) }
        comps.queryItems = items

        return comps.string ?? original
    }
}
