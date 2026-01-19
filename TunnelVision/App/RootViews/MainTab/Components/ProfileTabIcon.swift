import SwiftUI
import Combine
import UIKit

struct ProfileTabIcon: View {
    let userId: String?
    let fallbackURL: String?
    let size: AvatarSize

    @State private var image: UIImage?
    @State private var iconToken = UUID()
    @StateObject private var observer: ProfileTabAvatarObserver

    init(userId: String?, fallbackURL: String?, size: AvatarSize) {
        self.userId = userId
        self.fallbackURL = fallbackURL
        self.size = size
        _observer = StateObject(wrappedValue: ProfileTabAvatarObserver(userId: userId, fallbackURL: fallbackURL))
    }

    var body: some View {
        Image(uiImage: image ?? placeholder)
            .resizable()
            .renderingMode(.original)
            .frame(width: CGFloat(size.rawValue), height: CGFloat(size.rawValue))
            .id(iconToken)
            .task(id: observer.url ?? fallbackURL ?? "__nil__") {
                await loadImage()
            }
            .onChange(of: userId) { _, newValue in
                observer.update(userId: newValue, fallbackURL: fallbackURL)
            }
            .onChange(of: fallbackURL) { _, newValue in
                observer.update(userId: userId, fallbackURL: newValue)
            }
    }

    private var placeholder: UIImage {
        circularImage(
            from: UIGraphicsImageRenderer(size: CGSize(width: CGFloat(size.rawValue), height: CGFloat(size.rawValue))).image { context in
                context.cgContext.setFillColor(UIColor.white.cgColor)
                context.cgContext.fillEllipse(in: CGRect(origin: .zero, size: CGSize(width: CGFloat(size.rawValue), height: CGFloat(size.rawValue))))
            }
        )
    }

    @MainActor
    private func loadImage() async {
        guard let rawURL = observer.url ?? fallbackURL, !rawURL.isEmpty else {
#if DEBUG
            print("[ProfileTabIcon] url=nil using placeholder")
#endif
            image = placeholder
            return
        }
        let transformed = SupabaseImageURL.avatar(rawURL, size: size)
        let resolved = SupabaseImageURL.fallbackObjectURL(from: rawURL)
#if DEBUG
        print("[ProfileTabIcon] raw=\(rawURL) transformed=\(transformed) fallback=\(resolved ?? "nil")")
#endif
        let loaded: UIImage? = await withCheckedContinuation { continuation in
            AvatarImageLoader.shared.loadImage(transformedURL: transformed, originalURL: resolved) { image in
                continuation.resume(returning: image)
            }
        }
#if DEBUG
        print("[ProfileTabIcon] load result=\(loaded == nil ? "nil" : "success")")
#endif
        let finalImage = circularImage(from: loaded ?? placeholder).withRenderingMode(.alwaysOriginal)
        image = finalImage
        iconToken = UUID()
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
}

@MainActor
private final class ProfileTabAvatarObserver: ObservableObject {
    @Published var url: String?

    private var observer: AvatarObserver?
    private var cancellable: AnyCancellable?

    init(userId: String?, fallbackURL: String?) {
        update(userId: userId, fallbackURL: fallbackURL)
    }
    
    func update(userId: String?, fallbackURL: String?) {
        cancellable?.cancel()
        observer = nil
        if let userId {
            let observer = AvatarObserver(userId: userId, fallbackURL: fallbackURL)
            self.observer = observer
            self.url = observer.url ?? fallbackURL
            self.cancellable = observer.$url
                .receive(on: DispatchQueue.main)
                .sink { [weak self] newURL in
                    self?.url = newURL ?? fallbackURL
                }
        } else {
            self.url = fallbackURL
        }
    }

    deinit { cancellable?.cancel() }
}
