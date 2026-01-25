import SwiftUI

struct MainTabView: View {
    // Note: We don't persist tab selection - always start on Habits tab
    private let dependencies: AppDependencies
    @EnvironmentObject private var authStore: AuthStore
    @EnvironmentObject private var deepLinkManager: DeepLinkManager
    @EnvironmentObject private var giftCardManager: GiftCardOfferManager

    @StateObject private var viewModel: MainTabViewModel
    @StateObject private var profileRouter = ProfileRoutingManager()
    @State private var showGiftCardOffer: GiftCardOfferType?

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        // Always start on Habits tab on cold launch
        _viewModel = StateObject(wrappedValue: MainTabViewModel(selectedTab: MainTab.habits.rawValue))
    }

    var body: some View {
        MainTabScaffold(
            dependencies: dependencies,
            selectedTab: selectedTabBinding,
            profileIcon: {
                ProfileTabIcon(
                    userId: authStore.userProfile?.id,
                    fallbackURL: authStore.userProfile?.profileImageUrl,
                    size: .xs
                )
            }
        )
        .environmentObject(profileRouter)
        .sheet(item: $profileRouter.activeRoute) { route in
            NavigationStack {
                PublicProfileView(
                    userId: route.userId,
                    prefill: route.prefill,
                    dependencies: dependencies
                )
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $deepLinkManager.activeHabitRoute) { route in
            HabitDetailViewFromDeepLink(habitId: route.habitId, dependencies: dependencies)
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
                    subscriptionManager: dependencies.subscriptionManager,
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
}

#Preview {
    let deps = AppDependencies()
    return MainTabView(dependencies: deps)
        .withAppDependencies(deps)
}
