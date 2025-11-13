import SwiftUI
import UIKit

struct TransformOptions {
    let width: Int
    let quality: Int
    let resize: String
    let format: String?
    let dpr: Int?
    init(width: Int, quality: Int = 60, resize: String = "contain", format: String? = nil, dpr: Int? = Int(UIScreen.main.scale)) {
        self.width = width
        self.quality = quality
        self.resize = resize
        self.format = format
        self.dpr = dpr
    }
}

struct CachedAsyncImage<Content: View, Placeholder: View>: View {
    let url: String
    let transform: TransformOptions?
    let content: (Image) -> Content
    let placeholder: () -> Placeholder
    let offlineFallback: Bool

    @State private var uiImage: UIImage?

    init(
        url: String,
        transform: TransformOptions? = nil,
        offlineFallback: Bool = false,
        @ViewBuilder content: @escaping (Image) -> Content,
        @ViewBuilder placeholder: @escaping () -> Placeholder
    ) {
        self.url = url
        self.transform = transform
        self.offlineFallback = offlineFallback
        self.content = content
        self.placeholder = placeholder
        // Pre-seed from cache synchronously to avoid placeholder flash/spinner
        let effectiveURL = transform.map {
            SupabaseImageURL.transformed(url, width: $0.width, quality: $0.quality, resize: $0.resize, format: $0.format, dpr: $0.dpr)
        } ?? url
        self._uiImage = State(initialValue: ImageCache.shared.getImage(for: effectiveURL))
    }

    var body: some View {
        Group {
            if let image = uiImage {
                content(Image(uiImage: image))
            } else {
                placeholder()
                    .task { await load() }
            }
        }
    }

    @MainActor
    private func load() async {
        var effectiveURL = url
        if let t = transform { effectiveURL = SupabaseImageURL.transformed(url, width: t.width, quality: t.quality, resize: t.resize, format: t.format, dpr: t.dpr) }
        if let cached = ImageCache.shared.getImage(for: effectiveURL) {
            self.uiImage = cached
            return
        }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            ImageCache.shared.downloadAndCache(url: effectiveURL, offlineFallback: offlineFallback) { img in
                self.uiImage = img
                cont.resume()
            }
        }
    }
}

extension CachedAsyncImage where Placeholder == ProgressView<EmptyView, EmptyView> {
    init(url: String, transform: TransformOptions? = nil, offlineFallback: Bool = false, @ViewBuilder content: @escaping (Image) -> Content) {
        self.init(url: url, transform: transform, offlineFallback: offlineFallback, content: content) {
            ProgressView()
        }
    }
}


