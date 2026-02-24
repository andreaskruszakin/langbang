import SwiftUI
import Observation
import RevenueCat

/// Auth-only post-offer paywall shown after the one-time-offer pitch.
/// Uses direct product purchase for the intro annual SKU to avoid package ambiguity.
struct AuthOneTimeOfferPaywallView: View {
    @Environment(AuthFlowManager.self) private var authManager
    @State private var viewModel: AuthOneTimeOfferPaywallViewModel
    @State private var showExitOfferSheet = false
    private let freeTrialHighlight = LinearGradient(
        colors: [
            .white,
            Color(red: 0.82, green: 0.94, blue: 1),
            Color(red: 0.52, green: 0.85, blue: 1)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
    private let isRunningPreview = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"

    @MainActor
    init(factory: PresentationDependencyFactory) {
        _viewModel = State(initialValue: AuthOneTimeOfferPaywallViewModel(
            subscriptionManager: factory.system.subscriptionManager,
            subscriptionStatusProvider: factory.system.subscriptionStatusProvider,
            analyticsService: factory.system.analyticsService
        ))
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack {
            ZStack {
                FluidAuroraBackground()

                VStack(spacing: 0) {
                    headerSection(viewModel: viewModel)
                        .padding(.horizontal, 24)
                        .padding(.top, 16)
                        .padding(.bottom, 24)

                    timelineSection(viewModel: viewModel)
                        .padding(.horizontal, 20)

                    Spacer(minLength: 16)

                    offerContent(viewModel: viewModel)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 24)
                }
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { viewModel.restorePurchases() }) {
                        if viewModel.isLoading {
                            InlineLoadingView(tint: .gray)
                        } else {
                            Text("Restore")
                                .font(.subheadline)
                                .foregroundStyle(.gray)
                        }
                    }
                    .disabled(viewModel.isLoading || viewModel.isPurchasing)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showExitOfferSheet = true }) {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.gray)
                    }
                    .disabled(viewModel.isPurchasing)
                }
            }
        }
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(viewModel.isPurchasing)
        .onAppear {
            Purchases.shared.attribution.setAttributes([
                "last_custom_paywall_context": "auth_one_time_offer",
                "custom_paywall_visible": "true"
            ])
            viewModel.trackPaywallViewed()
            viewModel.loadProductsIfNeeded()
        }
        .onDisappear {
            Purchases.shared.attribution.setAttributes([
                "custom_paywall_visible": "false"
            ])
            viewModel.trackPaywallClosed()
        }
        .onChange(of: viewModel.purchaseSuccess) { _, success in
            if success {
                authManager.continueOnboarding()
            }
        }
        .sheet(isPresented: $showExitOfferSheet) {
            exitOfferSheet(viewModel: viewModel)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    private func headerSection(viewModel: AuthOneTimeOfferPaywallViewModel) -> some View {
        VStack(spacing: 8) {
            Text(viewModel.topBadgeText)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.gray)

            Text(viewModel.headlineText)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
    }

    private func timelineSection(viewModel: AuthOneTimeOfferPaywallViewModel) -> some View {
        HStack(alignment: .top, spacing: 20) {
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.white, .white.opacity(0.14)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 4, height: 276)
                }
                .padding(.top, 24)

                VStack(spacing: 0) {
                    timelineIcon(symbol: "checkmark", style: .completed)
                        .frame(height: 84)

                    timelineIcon(symbol: "lock.open.fill", style: .current)
                        .frame(height: 96)

                    timelineIcon(symbol: "bell.fill", style: .upcoming)
                        .frame(height: 96)

                    timelineIcon(symbol: "star.fill", style: .upcoming)
                        .frame(height: 82)
                }
            }
            .frame(width: 48)

            VStack(alignment: .leading, spacing: 0) {
                OfferTimelineText(
                    title: "Install the app",
                    subtitle: "You successfully created your profile.",
                    isCompleted: true
                )
                .frame(height: 84, alignment: .top)

                OfferTimelineText(
                    title: "Today: Get Instant Access",
                    subtitle: "Unlock AI Reflections, app blocking, and premium habit tools right away."
                )
                .frame(height: 96, alignment: .top)

                OfferTimelineText(
                    title: trialReminderTitle(viewModel),
                    subtitle: trialReminderSubtitle(viewModel)
                )
                .frame(height: 96, alignment: .top)

                OfferTimelineText(
                    title: billingStepTitle(viewModel),
                    subtitle: billingStepSubtitle(viewModel)
                )
                .frame(height: 82, alignment: .top)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func trialReminderTitle(_ viewModel: AuthOneTimeOfferPaywallViewModel) -> String {
        "Day 5: Trial Reminder"
    }

    private func trialReminderSubtitle(_ viewModel: AuthOneTimeOfferPaywallViewModel) -> String {
        "We’ll send you a notification. Cancel anytime in just 15 seconds."
    }

    private func billingStepTitle(_ viewModel: AuthOneTimeOfferPaywallViewModel) -> String {
        "Day 7: Trial Ends"
    }

    private func billingStepSubtitle(_ viewModel: AuthOneTimeOfferPaywallViewModel) -> String {
        if let trialEndDate = viewModel.trialEndDateText {
            return "Your subscription will start on \(trialEndDate)."
        }
        return "Your subscription will start after your free trial ends."
    }

    private func timelineIcon(symbol: String, style: OfferTimelineIconStyle) -> some View {
        Circle()
            .fill(style.backgroundColor)
            .frame(width: 48, height: 48)
            .overlay {
                Image(systemName: symbol)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(style.foregroundColor)
            }
    }

    @ViewBuilder
    private func offerContent(viewModel: AuthOneTimeOfferPaywallViewModel) -> some View {
        VStack(spacing: 14) {
            pricingSummary(viewModel: viewModel)

            ActionButton(
                title: viewModel.ctaTitle,
                style: .blue,
                isLoading: viewModel.isPurchasing,
                isDisabled: ctaDisabled(for: viewModel),
                enableHaptics: false,
                tintColor: .blue,
                foregroundColor: .white
            ) {
                ctaAction(for: viewModel)
            }

            Text(viewModel.offerFootnoteText)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.orange)
                .multilineTextAlignment(.center)

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }

            legalLinks
        }
        .padding(.top, 6)
        .frame(maxWidth: .infinity)
    }

    private func pricingSummary(viewModel: AuthOneTimeOfferPaywallViewModel) -> some View {
        let fallbackDiscountedPrice = "$69.99"
        let fallbackOriginalPrice = "US$ 139.98"
        let fallbackSavings = "save 50%"

        let discountedPrice = (isRunningPreview && viewModel.yearlyPriceText == PaywallPricingFallback.unavailable)
            ? fallbackDiscountedPrice
            : viewModel.yearlyPriceText
        let originalPrice = viewModel.originalYearlyPriceText ?? (isRunningPreview ? fallbackOriginalPrice : nil)
        let savings = viewModel.savingsText ?? (isRunningPreview ? fallbackSavings : nil)

        return VStack(spacing: 2) {
            Text("Unlimited free access for 7 days, then")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)

            if let originalPrice, let savings {
                (
                    Text(originalPrice)
                        .foregroundStyle(.gray)
                        .strikethrough()
                    + Text(" ")
                    + Text(discountedPrice)
                        .foregroundStyle(freeTrialHighlight)
                    + Text(" per year (\(savings))")
                        .foregroundStyle(.white)
                )
                .font(.headline.weight(.bold))
            } else {
                (
                    Text(discountedPrice)
                        .foregroundStyle(freeTrialHighlight)
                    + Text(" per year")
                        .foregroundStyle(.white)
                )
                .font(.headline.weight(.bold))
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var legalLinks: some View {
        VStack(spacing: 2) {
            Text("By continuing, you agree to")
                .foregroundStyle(.white)

            HStack(spacing: 4) {
                Link("Terms of Use", destination: PaywallLegalLinks.termsOfUse)

                Text("and")
                    .foregroundStyle(.white)

                Link("Privacy Policy", destination: PaywallLegalLinks.privacyPolicy)
            }
            .tint(.gray)
        }
        .font(.caption)
        .multilineTextAlignment(.center)
        .padding(.top, 2)
        .padding(.bottom, 12)
    }

    private func ctaDisabled(for viewModel: AuthOneTimeOfferPaywallViewModel) -> Bool {
        if viewModel.hasActiveSubscription {
            return viewModel.isPurchasing
        }
        if viewModel.isLoading && !viewModel.productsLoaded {
            return true
        }
        return viewModel.isPurchasing || !viewModel.canPurchase
    }

    private func ctaAction(for viewModel: AuthOneTimeOfferPaywallViewModel) {
        if viewModel.hasActiveSubscription {
            authManager.continueOnboarding()
            return
        }
        viewModel.purchase()
    }

    private func exitOfferButtonTitle(for viewModel: AuthOneTimeOfferPaywallViewModel) -> String {
        if let duration = viewModel.monthlyTrialDurationText {
            return "Redeem \(duration) for free"
        }
        return "Switch to monthly plan"
    }

    private func yearlyAnchorPriceText(for viewModel: AuthOneTimeOfferPaywallViewModel) -> String {
        viewModel.originalYearlyPriceText ?? viewModel.yearlyPriceText
    }

    private func exitOfferSheet(viewModel: AuthOneTimeOfferPaywallViewModel) -> some View {
        ZStack {
            Color(white: 0.08)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    Spacer()
                    Button {
                        showExitOfferSheet = false
                    } label: {
                        Image(systemName: "xmark")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .buttonStyle(.plain)
                }

                VStack(spacing: 8) {
                    Text("Not ready for a year?")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    Text("We get it. Try a monthly plan instead.")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.white.opacity(0.9))
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 8) {
                    Text("Monthly Plan")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)

                    Spacer(minLength: 8)

                    Text("\(yearlyAnchorPriceText(for: viewModel))/year")
                        .font(.footnote)
                        .foregroundStyle(.gray)
                        .strikethrough()

                    Text("\(viewModel.monthlyPriceText) / month")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white.opacity(0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )

                HStack(spacing: 10) {
                    Image(systemName: "checkmark")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                    Text("No payment due now!")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(.horizontal, 4)

                ActionButton(
                    title: exitOfferButtonTitle(for: viewModel),
                    style: .blue,
                    isLoading: viewModel.isPurchasing,
                    isDisabled: !viewModel.canPurchaseMonthly || viewModel.isPurchasing,
                    enableHaptics: false,
                    tintColor: .blue,
                    foregroundColor: .white
                ) {
                    showExitOfferSheet = false
                    viewModel.purchaseMonthly()
                }

                Button {
                    showExitOfferSheet = false
                    authManager.skipOnboardingStep()
                } label: {
                    Text("No thanks")
                        .font(.title3.weight(.medium))
                        .underline()
                        .foregroundStyle(.white.opacity(0.9))
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 20)
        }
    }
}

private enum PaywallLegalLinks {
    static let termsOfUse = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyPolicy = URL(string: "https://tunnelvision-one.notion.site/privacy")!
}

private enum OfferTimelineIconStyle {
    case completed
    case current
    case upcoming

    var backgroundColor: Color {
        switch self {
        case .completed:
            return .white
        case .current:
            return .white
        case .upcoming:
            return Color(white: 0.15)
        }
    }

    var foregroundColor: Color {
        switch self {
        case .completed:
            return .black
        case .current:
            return .black
        case .upcoming:
            return .white
        }
    }
}

private struct OfferTimelineText: View {
    let title: String
    let subtitle: String
    var isCompleted: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)
                .strikethrough(isCompleted, color: .white)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.gray)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 12)
    }
}

#Preview {
    let deps = MockAppContainer()
    AuthOneTimeOfferPaywallView(factory: deps)
        .withAppContainer(deps)
}
