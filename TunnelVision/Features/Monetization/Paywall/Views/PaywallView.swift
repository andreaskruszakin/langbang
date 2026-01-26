import SwiftUI
import Observation

// MARK: - Paywall Context

/// Context for why the paywall was triggered - enables context-aware messaging
enum PaywallContext {
    case habitLimit
    case visionLimit
    case scheduleAppBlocking
    case generic
    
    var headline: String {
        switch self {
        case .habitLimit:
            return "You've reached your\n3 habit limit"
        case .visionLimit:
            return "You've reached your\n1 vision limit"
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
        case .scheduleAppBlocking:
            return "Start your free trial to automate focus sessions with app blocking."
        case .generic:
            return "Unlock premium features to supercharge your habit journey."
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
        dependencies: AppDependencies,
        subscriptionManager: SubscriptionManager? = nil
    ) {
        self.context = context
        let manager = subscriptionManager ?? dependencies.subscriptionManager
        _viewModel = State(initialValue: PaywallViewModel(
                subscriptionManager: manager,
                subscriptionStatusProvider: dependencies.subscriptionStatusProvider
            )
        )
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
                            ProgressView()
                                .tint(.gray)
                        } else {
                            Text("Restore")
                                .font(.subheadline)
                                .foregroundColor(.gray)
                        }
                    }
                    .disabled(viewModel.isLoading || viewModel.isPurchasing)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.gray)
                    }
                    .disabled(viewModel.isPurchasing)
                }
            }
        }
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(viewModel.isPurchasing)
        .onAppear {
            // Only load products when paywall is actually shown
            // This prevents Apple ID sign-in prompt on app launch
            viewModel.loadProductsIfNeeded()
        }
    }
}

// MARK: - Preview

struct PaywallView_Previews: PreviewProvider {
    static var previews: some View {
        let deps = AppDependencies()
        Group {
            PaywallView(context: .habitLimit, dependencies: deps)
                .previewDisplayName("Habit Limit")
            
            PaywallView(context: .scheduleAppBlocking, dependencies: deps)
                .previewDisplayName("Schedule App Blocking")
            
            PaywallView(context: .generic, dependencies: deps)
                .previewDisplayName("Generic")
        }
    }
}
