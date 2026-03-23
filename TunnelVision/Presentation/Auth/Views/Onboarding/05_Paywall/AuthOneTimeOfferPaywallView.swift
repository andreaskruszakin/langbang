import SwiftUI
import Observation
import RevenueCat

/// Auth-only post-offer paywall shown after the one-time-offer pitch.
/// Uses direct product purchase for the intro annual SKU to avoid package ambiguity.
struct AuthOneTimeOfferPaywallView: View {
    @Environment(AuthFlowManager.self) private var authManager
    @State private var viewModel: AuthOneTimeOfferPaywallViewModel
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
    }

    private func headerSection(viewModel: AuthOneTimeOfferPaywallViewModel) -> some View {
        VStack(spacing: 8) {
            Text(viewModel.headlineText)
                .font(.title2.weight(.bold))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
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
                                stops: [
                                    .init(color: .white, location: 0),
                                    .init(color: .white.opacity(0.22), location: 0.78),
                                    .init(color: .white.opacity(0), location: 1)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 4, height: 288)
                }
                .padding(.top, 48)

                VStack(spacing: 0) {
                    timelineIcon(symbol: "lock.open.fill", style: .current)
                        .frame(height: 96)

                    timelineIcon(symbol: "bell.fill", style: .upcoming)
                        .frame(height: 96)

                    timelineIcon(symbol: "star.fill", style: .upcoming)
                        .frame(height: 96)
                }
            }
            .frame(width: 48)

            VStack(alignment: .leading, spacing: 0) {
                OfferTimelineText(
                    title: "Today: Get Instant Access",
                    subtitle: "Unlock AI Reflections, app blocking, and premium habit tools for free."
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
                .frame(height: 96, alignment: .top)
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
            pricingOptionsSection(viewModel: viewModel)

            HStack(spacing: 8) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)

                Text("NO PAYMENT DUE NOW")
                    .font(.footnote.weight(.black))
                    .foregroundStyle(.white.opacity(0.88))
                    .tracking(0.6)
            }
            .frame(maxWidth: .infinity)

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

            Text(disclosureText(viewModel))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white.opacity(0.62))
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

    private func disclosureText(_ viewModel: AuthOneTimeOfferPaywallViewModel) -> String {
        if isRunningPreview && !viewModel.productsLoaded {
            return "7 days free, then $29.99 per year ($2.50/mo)"
        }
        return viewModel.disclosureText(for: viewModel.selectedPlan)
    }

    private func pricingOptionsSection(viewModel: AuthOneTimeOfferPaywallViewModel) -> some View {
        HStack(spacing: 12) {
            pricingOptionCard(
                title: "Monthly",
                priceText: isRunningPreview && viewModel.displayPrice(for: .monthly) == PaywallPricingFallback.unavailable
                    ? "$4.99 / mo"
                    : "\(viewModel.pricePerMonth(for: .monthly)) / mo",
                isSelected: viewModel.selectedPlan == .monthly,
                badgeTitle: viewModel.trialBadgeTitle(for: .monthly),
                action: { viewModel.selectPlan(.monthly) }
            )

            pricingOptionCard(
                title: "Yearly",
                priceText: isRunningPreview && viewModel.yearlyPricePerMonthText == PaywallPricingFallback.unavailable
                    ? "$2.50 / mo"
                    : "\(viewModel.pricePerMonth(for: .yearly)) / mo",
                isSelected: viewModel.selectedPlan == .yearly,
                badgeTitle: isRunningPreview ? "7 DAYS FREE" : viewModel.trialBadgeTitle(for: .yearly),
                action: { viewModel.selectPlan(.yearly) }
            )
        }
        .frame(maxWidth: .infinity)
    }

    private func pricingOptionCard(
        title: String,
        priceText: String,
        isSelected: Bool,
        badgeTitle: String?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(.white.opacity(isSelected ? 0.08 : 0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(.white.opacity(isSelected ? 0.42 : 0.18), lineWidth: 1.5)
                    )

                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .allowsTightening(true)

                        Text(priceText)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white.opacity(0.82))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .allowsTightening(true)
                            .layoutPriority(1)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.leading, 18)
                .padding(.trailing, 54)
                .padding(.vertical, 22)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

                ZStack {
                    Circle()
                        .strokeBorder(.white.opacity(isSelected ? 0 : 0.4), lineWidth: 2)
                        .frame(width: 30, height: 30)

                    if isSelected {
                        Circle()
                            .fill(.white)
                            .frame(width: 30, height: 30)

                        Image(systemName: "checkmark")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.black)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .padding(.trailing, 18)

                if let badgeTitle {
                    Text(badgeTitle)
                        .font(.caption2.weight(.black))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(.white)
                        )
                        .offset(y: -14)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 108)
        }
        .buttonStyle(.plain)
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
        .font(.caption2)
        .multilineTextAlignment(.center)
        .padding(.bottom, 0)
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
