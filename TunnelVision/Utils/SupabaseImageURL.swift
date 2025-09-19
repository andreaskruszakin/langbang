import Foundation

/// Utilities to generate transformed (resized/compressed) Supabase Storage image URLs via the render endpoint
enum SupabaseImageURL {
    /// Normalizes any render URL to the standard public object URL (no query params)
    /// - Parameters:
    ///   - original: The original public URL ("/storage/v1/object/public/..." path)
    ///   - width: Target width in pixels
    ///   - quality: JPEG/WebP quality (1-100)
    ///   - resize: Resize strategy (contain, cover, fill)
    static func transformed(_ original: String, width: Int, quality: Int = 60, resize: String = "contain", format: String = "jpeg") -> String {
        guard var components = URLComponents(string: original) else { return original }
        var path = components.path
        // Replace any render path with object/public
        if let range = path.range(of: "/storage/v1/render/image/public/") {
            path.replaceSubrange(range, with: "/storage/v1/object/public/")
        }
        components.path = path
        // Strip all query parameters
        components.query = nil
        components.queryItems = nil
        return components.string ?? original
    }
}


