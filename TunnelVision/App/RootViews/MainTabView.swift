import SwiftUI
import Observation

struct MainTabView: View {
    // Note: We don't persist tab selection - always start on Habits tab
    private let factory: PresentationDependencyFactory
    @Environment(\.scenePhase) private var scenePhase
    @Environment(DeepLinkManager.self) private var deepLinkManager
    @Environment(GiftCardOfferManager.self) private var giftCardManager

    @State private var viewModel: MainTabViewModel
    @State private var profileRouter = ProfileRoutingManager()
    @State private var showGiftCardOffer: GiftCardOfferType?
    @State private var bannerViewModel: StreakBannerViewModel?
    @State private var hasTriggeredBanner = false

    private var isRunningPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    init(factory: PresentationDependencyFactory) {
        self.factory = factory
        // Always start on Habits tab on cold launch
        _viewModel = State(initialValue: MainTabViewModel(
            selectedTab: MainTab.habits.rawValue,
            authStore: factory.system.authStore
        ))
        
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
            _bannerViewModel = State(initialValue: nil)
        } else {
            _bannerViewModel = State(
                initialValue: StreakBannerViewModel(
                    loginStreakService: factory.userFacade.loginStreak,
                    authStore: factory.system.authStore,
                    analyticsService: factory.system.analyticsService
                )
            )
        }
    }

    var body: some View {
        @Bindable var profileRouter = profileRouter
        @Bindable var deepLinkManager = deepLinkManager
        MainTabScaffold(
            factory: factory,
            selectedTab: selectedTabBinding,
            profileIcon: {
                ProfileTabIcon(
                    userId: viewModel.currentUserAvatarInfo?.id,
                    fallbackURL: viewModel.currentUserAvatarInfo?.url,
                    size: .xs
                )
            }
        )
        .environment(profileRouter)
        .sheet(item: $profileRouter.activeRoute) { route in
            PublicProfileView(
                userId: route.userId,
                prefill: route.prefill,
                factory: factory
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $deepLinkManager.activeHabitRoute) { route in
            HabitDetailViewFromDeepLink(habitId: route.habitId, factory: factory)
                .presentationDetents([.fraction(0.75), .large])
                .presentationDragIndicator(.visible)
        }
        .onChange(of: deepLinkManager.activeFriendInviteRoute, initial: true) { _, route in
            guard route != nil else { return }
            viewModel.selectedTab = MainTab.leaderboard.rawValue
        }
        .onChange(of: deepLinkManager.activeUnlockRequestComposerRoute, initial: true) { _, route in
            guard route != nil else { return }
            viewModel.selectedTab = MainTab.limits.rawValue
        }
        .onChange(of: deepLinkManager.activeUnlockRequestDetailRoute, initial: true) { _, route in
            guard route != nil else { return }
            viewModel.selectedTab = MainTab.limits.rawValue
        }
        .onAppear {
            // Check for pending deep links from shield extension
            deepLinkManager.checkPendingShieldDeepLink()
            if giftCardManager.shouldRequestReview {
                presentNativeReviewPrompt()
            }
        }
        .task {
            guard !isRunningPreview else { return }
            guard viewModel.selectedTab == MainTab.habits.rawValue else { return }
            guard let bannerViewModel else { return }
            guard !hasTriggeredBanner else { return }
            hasTriggeredBanner = true
            bannerViewModel.handleAppOpen()
        }
        .onChange(of: viewModel.selectedTab) { _, newTab in
            guard !isRunningPreview else { return }
            guard newTab == MainTab.habits.rawValue else { return }
            guard let bannerViewModel else { return }
            hasTriggeredBanner = true
            bannerViewModel.handleAppOpen()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard !isRunningPreview else { return }
            guard newPhase == .active else { return }
            deepLinkManager.checkPendingShieldDeepLink()
            if giftCardManager.shouldRequestReview {
                presentNativeReviewPrompt()
            }
            guard viewModel.selectedTab == MainTab.habits.rawValue else { return }
            guard let bannerViewModel else { return }
            bannerViewModel.handleAppOpen()
        }
        // Gift Card Offer observers
        .onChange(of: giftCardManager.shouldShowEarlyMemberOffer, initial: true) { _, shouldShow in
            if shouldShow && showGiftCardOffer == nil {
                showGiftCardOffer = .earlyMember
            }
        }
        .onChange(of: giftCardManager.shouldShowLimitedOffer, initial: true) { _, shouldShow in
            if shouldShow && showGiftCardOffer == nil {
                showGiftCardOffer = .limitedOffer
            }
        }
        .onChange(of: giftCardManager.shouldRequestReview, initial: true) { _, shouldRequest in
            #if DEBUG
            print("📣 [ReviewPrompt] shouldRequestReview changed -> \(shouldRequest)")
            #endif
            guard shouldRequest else { return }
            presentNativeReviewPrompt()
        }
        .overlay(alignment: .top) {
            if viewModel.selectedTab == MainTab.habits.rawValue,
               let bannerViewModel,
               bannerViewModel.isPresented {
                StreakBannerView(viewModel: bannerViewModel)
            }
        }
        // Gift Card Offer popup overlay (covers entire screen including tab bar)
        .overlay {
            if let offerType = showGiftCardOffer {
                GiftCardOfferSheet(
                    offerType: offerType,
                    subscriptionManager: factory.system.subscriptionManager,
                    subscriptionStatusProvider: factory.system.subscriptionStatusProvider,
                    subscriptionStorefront: factory.system.subscriptionStorefront,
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

    // MARK: - Bindings
    
    private var selectedTabBinding: Binding<Int> {
        Binding(
            get: { viewModel.selectedTab },
            set: { newValue in
                viewModel.selectedTab = newValue
            }
        )
    }

    private func presentNativeReviewPrompt() {
        guard !isRunningPreview else { return }
        Task { @MainActor in
            // Avoid triggering right on the tap frame; request after UX settles.
            try? await Task.sleep(for: .seconds(1.2))
            guard giftCardManager.shouldRequestReview else { return }
            #if DEBUG
            print("🕒 [ReviewPrompt] Attempting native review request after delay")
            #endif
            let requested = AppShareHelper.rateApp()
            #if DEBUG
            print("📬 [ReviewPrompt] rateApp returned \(requested)")
            #endif
            if requested {
                giftCardManager.markReviewPromptHandled()
            }
        }
    }
}

#Preview {
    let factory = MockAppContainer()
    MainTabView(factory: factory)
        .withAppContainer(factory)
}
