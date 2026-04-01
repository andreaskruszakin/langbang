import SwiftUI
import UIKit
import RiveRuntime

/// Top-of-screen streak banner shown on first app open of the day.
struct StreakBannerView: View {
    // MARK: - State
    @Bindable var viewModel: StreakBannerViewModel

    @State private var animatedCount: Int = 0
    @State private var showStamp = false
    @State private var dragOffsetY: CGFloat = 0
    
    // MARK: - Styling
    private let swipeDismissThreshold: CGFloat = 70
    private let maxSwipeTravel: CGFloat = 180

    private var streakGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 1, green: 0.72, blue: 0.26),
                Color(red: 1, green: 0.91, blue: 0.52)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
    
    private var bannerBackground: some View {
        Color.black
    }

    private var windowTopInset: CGFloat {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            if let window = scene.windows.first(where: { $0.isKeyWindow }) {
                return window.safeAreaInsets.top
            }
        }
        return 0
    }

    private struct BannerMetrics {
        let hStackSpacing: CGFloat
        let leftColumnSpacing: CGFloat
        let titleSize: CGFloat
        let subtitleSize: CGFloat
        let rowWidth: CGFloat
        let rightColumnWidth: CGFloat
        let flameSize: CGSize
        let flameBackgroundScale: CGFloat
        let numberSize: CGFloat
        let numberOffsetY: CGFloat
        let dayLabelSize: CGFloat
        let rowItemSize: CGFloat
        let rowSpacing: CGFloat
        let rowPillInsetX: CGFloat
        let rowPillInsetY: CGFloat
    }

    private func metrics(for width: CGFloat) -> BannerMetrics {
        let baseWidth: CGFloat = 390
        let scale = min(max(width / baseWidth, 0.86), 1.06)

        return BannerMetrics(
            hStackSpacing: 24 * scale,
            leftColumnSpacing: 10 * scale,
            titleSize: 22 * scale,
            subtitleSize: 15 * scale,
            rowWidth: 200 * scale,
            rightColumnWidth: 88 * scale,
            flameSize: CGSize(width: 64 * scale, height: 84 * scale),
            flameBackgroundScale: 1.4 * scale,
            numberSize: 40 * scale,
            numberOffsetY: 18 * scale,
            dayLabelSize: 13 * scale,
            rowItemSize: 26 * scale,
            rowSpacing: 10 * scale,
            rowPillInsetX: 3 * scale,
            rowPillInsetY: 0
        )
    }
    
    // MARK: - Body
    var body: some View {
        GeometryReader { proxy in
            if viewModel.isPresented {
                let sidePadding: CGFloat = 20
                let contentWidth = max(proxy.size.width - (sidePadding * 2), 0)
                let bannerMetrics = metrics(for: contentWidth)
                // MARK: StreakBannerTopPadding
                // We intentionally pull the banner upward on notched/Dynamic Island devices
                // so it sits closer to the island (more like a system banner).
                let topPadding: CGFloat = {
                    if windowTopInset >= 52 {
                        return max(windowTopInset - 16, 0)
                    }
                    return windowTopInset + 6
                }()

                ZStack(alignment: .top) {
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.9),
                            Color.black.opacity(0.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 110)
                    .allowsHitTesting(false)

                    bannerContent(metrics: bannerMetrics)
                        .padding(.top, topPadding)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .padding(.horizontal, sidePadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(100)
                .animation(.spring(response: 0.55, dampingFraction: 0.75), value: viewModel.isPresented)
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: viewModel.presentationID)
                .onAppear {
                    resetDragState()
                    startAnimation()
                    viewModel.startAutoDismiss()
                }
                .onChange(of: viewModel.presentationID) { _, _ in
                    resetDragState()
                    startAnimation()
                    viewModel.startAutoDismiss()
                }
                .onTapGesture {
                    viewModel.dismiss()
                }
                .accessibilityAddTraits(.isButton)
            }
        }
        .ignoresSafeArea(edges: .top)
    }

    // MARK: - Subviews
    private func bannerContent(metrics: BannerMetrics) -> some View {
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: metrics.leftColumnSpacing) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.title)
                        .font(.system(size: metrics.titleSize, weight: .black))
                        .foregroundStyle(streakGradient)
                        .textCase(.uppercase)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .allowsTightening(true)
                        .layoutPriority(2)
                    
                    Text(viewModel.subtitle)
                        .font(.system(size: metrics.subtitleSize, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .allowsTightening(true)
                }
                
                StreakBannerProgressRow(
                    totalSlots: viewModel.progressSlots,
                    pastCount: viewModel.progressPastCount,
                    showStamp: showStamp,
                    streakGradient: streakGradient,
                    itemSize: metrics.rowItemSize,
                    spacing: metrics.rowSpacing,
                    pillInsetX: metrics.rowPillInsetX,
                    pillInsetY: metrics.rowPillInsetY
                )
                .frame(width: metrics.rowWidth, alignment: .leading)
            }
            .frame(width: metrics.rowWidth, alignment: .leading)
            
            VStack(spacing: 2) {
                ZStack {
                    Image("flame_background")
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(metrics.flameBackgroundScale)
                        .offset(y: -24 * (metrics.flameBackgroundScale / 1.4))
                        .allowsHitTesting(false)
                        .opacity(1)
                    
                    StreakBannerFlameView(size: metrics.flameSize)
                        .shadow(color: .black.opacity(0.7), radius: 12, x: 0, y: 8)
                    
                    Text("\(animatedCount)")
                        .font(.system(size: metrics.numberSize, weight: .black))
                        .foregroundStyle(streakGradient)
                        .blendMode(.screen)
                        .contentTransition(.numericText(countsDown: false))
                        .offset(y: metrics.numberOffsetY)
                }
                
                Text("DAY STREAK")
                    .font(.system(size: metrics.dayLabelSize, weight: .bold))
                    .foregroundStyle(streakGradient)
            }
            .frame(width: metrics.rightColumnWidth, alignment: .trailing)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 16)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color.black)
                .overlay(bannerBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(Color.white.opacity(0.4), lineWidth: 3)
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .compositingGroup()
        .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .offset(y: dragOffsetY)
        .opacity(bannerOpacity)
        .gesture(swipeToDismissGesture)
    }
    
    // MARK: - Animation
    private func startAnimation() {
        animatedCount = max(viewModel.previousStreakCount, 0)
        showStamp = false
        
        withAnimation(.spring(response: 0.6, dampingFraction: 0.75).delay(0.12)) {
            animatedCount = viewModel.streakCount
        }
        
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.24))
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                showStamp = true
            }
        }
    }

    private var bannerOpacity: Double {
        let progress = min(max(-dragOffsetY / maxSwipeTravel, 0), 1)
        return 1 - (progress * 0.35)
    }

    private var swipeToDismissGesture: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .local)
            .onChanged { value in
                let upwardTranslation = min(value.translation.height, 0)
                guard upwardTranslation < 0 else { return }
                if dragOffsetY == 0 {
                    viewModel.cancelAutoDismiss()
                }
                dragOffsetY = max(upwardTranslation, -maxSwipeTravel)
            }
            .onEnded { value in
                let projectedTranslation = min(value.predictedEndTranslation.height, value.translation.height)
                let shouldDismiss =
                    value.translation.height <= -swipeDismissThreshold
                    || projectedTranslation <= -(swipeDismissThreshold * 1.35)

                if shouldDismiss {
                    withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.9)) {
                        dragOffsetY = -maxSwipeTravel
                    }
                    viewModel.dismiss()
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        dragOffsetY = 0
                    }
                    viewModel.startAutoDismiss()
                }
            }
    }

    private func resetDragState() {
        dragOffsetY = 0
    }
}

