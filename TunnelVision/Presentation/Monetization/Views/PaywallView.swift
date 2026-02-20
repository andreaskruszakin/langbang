import SwiftUI
import Observation
import RevenueCat

// MARK: - Paywall Context

/// Context for why the paywall was triggered - enables context-aware messaging
enum PaywallContext {
    case habitLimit
    case visionLimit
    case habitReflections
    case scheduleAppBlocking
    case generic
    
    var headline: String {
        switch self {
        case .habitLimit:
            return "You've reached your\n3 habit limit"
        case .visionLimit:
            return "You've reached your\n1 vision limit"
        case .habitReflections:
            return "AI Reflections are a\nPremium feature"
        case .scheduleAppBlocking:
            return "Scheduled app blocking requires Premium"
        case .generic:
            return "Start Free and achieve your\ngoals 3.2x faster"
        }
    }
    
    var subtitle: String {
        switch self {
        case .habitLimit:
            return "Start your free trial for unlimited habits."
        case .visionLimit:
            return "Start your free trial for unlimited visions and goals."
        case .habitReflections:
            return "Unlock unlimited reflection history and deeper AI coaching."
        case .scheduleAppBlocking:
            return "Start your free trial to automate focus sessions with app blocking."
        case .generic:
            return "Unlock premium features to supercharge your habit journey."
        }
    }

    var analyticsValue: String {
        switch self {
        case .habitLimit:
            return "habit_limit"
        case .visionLimit:
            return "vision_limit"
        case .habitReflections:
            return "habit_reflections"
        case .scheduleAppBlocking:
            return "schedule_app_blocking"
        case .generic:
            return "generic"
        }
    }
}

// MARK: - Paywall View

struct PaywallView: View {
    
    // MARK: - Properties
    
    let context: PaywallContext
    @State private var viewModel: PaywallViewModel
    @Environment(\.dismiss) private var dismiss
    
    @MainActor
    init(
        context: PaywallContext = .generic,
        factory: PresentationDependencyFactory
    ) {
        self.context = context
        _viewModel = State(initialValue: factory.paywall.makePaywallViewModel())
    }
    
    // MARK: - Body
    
    var body: some View {
        @Bindable var viewModel = viewModel
        NavigationStack {
            ZStack {
                Color.black.edgesIgnoringSafeArea(.all)
                
                VStack(spacing: 0) {
                    // Timeline
                    ScrollView {
                        PaywallTimelineView(context: context)
                            .padding(.top, 8)
                        
                        PaywallSocialProofView()
                    }
                    
                    // Pricing & CTA
                    PaywallPricingView(
                        viewModel: viewModel,
                        selectedPlan: $viewModel.selectedPlan,
                        onContinue: {
                            viewModel.continueAction()
                        },
                        onDismiss: {
                            dismiss()
                        }
                    )
                    .padding(.top, -32) // Overlap to hide black corners
                }
                .ignoresSafeArea(edges: .bottom)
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
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .semibold))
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
                "last_custom_paywall_context": context.analyticsValue,
                "custom_paywall_visible": "true"
            ])
            viewModel.trackPaywallViewed(context: context.analyticsValue)
            // Only load products when paywall is actually shown
            // This prevents Apple ID sign-in prompt on app launch
            viewModel.loadProductsIfNeeded()
        }
        .onDisappear {
            Purchases.shared.attribution.setAttributes([
                "custom_paywall_visible": "false"
            ])
            viewModel.trackPaywallClosed()
        }
    }
}

// MARK: - Preview

struct PaywallView_Previews: PreviewProvider {
    static var previews: some View {
        let factory = MockAppContainer()
        Group {
            PaywallView(context: .habitLimit, factory: factory)
                .previewDisplayName("Habit Limit")
            
            PaywallView(context: .scheduleAppBlocking, factory: factory)
                .previewDisplayName("Schedule App Blocking")

            PaywallView(context: .habitReflections, factory: factory)
                .previewDisplayName("Habit Reflections")
            
            PaywallView(context: .generic, factory: factory)
                .previewDisplayName("Generic")
        }
    }
}
