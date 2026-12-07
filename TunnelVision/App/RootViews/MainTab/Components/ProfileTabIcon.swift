import SwiftUI
import UIKit
import Observation

struct ProfileTabIcon: View {
    let userId: String?
    let fallbackURL: String?
    let size: AvatarSize
    private let placeholderImage: UIImage

    @State private var image: UIImage?
    @State private var observer: ProfileTabAvatarObserver?
    
    @Environment(AvatarStore.self) private var avatarStore
    @Environment(ImageCache.self) private var imageCache
    @Environment(\.displayScale) private var displayScale

    init(userId: String?, fallbackURL: String?, size: AvatarSize) {
        self.userId = userId
        self.fallbackURL = fallbackURL
        self.size = size
        self.placeholderImage = Self.makePlaceholder(size: size)
        _observer = State(initialValue: nil)
    }

    var body: some View {
        Image(uiImage: image ?? placeholderImage)
            .resizable()
            .renderingMode(.original)
            .frame(width: CGFloat(size.rawValue), height: CGFloat(size.rawValue))
            .onAppear {
                if observer == nil {
                    observer = ProfileTabAvatarObserver(userId: userId, fallbackURL: fallbackURL, store: avatarStore)
                }
            }
            .task(id: observer?.url ?? fallbackURL ?? "__nil__") {
                await loadImage()
            }
            .onChange(of: userId) { _, newValue in
                observer?.update(userId: newValue, fallbackURL: fallbackURL, store: avatarStore)
            }
            .onChange(of: fallbackURL) { _, newValue in
                observer?.update(userId: userId, fallbackURL: newValue, store: avatarStore)
            }
    }

    @MainActor
    private func loadImage() async {
        guard let rawURL = observer?.url ?? fallbackURL, !rawURL.isEmpty else {
#if DEBUG
            print("[ProfileTabIcon] url=nil using placeholder")
#endif
            image = placeholderImage
            return
        }
        let transformed = SupabaseImageURL.avatar(rawURL, size: size, scale: displayScale)
        let resolved = SupabaseImageURL.fallbackObjectURL(from: rawURL)
#if DEBUG
        print("[ProfileTabIcon] raw=\(rawURL) transformed=\(transformed) fallback=\(resolved ?? "nil")")
#endif
        let loader = AvatarImageLoader()
        let loaded = await loader.loadImage(transformedURL: transformed, originalURL: resolved, cache: imageCache)
#if DEBUG
        print("[ProfileTabIcon] load result=\(loaded == nil ? "nil" : "success")")
#endif
        let finalImage = circularImage(from: loaded ?? placeholderImage).withRenderingMode(.alwaysOriginal)
        image = finalImage
    }

    private func circularImage(from source: UIImage) -> UIImage {
        let dimension = CGFloat(size.rawValue)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: dimension, height: dimension), format: UIGraphicsImageRendererFormat.default())
        return renderer.image { _ in
            let rect = CGRect(origin: .zero, size: CGSize(width: dimension, height: dimension))
            UIBezierPath(ovalIn: rect).addClip()
            source.draw(in: rect)
        }
    }

    private static func makePlaceholder(size: AvatarSize) -> UIImage {
        let dimension = CGFloat(size.rawValue)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: dimension, height: dimension))
        let base = renderer.image { context in
            context.cgContext.setFillColor(UIColor.white.cgColor)
            context.cgContext.fillEllipse(in: CGRect(origin: .zero, size: CGSize(width: dimension, height: dimension)))
        }
        return base
    }
}

@MainActor
@Observable
private final class ProfileTabAvatarObserver {
    var url: String?

    private var observer: AvatarObserver?
    private var fallbackURL: String?

    init(userId: String?, fallbackURL: String?, store: AvatarStore) {
        update(userId: userId, fallbackURL: fallbackURL, store: store)
    }
    
    func update(userId: String?, fallbackURL: String?, store: AvatarStore) {
        observer = nil
        self.fallbackURL = fallbackURL
        if let userId {
            let observer = AvatarObserver(userId: userId, fallbackURL: fallbackURL, store: store)
            self.observer = observer
            self.url = observer.url ?? fallbackURL
            observeObserver()
        } else {
            self.url = fallbackURL
        }
    }

    private func observeObserver() {
        guard let observer else { return }
        let currentObserver = observer
        withObservationTracking {
            _ = currentObserver.url
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.observer === currentObserver else { return }
                self.url = currentObserver.url ?? self.fallbackURL
                self.observeObserver()
            }
        }
    }
}