private struct StreakBannerFlameView: View {
    private let size: CGSize
    @State private var flameAnimation = RiveViewModel(fileName: "flame_animationff")

    init(size: CGSize) {
        self.size = size
    }

    var body: some View {
        flameAnimation.view()
            .frame(width: size.width, height: size.height)
            .allowsHitTesting(false)
    }
}

// MARK: - Progress Row

// MARK: - StreakBannerProgressRow
private struct StreakBannerProgressRow: View {
    let totalSlots: Int
    let pastCount: Int
    let showStamp: Bool
    let streakGradient: LinearGradient
    let itemSize: CGFloat
    let spacing: CGFloat
    let pillInsetX: CGFloat
    let pillInsetY: CGFloat
    
    private var currentIndex: Int {
        min(pastCount, max(totalSlots - 1, 0))
    }
    
    private var highlightedCount: Int {
        min(max(pastCount, 0) + 1, totalSlots)
    }
    
    private var highlightedWidth: CGFloat {
        guard highlightedCount > 0 else { return 0 }
        let itemsWidth = CGFloat(highlightedCount) * itemSize
        let spacingWidth = CGFloat(max(highlightedCount - 1, 0)) * spacing
        return itemsWidth + spacingWidth + (pillInsetX * 2)
    }
    
    var body: some View {
        ZStack(alignment: .leading) {
            if highlightedCount > 0 {
                Capsule()
                    .fill(Color(red: 0.1, green: 0.08, blue: 0.06).opacity(0.9))
                    .frame(width: highlightedWidth, height: itemSize + (pillInsetY * 2))
            }
            
            HStack(spacing: spacing) {
                ForEach(0..<totalSlots, id: \.self) { index in
                    if index < currentIndex {
                        Image(systemName: "checkmark")
                            .font(.system(size: max(10, itemSize * 0.45), weight: .black))
                            .foregroundStyle(Color(red: 0.76, green: 0.58, blue: 0.24))
                            .frame(width: itemSize, height: itemSize)
                    } else if index == currentIndex {
                        ZStack {
                            Circle()
                                .fill(streakGradient)
                            Image(systemName: "checkmark")
                                .font(.system(size: max(10, itemSize * 0.45), weight: .black))
                                .foregroundStyle(.black)
                        }
                        .frame(width: itemSize, height: itemSize)
                        .scaleEffect(showStamp ? 1 : 0.8)
                    } else {
                        Circle()
                            .stroke(
                                Color.white.opacity(0.3),
                                style: StrokeStyle(lineWidth: 1.2, dash: [4, 4])
                            )
                            .frame(width: max(18, itemSize * 0.9), height: max(18, itemSize * 0.9))
                            .frame(width: itemSize, height: itemSize)
                    }
                }
            }
            
            if highlightedCount > 0 {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.black.opacity(1),
                                Color.black.opacity(0.0),
                                Color.black.opacity(0.0),
                                Color.black.opacity(0.0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: highlightedWidth, height: itemSize + (pillInsetY * 2))
                    .allowsHitTesting(false)
            }
        }
    }
}

