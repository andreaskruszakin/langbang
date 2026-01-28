import SwiftUI
import Observation

// MARK: - Legal Links

private enum PaywallLegalLinks {
    static let termsOfUse = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyPolicy = URL(string: "https://tunnelvision-one.notion.site/privacy")!
}

// MARK: - Paywall Pricing View

struct PaywallPricingView: View {
    
    // MARK: - Properties
    
    @Bindable var viewModel: PaywallViewModel
    @Binding var selectedPlan: PaywallViewModel.PricingPlan
    let onContinue: () -> Void
    let onDismiss: (() -> Void)?
    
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
            Text("Try Free For 7 Days")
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
            isDisabled: viewModel.isPurchasing,
            tintColor: .blue,
            foregroundColor: .white,
            action: onContinue
        )
        .padding(.top, 8)
    }
    
    /// Dynamic CTA button title based on trial availability
    private var ctaButtonTitle: String {
        // Free trial messaging
        "Start Free Trial"
    }
    
    private var footerSection: some View {
        HStack(spacing: 4) {
            Image(systemName: "checkmark")
                .font(.caption)
            Text("No payment due now!")
                .font(.caption)
        }
        .foregroundStyle(.gray)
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
    
    /// Right side price text with "/month" suffix
    private var rightPriceText: String {
        "\(viewModel.pricePerMonth(for: plan))/month"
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
                        
                        // Only show period text for yearly plan
                        if plan == .yearly {
                        Text(viewModel.periodText(for: plan))
                            .font(.subheadline)
                            .foregroundStyle(.gray)
                        }
                    }
                    
                    Spacer()
                    
                    // Right side: Price/month + trial text
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(rightPriceText)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                        
                        Text(plan.trialText)
                            .font(.subheadline)
                            .foregroundStyle(.gray)
                    }
                }
                .padding()
                .frame(height: 72)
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

struct PaywallPricingView_Previews: PreviewProvider {
    static var previews: some View {
        let deps = AppDependencies()
        ZStack {
            Color.black.edgesIgnoringSafeArea(.all)
            PaywallPricingView(
                viewModel: PaywallViewModel(
                    subscriptionManager: deps.subscriptionManager,
                    subscriptionStatusProvider: deps.subscriptionStatusProvider
                ),
                selectedPlan: .constant(.yearly),
                onContinue: {}
            )
            .withAppDependencies(deps)
        }
    }
}
