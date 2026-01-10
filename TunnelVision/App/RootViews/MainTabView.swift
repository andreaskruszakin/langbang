import SwiftUI

struct MainTabView: View {
    // Note: We don't persist tab selection - always start on Habits tab
    @EnvironmentObject private var supabaseManager: SupabaseManager

    @StateObject private var viewModel: MainTabViewModel
    @StateObject private var homeViewModel = MainTabView.makeHomeViewModel()
    @StateObject private var profileRouter = ProfileRoutingManager()
    @StateObject private var deepLinkManager = DeepLinkManager.shared
    @StateObject private var cameraController = CameraController()
    @StateObject private var giftCardManager = GiftCardOfferManager.shared
    @State private var showGiftCardOffer: GiftCardOfferType?
    @State private var homePostCreatedHandler: (() async -> Void)?

    init() {
        // Always start on Habits tab on cold launch
        _viewModel = StateObject(wrappedValue: MainTabViewModel(selectedTab: MainTab.habits.rawValue))
    }

    var body: some View {
        ZStack {
            CameraHost(
                viewModel: viewModel,
                controller: cameraController,
                onPostCreated: {
                    await homePostCreatedHandler?()
                }
            )

            MainTabScaffold(
                selectedTab: selectedTabBinding,
                isCameraOpen: viewModel.isCameraOpen,
                dragOffset: viewModel.dragOffset,
                isSwipeLocked: viewModel.isCapturingSwipe,
                profileIcon: {
                    ProfileTabIcon(
                        userId: supabaseManager.userProfile?.id,
                        fallbackURL: supabaseManager.userProfile?.profileImageUrl,
                        size: .xs
                    )
                },
                onRequestOpenCamera: openCamera,
                registerPostCreatedHandler: { handler in
                    homePostCreatedHandler = handler
                },
                homeViewModel: homeViewModel
            )
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.9), value: viewModel.isCameraOpen)
        .overlay(alignment: .leading) { leadingEdgeOverlay }
        .overlay(alignment: .center) { gestureBlocker }
        .environmentObject(profileRouter)
        .environmentObject(deepLinkManager)
        .sheet(item: $profileRouter.activeRoute) { route in
            NavigationStack {
                PublicProfileView(userId: route.userId, prefill: route.prefill)
                    .environmentObject(SupabaseManager.shared)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $deepLinkManager.activeHabitRoute) { route in
            HabitDetailViewFromDeepLink(habitId: route.habitId)
                .presentationDetents([.fraction(0.75), .large])
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            // Check for pending deep links from shield extension
            deepLinkManager.checkPendingShieldDeepLink()
        }
        // Gift Card Offer observers
        .onReceive(giftCardManager.$shouldShowEarlyMemberOffer) { shouldShow in
            if shouldShow && showGiftCardOffer == nil {
                showGiftCardOffer = .earlyMember
            }
        }
        .onReceive(giftCardManager.$shouldShowLimitedOffer) { shouldShow in
            if shouldShow && showGiftCardOffer == nil {
                showGiftCardOffer = .limitedOffer
            }
        }
        // Gift Card Offer popup overlay (covers entire screen including tab bar)
        .overlay {
            if let offerType = showGiftCardOffer {
                GiftCardOfferSheet(
                    offerType: offerType,
                    onDismiss: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            showGiftCardOffer = nil
                        }
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: showGiftCardOffer)
                .zIndex(100)
            }
        }
    }

    // MARK: - Subviews
    private var leadingEdgeOverlay: some View {
        Color.clear
            .frame(width: 28)
            .contentShape(Rectangle())
            .allowsHitTesting(viewModel.selectedTab == MainTab.home.rawValue && !viewModel.isCameraOpen)
            .gesture(
                DragGesture(minimumDistance: 15, coordinateSpace: .local)
                    .onChanged { value in
                        viewModel.handleHomeDragChanged(value, onPrepareCamera: cameraController.prepareSession)
                    }
                    .onEnded { value in
                        let width = UIScreen.main.bounds.width
                        let threshold = max(120, width * 0.25)
                        let shouldOpen = value.predictedEndTranslation.width > threshold || viewModel.dragOffset > threshold
                        let animation = shouldOpen ? Animation.spring(response: 0.3, dampingFraction: 0.9) : Animation.spring(response: 0.35, dampingFraction: 0.9)
                        withAnimation(animation) {
                            viewModel.completeHomeDrag(
                                shouldOpen: shouldOpen,
                                onStartCamera: cameraController.startSession,
                                onStopCamera: cameraController.stopSession
                            )
                        }
                    }
            )
    }

    private var gestureBlocker: some View {
        Group {
            if viewModel.isCapturingSwipe && viewModel.selectedTab == MainTab.home.rawValue {
                Color.clear
                    .contentShape(Rectangle())
                    .allowsHitTesting(true)
            }
        }
    }

    // MARK: - Actions
    private var selectedTabBinding: Binding<Int> {
        Binding(
            get: { viewModel.selectedTab },
            set: { newValue in
                let shouldAnimateClose = viewModel.isCameraOpen && newValue != MainTab.home.rawValue
                let update = {
                    viewModel.updateSelectedTab(newValue, onCloseCamera: cameraController.stopSession)
                }
                if shouldAnimateClose {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.9)) { update() }
                } else {
                    update()
                }
            }
        )
    }

    private func openCamera() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) {
            viewModel.openCamera(onStartCamera: cameraController.startSession)
        }
    }
}

extension MainTabView {
    private static func makeHomeViewModel() -> HomeViewModel {
        let supabase = SupabaseManager.shared
        return HomeViewModel(
            feedService: VisionFeedService(
                client: supabase.client,
                repository: supabase.repositoryRegistry.repository
            ) { SupabaseManager.shared.currentUser?.id },
            postsService: supabase.postsService,
            boostsService: BoostsService(client: supabase.client) { SupabaseManager.shared.currentUser?.id }
        )
    }
}

#Preview {
    MainTabView()
        .environmentObject(SupabaseManager.shared)
}
