import SwiftUI
#if canImport(RiveRuntime)
import RiveRuntime
#endif

/// Unified surface used only for morphing between the two cards and a single card.
public struct CompletingGlassSurface: View {
    public let height: CGFloat
    public var glassId: String?
    public var namespace: Namespace.ID?
    
    public init(size: CGSize, glassId: String? = nil, namespace: Namespace.ID? = nil) {
        self.height = size.height
        self.glassId = glassId
        self.namespace = namespace
    }
    
    public init(height: CGFloat, glassId: String? = nil, namespace: Namespace.ID? = nil) {
        self.height = height
        self.glassId = glassId
        self.namespace = namespace
    }
    
    public var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.clear)
                    .glassEffect(
                        .regular.tint(Color.black.opacity(0.3)).interactive(),
                        in: .rect(cornerRadius: 16)
                    )
                    .applyGlassID(glassId, namespace: namespace)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.black))
            } else {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Foreground celebration overlay (flame + title). No glass; always drawn above.
public struct StreakCelebrationView: View {
    public var isPresented: Bool
    /// Current streak value provided by the caller. When this changes we
    /// animate the old value dropping down while the new one falls in.
    public var streakCount: Int?
    public var title: String = "HABIT STREAK"
    public init(isPresented: Bool, streakCount: Int? = nil, title: String = "HABIT STREAK") {
        self.isPresented = isPresented
        self.streakCount = streakCount
        self.title = title
    }
    public var body: some View {
        let accent = Color(red: 1.0, green: 0.72636, blue: 0.0)

        VStack(alignment: .center, spacing: 0) {
            ZStack(alignment: .bottom) {
                FlameBurstView(isVisible: isPresented)
                    .frame(width: 60, height: 50)
                    .shadow(color: accent.opacity(0.45), radius: 20, y: 12)

                if let count = effectiveStreakCount {
                    Text("\(count)")
                        .font(.title.weight(.heavy))
                        .tracking(-1.5)
                        .foregroundStyle(accent)
                        .shadow(color: accent.opacity(0.8), radius: 18, y: 8)
                        .padding(.bottom, 0)
                        .opacity(isPresented ? 1 : 0)
                        .scaleEffect(isPresented ? 1.0 : 0.94)
                        .offset(y: isPresented ? 0 : -2)
                        // Animate count changes with an asymmetric move/opacity
                        // transition to suggest the old value dropping away and
                        // the new one falling in from above.
                        .id(count)
                        .transition(
                            .asymmetric(
                                insertion: .offset(y: -12).combined(with: .opacity),
                                removal: .offset(y: 12).combined(with: .opacity)
                            )
                        )
                        .animation(
                            .spring(response: 0.45, dampingFraction: 0.86),
                            value: count
                        )
                }
            }

            Text(title)
                .textCase(.uppercase)
                .font(.callout.weight(.bold))
                .foregroundStyle(accent)
                .shadow(color: accent.opacity(0.65), radius: 12, y: 4)
                .opacity(isPresented ? 1 : 0)
                .scaleEffect(isPresented ? 1.0 : 0.94)
                .animation(.spring(response: 0.45, dampingFraction: 0.86), value: isPresented)
        }
        .allowsHitTesting(false)
    }
    private var effectiveStreakCount: Int? {
        if let s = streakCount { return s }
        #if DEBUG
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
            return 2
        }
        #endif
        return nil
    }
}

// Runtime fallback removed; compile-time stub provided if Rive isn't available
#if canImport(RiveRuntime)
private struct FlameBurstView: View {
    var isVisible: Bool
    @StateObject private var controller = FlameRiveController()
    @State private var riveReady: Bool = false

    var body: some View {
        controller.vm.view()
            .onAppear {
                controller.vm.play()
                riveReady = true
            }
            // Keep mounted for prewarm; just hide when not presented
            .opacity((isVisible ? 1 : 0) * (riveReady ? 1 : 0))
            .scaleEffect(riveReady ? 1.0 : 0.96)
            .animation(.easeOut(duration: 0.06), value: riveReady)
            .animation(nil, value: isVisible)
    }
}
#else
private struct FlameBurstView: View {
    var isVisible: Bool
    var body: some View { EmptyView() }
}
#endif

#if canImport(RiveRuntime)
private final class FlameRiveController: ObservableObject {
    let vm = RiveViewModel(fileName: "flame_animationff")
}
#endif

private extension View {
    @ViewBuilder func applyGlassID(_ id: String?, namespace: Namespace.ID?) -> some View {
        if #available(iOS 26.0, *), let id, let ns = namespace {
            self.glassEffectID(id, in: ns)
        } else {
            self
        }
    }
}

#Preview("Celebration Snapshot") {
    ZStack {
        Color.black.ignoresSafeArea()
        CompletingGlassSurface(height: 120)
        StreakCelebrationView(isPresented: true, streakCount: 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .frame(width: 360, height: 120)
    .preferredColorScheme(.dark)
    .padding()
}

#Preview("Celebration Animated") {
    struct AnimatedPreview: View {
        @State private var show: Bool = false
        var body: some View {
            ZStack {
                Color.black.ignoresSafeArea()
                CompletingGlassSurface(height: 120)
                StreakCelebrationView(isPresented: show, streakCount: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: 360, height: 120)
            .preferredColorScheme(.dark)
            .padding()
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    withAnimation { show = true }
                }
            }
        }
    }
    return AnimatedPreview()
}