#Preview("Swipe Dismiss") {
    StreakBannerPreviewHarness()
}

// MARK: - Preview Mocks

private struct StreakBannerPreviewHarness: View {
    @State private var viewModel: StreakBannerViewModel

    init() {
        let viewModel = StreakBannerViewModel(
            loginStreakService: MockAuthLoginStreakService(),
            authStore: MockAuthStore()
        )
        viewModel.isPresented = true
        viewModel.previousStreakCount = 17
        viewModel.streakCount = 18
        viewModel.progressSlots = 5
        viewModel.progressPastCount = 2
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [.black, Color(red: 0.07, green: 0.05, blue: 0.02)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer()

                Text("Preview the streak banner here.")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.85))

                Text("Drag it up to dismiss, or tap Show Banner to bring it back.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.55))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                Button("Show Banner") {
                    viewModel.previousStreakCount = max(viewModel.streakCount, 17)
                    viewModel.streakCount = max(viewModel.previousStreakCount + 1, 18)
                    viewModel.progressSlots = 5
                    viewModel.progressPastCount = 2
                    viewModel.presentationID = UUID()
                    viewModel.isPresented = true
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 1, green: 0.72, blue: 0.26))
                .padding(.bottom, 48)
            }

            StreakBannerView(viewModel: viewModel)
        }
    }
}

private final class MockAuthLoginStreakService: AuthLoginStreakServiceProtocol {
    func recordAppOpen() async throws -> Int { 18 }
    func recalculateStreak() async throws -> Int { 18 }
}

private final class MockAuthStore: AuthStoreProtocol {
    @MainActor var isAuthenticated: Bool { true }
    @MainActor var userProfile: AppUser? { nil }
    @MainActor var session: UserSession? { nil }
    @MainActor var isLoading: Bool { false }
    @MainActor var error: String? { nil }
    @MainActor var lastDomainError: DomainError? { nil }
    @MainActor var isInitialized: Bool { true }
    
    func getCurrentSession() -> UserSession? { nil }
}
