import SwiftUI

// MARK: - Paywall View

struct PaywallView: View {
    
    // MARK: - Properties
    
    @StateObject private var viewModel = PaywallViewModel()
    @Environment(\.dismiss) private var dismiss
    
    // MARK: - Body
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.black.edgesIgnoringSafeArea(.all)
                
                VStack(spacing: 0) {
                    // Timeline
                    ScrollView {
                        PaywallTimelineView()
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
        PaywallView()
    }
}
