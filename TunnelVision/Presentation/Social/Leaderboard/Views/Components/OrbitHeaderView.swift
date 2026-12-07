import SwiftUI

// Header with orbiting avatars + meta text
struct OrbitHeaderView: View {
    struct OrbitAvatar: Identifiable, Equatable {
        let id: String
        let userId: String
        let fallbackURL: String?
        /// Shown as an initial when there is no photo.
        let name: String?

        init(userId: String, fallbackURL: String?, name: String? = nil) {
            self.id = userId
            self.userId = userId
            self.fallbackURL = fallbackURL
            self.name = name
        }
    }

    let centerAvatar: OrbitAvatar?
    let orbiting: [OrbitAvatar]
    let friendsCount: Int
    let title: String
    let subtitle: String
    var animationTrigger: Int = 0 // NEW: External trigger for animation
    var onAvatarTap: ((OrbitAvatar) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isAnimating = true
    /// False while another tab or a sheet covers the header. Tabs stay alive after you leave
    /// them, so without this the orbit kept redrawing ten times a second out of sight.
    @State private var isVisible = false

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                orbitLayer
                centerAvatarView
            }
            .frame(width: 250, height: 250)
            .overlay(
                edgeBlurOverlay
                    .frame(width: 250, height: 250)
            )

            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "person.fill")
                        .foregroundStyle(.gray)
                    Text("\(friendsCount) Friends").foregroundStyle(.gray)
                }
                .font(.footnote)
                .fontWeight(.medium)

                Text(title)
                    .font(.title.bold())
                    .foregroundStyle(.primary)

                // Animated subtitle with spring transition on metric change
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.gray)
                    .id(animationTrigger) // Force view recreation on change
                    .transition(
                        .asymmetric(
                            insertion: .scale(scale: 0.8).combined(with: .opacity).combined(with: .offset(y: 10)),
                            removal: .scale(scale: 1.1).combined(with: .opacity).combined(with: .offset(y: -10))
                        )
                    )
                    .animation(.spring(response: 0.4, dampingFraction: 0.7, blendDuration: 0.1), value: animationTrigger)
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: animationTrigger)
        }
        // Pause animation when app goes to background to save CPU/battery
        .onChange(of: scenePhase) { _, newPhase in
            isAnimating = (newPhase == .active)
        }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
    }

    // Progressive edge blur overlay: soft blur from all sides fading to clear center
    private var edgeBlurOverlay: some View {
        ZStack {
            // Base blur layer using material for performance and iOS compatibility
            Rectangle().fill(.regularMaterial)
                .mask(edgeBlurMask)

            // Black vignette tint on top to ensure edges look black
            edgeVignetteOverlay
        }
        .allowsHitTesting(false)
    }

    // Combined mask: radial clear center + linear fades from each edge
    private var edgeBlurMask: some View {
        ZStack {
            // Radial: clear center -> opaque edges (mask uses alpha; white = visible, clear = hidden)
            RadialGradient(
                colors: [Color.black.opacity(0.0), Color.black],
                center: .center,
                startRadius: 55,
                endRadius: 125
            )
            // Horizontal vignette emphasis (edges visible, center clear)
            LinearGradient(
                gradient: Gradient(stops: [
                    .init(color: .black, location: 0.0),
                    .init(color: .black.opacity(0.0), location: 0.5),
                    .init(color: .black, location: 1.0)
                ]),
                startPoint: .leading,
                endPoint: .trailing
            )
            .opacity(0.35)
            // Vertical vignette emphasis (edges visible, center clear)
            LinearGradient(
                gradient: Gradient(stops: [
                    .init(color: .black, location: 0.0),
                    .init(color: .black.opacity(0.0), location: 0.5),
                    .init(color: .black, location: 1.0)
                ]),
                startPoint: .top,
                endPoint: .bottom
            )
            .opacity(0.35)
        }
        .compositingGroup()
    }

    // Black edge tint overlay (no blur) to ensure edges read as black
    private var edgeVignetteOverlay: some View {
        Color.black
            .mask(edgeBlackMask)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // High-contrast mask for the black vignette: white at edges, clear at center
    private var edgeBlackMask: some View {
        ZStack {
            // Radial falloff (center clear -> edges opaque)
            RadialGradient(
                colors: [Color.clear, Color.white],
                center: .center,
                startRadius: 70,
                endRadius: 125
            )
            // Horizontal emphasis
            LinearGradient(
                gradient: Gradient(stops: [
                    .init(color: .white, location: 0.0),
                    .init(color: .clear, location: 0.5),
                    .init(color: .white, location: 1.0)
                ]),
                startPoint: .leading,
                endPoint: .trailing
            )
            // Vertical emphasis
            LinearGradient(
                gradient: Gradient(stops: [
                    .init(color: .white, location: 0.0),
                    .init(color: .clear, location: 0.5),
                    .init(color: .white, location: 1.0)
                ]),
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .compositingGroup()
    }

    private var centerAvatarView: some View {
        Group {
            if let avatar = centerAvatar {
                AvatarView(
                    userId: avatar.userId,
                    fallbackURL: avatar.fallbackURL,
                    size: .l,
                    border: .double(),
                    name: avatar.name
                )
                .contentShape(Circle())
                .onTapGesture { onAvatarTap?(avatar) }
            } else {
                Circle()
                    .fill(Color.white.opacity(0.1))
            }
        }
        .frame(width: 75, height: 75)
    }

    @ViewBuilder
    private var orbitLayer: some View {
        if orbiting.isEmpty {
            fallbackOrbitLayer
        } else if reduceMotion || !isAnimating {
            // Show static layout when reduce motion is on OR app is not active
            staticOrbitLayer
        } else {
            animatedOrbitLayer
        }
    }

    private var staticOrbitLayer: some View {
        ZStack {
            ForEach(Array(orbiting.enumerated()), id: \.element.id) { idx, avatar in
                let angle = Angle.degrees(Double(idx) / Double(max(orbiting.count, 1)) * 360)
                orbitAvatar(avatar)
                    .offset(x: cos(angle.radians) * 90, y: sin(angle.radians) * 90)
            }
        }
    }

    private var animatedOrbitLayer: some View {
        // Ten frames a second instead of the display rate, and none while the header is hidden.
        // The angle comes from the clock, so the orbit resumes where it would have been.
        TimelineView(.animation(minimumInterval: 0.1, paused: !isVisible)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let speed = 0.06
            ZStack {
                ForEach(Array(orbiting.enumerated()), id: \.element.id) { idx, avatar in
                    let base = Double(idx) / Double(max(orbiting.count, 1)) * 2 * Double.pi
                    let angle = base + t * speed
                    orbitAvatar(avatar)
                        .offset(x: CGFloat(cos(angle)) * 90, y: CGFloat(sin(angle)) * 90)
                }
            }
        }
    }

    private func orbitAvatar(_ avatar: OrbitAvatar) -> some View {
        AvatarView(
            userId: avatar.userId,
            fallbackURL: avatar.fallbackURL,
            size: .m,
            border: .double(),
            name: avatar.name
        )
            .frame(width: 40, height: 40)
            .shadow(radius: 2, y: 1)
            .contentShape(Circle())
            .onTapGesture { onAvatarTap?(avatar) }
    }

    private var fallbackAssetNames: [String] {
        [
            "photo-1543610892-0b1f7e6d8ac1",
            "photo-1543610892-1b1f7e6d8ac3",
            "photo-1543610892-2b1f7e6d8ac4"
        ]
    }

    private var fallbackAngles: [Double] { [60, 180, 300] }

    private var fallbackOrbitLayer: some View {
        ZStack {
            ForEach(Array(fallbackAssetNames.enumerated()), id: \.offset) { index, name in
                let angle = Angle.degrees(fallbackAngles[index % fallbackAngles.count])
                assetAvatar(name)
                    .offset(x: cos(angle.radians) * 90, y: sin(angle.radians) * 90)
            }
        }
    }

    private func assetAvatar(_ name: String) -> some View {
        Image(name)
            .resizable()
            .scaledToFill()
            .frame(width: 40, height: 40)
            .clipShape(Circle())
            .overlay(Circle().stroke(.white, lineWidth: 2).stroke(.black, lineWidth: 1.0))
            .shadow(radius: 2, y: 1)
    }
}

#Preview {
    OrbitHeaderView(
        centerAvatar: .init(userId: UUID().uuidString, fallbackURL: "https://picsum.photos/seed/me/200"),
        orbiting: (0..<5).map { _ in .init(userId: UUID().uuidString, fallbackURL: "https://picsum.photos/seed/\(Int.random(in: 1...1000))/200") },
        friendsCount: 4,
        title: "The Tight Crew",
        subtitle: "See your friends' results"
    )
    .preferredColorScheme(.dark)
}

#Preview("Fallback - No Friends") {
    OrbitHeaderView(
        centerAvatar: nil,
        orbiting: [],
        friendsCount: 0,
        title: "The Tight Crew",
        subtitle: "See your friends' results"
    )
    .preferredColorScheme(.dark)
}
