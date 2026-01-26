import SwiftUI
import Observation

/// Onboarding-specific paywall that advances to streak screen when dismissed or purchased.
struct AuthPaywallView: View {
    @Environment(AuthFlowManager.self) private var authManager
    @State private var viewModel: PaywallViewModel
    
    @MainActor
    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: PaywallViewModel(
                subscriptionManager: dependencies.subscriptionManager,
                subscriptionStatusProvider: dependencies.subscriptionStatusProvider
            )
        )
    }
    
    var body: some View {
        @Bindable var viewModel = viewModel
        NavigationStack {
            ZStack {
                AppBackground()
                
                VStack(spacing: 0) {
                    // Timeline with generic onboarding context
                    ScrollView {
                        PaywallTimelineView(context: .generic)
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
                            // Skip paywall - proceed to streak
                            authManager.proceed(to: .profileStreak)
                        }
                    )
                    .padding(.top, -32)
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
                    Button(action: {
                        // Skip paywall - proceed to streak
                        authManager.proceed(to: .profileStreak)
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.gray)
                    }
                    .disabled(viewModel.isPurchasing)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            viewModel.loadProductsIfNeeded()
        }
        .onChange(of: viewModel.purchaseSuccess) { _, success in
            if success {
                // Purchase successful - proceed to streak
                authManager.proceed(to: .profileStreak)
            }
        }
    }
}

#Preview {
    let deps = AppDependencies()
    AuthPaywallView(dependencies: deps)
        .withAppDependencies(deps)
}
