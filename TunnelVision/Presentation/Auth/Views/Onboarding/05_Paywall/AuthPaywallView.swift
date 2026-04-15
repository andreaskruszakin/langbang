import SwiftUI
import Observation

// MARK: - Links

private enum AuthPaywallLinks {
    static let termsOfUse = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyPolicy = URL(string: "https://tunnelvision-one.notion.site/privacy")!
    static let manageSubscriptions = URL(string: "https://apps.apple.com/account/subscriptions")!
}

// MARK: - View

struct AuthPaywallView: View {
    @Environment(AuthFlowManager.self) private var authManager
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    @State private var viewModel: PaywallViewModel

    private let isOnboarding: Bool
    private let previewDisplayName: String?
    private let isRunningPreview = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    private let highlightStyle = LinearGradient(
        stops: [
            .init(color: Color(red: 0.42, green: 0.86, blue: 1.0), location: 0.0),
            .init(color: Color(red: 0.75, green: 0.94, blue: 1.0), location: 1.0)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    @MainActor
    init(factory: PresentationDependencyFactory, isOnboarding: Bool = false, previewDisplayName: String? = nil) {
        _viewModel = State(initialValue: factory.paywall.makePaywallViewModel())
        self.isOnboarding = isOnboarding
        self.previewDisplayName = previewDisplayName
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack {
            ZStack {
                Color.black
                    .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 52) {
                        AuthPaywallHeroSection(
                            displayName: previewDisplayName ?? displayName,
                            highlightStyle: highlightStyle
                        )

                        AuthPaywallValuePill(
                            text: valuePillText,
                            usesCoffeeAsset: viewModel.selectedPlan == .yearly
                        )

                        AuthPaywallPricingSection(
                            monthlyPriceText: monthlyPriceText(viewModel),
                            monthlySubtitleText: viewModel.pricingSubtitle(for: .monthly),
                            yearlyPriceText: yearlyPriceText(viewModel),
                            yearlySubtitleText: viewModel.pricingSubtitle(for: .yearly),
                            yearlyBadgeText: viewModel.selectedPlan == .yearly ? yearlyBadgeText(viewModel) : nil,
                            selectedPlan: viewModel.selectedPlan,
                            onSelectPlan: selectPlan,
                            onRestore: { viewModel.restorePurchases() }
                        )

                        AuthPaywallSocialProofSection()
                            .padding(.horizontal, -24)
                        AuthPaywallComparisonSection()

                        AuthPaywallSecondaryPricingSection(
                            monthlyPriceText: monthlyPriceText(viewModel),
                            monthlySubtitleText: viewModel.pricingSubtitle(for: .monthly),
                            yearlyPriceText: yearlyPriceText(viewModel),
                            yearlySubtitleText: viewModel.pricingSubtitle(for: .yearly),
                            yearlyBadgeText: viewModel.selectedPlan == .yearly ? yearlyBadgeText(viewModel) : nil,
                            selectedPlan: viewModel.selectedPlan,
                            onSelectPlan: selectPlan,
                            onRestore: { viewModel.restorePurchases() }
                        )

                        AuthPaywallFoundersSection()
                            .padding(.horizontal, -24)
                        AuthPaywallFAQSection()

                        AuthPaywallLegalSection(
                            legalDescription: viewModel.onboardingLegalDescription(
                                monthlyPriceText: monthlyPriceText(viewModel),
                                yearlyPriceText: yearlyPriceText(viewModel)
                            ),
                            termsURL: AuthPaywallLinks.termsOfUse,
                            privacyURL: AuthPaywallLinks.privacyPolicy
                        )
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .padding(.bottom, 260)
                }

                if isOnboarding {
                    VStack {
                        HStack {
                            Spacer()
                            laterButton
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, -40)

                        Spacer()
                    }
                }

                VStack {
                    Spacer()
                    AuthPaywallCTADock(
                        title: ctaTitle(viewModel),
                        subtitle: nil,
                        trialNoticeText: ctaNoticeText(viewModel),
                        trialNoticeIcon: isOnboarding ? "bell.fill" : "checkmark.circle.fill",
                        isLoading: viewModel.isPurchasing,
                        isDisabled: ctaDisabled(viewModel),
                        errorMessage: paywallErrorMessage(viewModel),
                        onTap: ctaAction(viewModel)
                    )
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                if !isOnboarding {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        .accessibilityLabel("Close")
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            viewModel.handlePaywallPresented(context: "auth_onboarding")
        }
        .onDisappear {
            viewModel.handlePaywallDismissed()
        }
        .onChange(of: viewModel.purchaseSuccess) { _, success in
            guard success else { return }
            if isOnboarding {
                authManager.continueOnboarding()
            } else {
                dismiss()
            }
        }
        .onChange(of: viewModel.errorMessage) { _, newValue in
            if newValue == "No purchases to restore" {
                viewModel.errorMessage = nil
            }
        }
    }
}

// MARK: - Derived State

private extension AuthPaywallView {
    var laterButton: some View {
        Button("Later") {
            authManager.skipOnboardingStep()
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white.opacity(0.4))
        .disabled(viewModel.isPurchasing)
    }

    var displayName: String? {
        let trimmed = authManager.sessionData.username?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty {
            return trimmed
        }
        if isRunningPreview {
            return "David"
        }
        return nil
    }

    var valuePillText: String {
        viewModel.selectedPlan == .monthly
            ? "For the price of a sandwich"
            : "For the price of a coffee"
    }

    func selectPlan(_ plan: PaywallViewModel.PricingPlan) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            viewModel.selectPlan(plan)
        }
    }

    func monthlyPriceText(_ viewModel: PaywallViewModel) -> String {
        let price = viewModel.displayPrice(for: .monthly)
        guard price != PaywallPricingFallback.unavailable else { return "-- / month" }
        return "\(price)/month"
    }

    func yearlyPriceText(_ viewModel: PaywallViewModel) -> String {
        let price = viewModel.displayPrice(for: .yearly)
        guard price != PaywallPricingFallback.unavailable else { return "-- / year" }
        return "\(price)/year"
    }

    func yearlyBadgeText(_ viewModel: PaywallViewModel) -> String? {
        let monthly = viewModel.pricePerMonth(for: .yearly)
        guard monthly != PaywallPricingFallback.unavailable else { return nil }
        return "\(monthly)/month"
    }

    func ctaDisabled(_ viewModel: PaywallViewModel) -> Bool {
        if viewModel.hasActiveSubscription {
            return viewModel.isPurchasing
        }
        return viewModel.isPurchasing || !viewModel.canPurchaseSelectedPlan
    }

    func paywallErrorMessage(_ viewModel: PaywallViewModel) -> String? {
        guard viewModel.errorMessage != "No purchases to restore" else { return nil }
        return viewModel.errorMessage
    }

    func ctaAction(_ viewModel: PaywallViewModel) -> () -> Void {
        {
            if viewModel.hasActiveSubscription {
                openURL(AuthPaywallLinks.manageSubscriptions)
            } else {
                viewModel.continueAction()
            }
        }
    }

    func ctaTitle(_ viewModel: PaywallViewModel) -> String {
        if isOnboarding {
            return viewModel.ctaTitle(for: viewModel.selectedPlan)
        }
        if viewModel.hasActiveSubscription {
            return "Manage subscription"
        }
        if viewModel.isLoading && !viewModel.productsLoaded {
            return "Loading options..."
        }
        return "Subscribe now"
    }

    func ctaNoticeText(_ viewModel: PaywallViewModel) -> String? {
        guard !viewModel.hasActiveSubscription else { return nil }
        if isOnboarding {
            return viewModel.trialNoticeText(for: viewModel.selectedPlan)
        }
        return "No commitment – Cancel anytime!"
    }
}

#Preview("Onboarding") {
    let factory = MockAppContainer()
    AuthPaywallView(factory: factory, isOnboarding: true, previewDisplayName: "David")
        .withAppContainer(factory)
}

#Preview("In-app") {
    let factory = MockAppContainer()
    AuthPaywallView(factory: factory, isOnboarding: false, previewDisplayName: "David")
        .withAppContainer(factory)
}
