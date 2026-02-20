import SwiftUI
import Observation

// MARK: - Legal Links

private enum PaywallLegalLinks {
    static let termsOfUse = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyPolicy = URL(string: "https://tunnelvision-one.notion.site/privacy")!
    static let manageSubscriptions = URL(string: "https://apps.apple.com/account/subscriptions")!
}

// MARK: - Paywall Pricing View

struct PaywallPricingView: View {
    
    // MARK: - Properties
    
    @Bindable var viewModel: PaywallViewModel
    @Binding var selectedPlan: PaywallViewModel.PricingPlan
    let onContinue: () -> Void
    let onDismiss: (() -> Void)?
    @Environment(\.openURL) private var openURL
    
    init(
        viewModel: PaywallViewModel,
        selectedPlan: Binding<PaywallViewModel.PricingPlan>,
        onContinue: @escaping () -> Void,
        onDismiss: (() -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self._selectedPlan = selectedPlan
        self.onContinue = onContinue
        self.onDismiss = onDismiss
    }
    
    // MARK: - Body
    
    var body: some View {
        VStack(spacing: 16) {
            // Header Info
            headerSection
            
            // Loading State - show shimmer only on initial load
            if viewModel.isLoading && !viewModel.productsLoaded {
                loadingSection
            } else {
                // Always show pricing options (with placeholders if needed)
                pricingOptionsSection
            }
            
            // CTA Button
            ctaButton
            
            // Error message (if any) - subtle, below button
            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }
            
            // Footer
            footerSection
            
            // Legal links (required by App Store)
            legalLinksView
        }
        .padding([.horizontal, .vertical])
        .frame(maxWidth: .infinity)
        .background(DSColors.surfaceSecondary)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32))
        .alert("Purchase Successful!", isPresented: $viewModel.purchaseSuccess) {
            Button("OK") {
                onDismiss?()
            }
        } message: {
            Text("Thank you for subscribing to TunnelVision Premium!")
        }
    }
    
    // MARK: - Sections
    
    private var headerSection: some View {
        VStack(spacing: 4) {
            Text(headerTitle)
                .font(.headline)
                .foregroundStyle(.white)
            
            Text(viewModel.priceHeaderText(for: selectedPlan))
                .font(.subheadline)
                .foregroundStyle(.gray)
            
            Text("+ share with up to 5 family members")
                .font(.caption)
                .foregroundStyle(.gray)
        }
        .padding(.bottom, 8)
    }
    
    private var loadingSection: some View {
        LoadingView(message: "Loading prices...")
            .frame(height: 160)
    }
    
    
    private var pricingOptionsSection: some View {
        VStack(spacing: 12) {
            PricingOptionRow(
                viewModel: viewModel,
                plan: .yearly,
                isSelected: selectedPlan == .yearly,
                isPopular: true,
                action: { selectedPlan = .yearly }
            )
            
            PricingOptionRow(
                viewModel: viewModel,
                plan: .monthly,
                isSelected: selectedPlan == .monthly,
                isPopular: false,
                action: { selectedPlan = .monthly }
            )
        }
    }
    
    private var ctaButton: some View {
        ActionButton(
            title: ctaButtonTitle,
            style: .blue,
            isLoading: viewModel.isPurchasing,
            isDisabled: ctaButtonDisabled,
            enableHaptics: false,
            tintColor: .blue,
            foregroundColor: .white,
            action: ctaButtonAction
        )
        .padding(.top, 8)
    }
    
    /// Dynamic CTA button title based on trial availability
    private var ctaButtonTitle: String {
        if viewModel.hasActiveSubscription {
            return "Manage Subscription"
        }
        if !viewModel.productsLoaded {
            return "Start Free Trial"
        }

        return viewModel.hasFreeTrial(for: selectedPlan) ? "Start Free Trial" : "Subscribe"
    }

    private var headerTitle: String {
        if !viewModel.productsLoaded {
            return "Try Free For 7 Days"
        }
        return viewModel.hasFreeTrial(for: selectedPlan)
            ? "Try Free For 7 Days"
            : "Unlock Premium"
    }
    
    private var ctaButtonDisabled: Bool {
        if viewModel.hasActiveSubscription {
            return viewModel.isPurchasing
        }
        
        return viewModel.isPurchasing || !viewModel.canPurchaseSelectedPlan
    }
    
    private func ctaButtonAction() {
        if viewModel.hasActiveSubscription {
            openURL(PaywallLegalLinks.manageSubscriptions)
            return
        }
        
        onContinue()
    }
    
    private var footerSection: some View {
        Text(viewModel.billingDisclosureText(for: selectedPlan))
            .font(.caption2)
            .foregroundStyle(.gray)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }
    
    private var legalLinksView: some View {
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
    
}

// MARK: - Pricing Option Row

private struct PricingOptionRow: View {
    @Bindable var viewModel: PaywallViewModel
    let plan: PaywallViewModel.PricingPlan
    let isSelected: Bool
    let isPopular: Bool
    let action: () -> Void
    
    private var billedAmountText: String {
        viewModel.periodText(for: plan)
    }
    
    private var billingDetailText: String {
        if plan == .yearly {
            return "Billed annually (\(viewModel.pricePerMonth(for: .yearly))/month)"
        }
        return "Billed monthly"
    }
    
    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                // Main Box
                HStack {
                    // Left side: Title + period (only for yearly)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(plan.title)
                            .font(.headline)
                            .foregroundStyle(.white)
                        
                        Text(billingDetailText)
                            .font(.caption)
                            .foregroundStyle(.gray)
                    }
                    
                    Spacer()
                    
                    // Right side: Billed amount + trial text
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(billedAmountText)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                        
                        Text(viewModel.trialLabel(for: plan) ?? (viewModel.productsLoaded ? "Standard price" : "7 days free"))
                            .font(.caption)
                            .foregroundStyle(.gray)
                    }
                }
                .padding()
                .frame(minHeight: 72)
                .background(Color.white.opacity(0.05))
                .clipShape(.rect(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(isSelected ? Color.white : Color.clear, lineWidth: 2)
                )
                
                // Popular Badge
                if isPopular {
                    Text("MOST POPULAR")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.white)
                        .clipShape(.rect(cornerRadius: 8))
                        .offset(x: -12, y: -10)
                }
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Preview

#Preview {
    let factory = MockAppContainer()
    ZStack {
        Color.black.edgesIgnoringSafeArea(.all)
        PaywallPricingView(
            viewModel: factory.paywall.makePaywallViewModel(),
            selectedPlan: .constant(.yearly),
            onContinue: {}
        )
        .withAppContainer(factory)
    }
}
