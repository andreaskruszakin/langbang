import SwiftUI
import UIKit
import Observation

// MARK: - Tokens
enum AvatarSize: CGFloat { case xs = 24, s = 30, sm = 34, m = 48, l = 64, xl = 80 }

enum AvatarBorder {
    case none
    case single(color: Color = .white, width: CGFloat = 1)
    case double(outer: Color = .white, inner: Color = Color.black.opacity(0.6), outerWidth: CGFloat = 2, innerWidth: CGFloat = 0.5)
}

// MARK: - AvatarView
struct AvatarView: View {
    private let userId: String?
    private let initialURL: String?
    let size: AvatarSize
    let border: AvatarBorder
    let accessibilityLabel: String?
    let useCachedLoader: Bool
    let dprAware: Bool

    @State private var isLoaded: Bool = false
    @State private var renderedImage: UIImage?
    @State private var loadToken = UUID()
    @State private var observerBridge: AvatarObserverBridge?
    
    @Environment(AvatarStore.self) private var avatarStore
    @Environment(ImageCache.self) private var imageCache

    init(
        url: String?,
        size: AvatarSize = .m,
        border: AvatarBorder = .none,
        accessibilityLabel: String? = nil,
        useCachedLoader: Bool = false,
        dprAware: Bool = true
    ) {
        self.init(
            userId: nil,
            initialURL: url,
            size: size,
            border: border,
            accessibilityLabel: accessibilityLabel,
            useCachedLoader: useCachedLoader,
            dprAware: dprAware
        )
    }

    init(
        userId: String,
        fallbackURL: String? = nil,
        size: AvatarSize = .m,
        border: AvatarBorder = .none,
        accessibilityLabel: String? = nil,
        useCachedLoader: Bool = false,
        dprAware: Bool = true
    ) {
        self.init(
            userId: userId,
            initialURL: fallbackURL,
            size: size,
            border: border,
            accessibilityLabel: accessibilityLabel,
            useCachedLoader: useCachedLoader,
            dprAware: dprAware
        )
    }

    private init(
        userId: String?,
        initialURL: String?,
        size: AvatarSize,
        border: AvatarBorder,
        accessibilityLabel: String?,
        useCachedLoader: Bool,
        dprAware: Bool
    ) {
        self.userId = userId
        self.initialURL = initialURL
        self.size = size
        self.border = border
        self.accessibilityLabel = accessibilityLabel
        self.useCachedLoader = useCachedLoader
        self.dprAware = dprAware
        self._isLoaded = State(initialValue: false)
        self._observerBridge = State(initialValue: nil)
    }

    var body: some View {
        let dimension = CGFloat(size.rawValue)
        ZStack {
            Circle().fill(.white)
            content
                .frame(width: dimension, height: dimension)
                .clipShape(Circle())
                .clipped()
                .opacity(isLoaded ? 1 : 0)
        }
        .frame(width: dimension, height: dimension)
        .overlay { borderOverlay }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel ?? "Avatar")
        .animation(.easeOut(duration: 0.2), value: isLoaded)
        .onAppear {
            if observerBridge == nil {
                observerBridge = AvatarObserverBridge(userId: userId, fallbackURL: initialURL, store: avatarStore)
            }
        }
        .task(id: effectiveURL ?? "__nil__") {
            await loadAvatar(force: true)
        }
    }

    @ViewBuilder
    private var content: some View {
        if let image = renderedImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: CGFloat(size.rawValue), height: CGFloat(size.rawValue))
                .clipShape(Circle())
                .clipped()
        } else {
            EmptyView()
        }
    }

    @ViewBuilder
    private var borderOverlay: some View {
        switch border {
        case .none:
            EmptyView()
        case .single(let color, let width):
            Circle().stroke(color, lineWidth: width)
        case .double(let outer, let inner, let outerWidth, let innerWidth):
            ZStack {
                Circle().stroke(outer, lineWidth: outerWidth)
                Circle().stroke(inner, lineWidth: innerWidth)
            }
        }
    }

    @MainActor
    private func loadAvatar(force: Bool) async {
        let label = accessibilityLabel ?? "avatar"
        guard let resolved = effectiveURL, !resolved.isEmpty else {
            #if DEBUG
            print("[AvatarView] source=\(label) size=\(size) url=nil")
            #endif
            isLoaded = true
            renderedImage = nil
            return
        }
        let scale = dprAware ? UIScreen.main.scale : 1
        let transformed = SupabaseImageURL.avatar(resolved, size: size, scale: scale)
        let token = UUID()
        loadToken = token
        isLoaded = false
        #if DEBUG
        print("[AvatarView] source=\(label) size=\(size) loading transformed=\(transformed) fallback=\(resolved) force=\(force)")
        #endif
        let loader = AvatarImageLoader()
        let image = await loader.loadImage(transformedURL: transformed, originalURL: resolved, cache: imageCache, forceRefresh: force)
        guard loadToken == token else { return }
        #if DEBUG
        let status = image == nil ? "nil" : "success"
        print("[AvatarView] source=\(label) size=\(size) completion=\(status)")
        #endif
        renderedImage = image
        withAnimation(.easeOut(duration: 0.2)) { isLoaded = true }
    }

    private var effectiveURL: String? {
        observerBridge?.url ?? initialURL
    }
}

#Preview {
    VStack(spacing: 16) {
        AvatarView(url: nil, size: .s)
        AvatarView(url: "https://example.com/storage/v1/object/public/profiles/demo/avatar.jpg", size: .m, border: .single())
        AvatarView(url: "https://example.com/storage/v1/object/public/profiles/demo/avatar.jpg", size: .l, border: .double(), useCachedLoader: true)
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
    .environment(AvatarStore())
    .environment(ImageCache())
}

@MainActor
@Observable
private final class AvatarObserverBridge {
    var url: String?

    private var observer: AvatarObserver?
    private var fallbackURL: String?

    init(userId: String?, fallbackURL: String?, store: AvatarStore) {
        self.fallbackURL = fallbackURL
        if let userId {
            let observer = AvatarObserver(userId: userId, fallbackURL: fallbackURL, store: store)
            self.observer = observer
            url = observer.url
            observeObserver()
        } else {
            url = fallbackURL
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
