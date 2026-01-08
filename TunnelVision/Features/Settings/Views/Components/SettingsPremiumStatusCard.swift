import SwiftUI
import StoreKit

/// Premium status card showing subscription plan and expiration date
struct SettingsPremiumStatusCard: View {
    @StateObject private var viewModel = PremiumStatusViewModel()
    
    var body: some View {
        HStack {
            // Left side - PRO badge
            HStack(spacing: 10) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(.gray)
                
                Text("PRO")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
            }
            
            Spacer()
            
            // Right side - Plan info
            VStack(alignment: .trailing, spacing: 4) {
                Text(viewModel.planName)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))
                
                if let expirationText = viewModel.expirationText {
                    Text(expirationText)
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .background(Color(red: 0.15, green: 0.15, blue: 0.16))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 16)
        .onAppear {
            viewModel.loadSubscriptionInfo()
        }
    }
}

// MARK: - Premium Status ViewModel

@MainActor
final class PremiumStatusViewModel: ObservableObject {
    @Published var planName: String = "Premium"
    @Published var expirationText: String?
    
    func loadSubscriptionInfo() {
        Task {
            await fetchSubscriptionDetails()
        }
    }
    
    private func fetchSubscriptionDetails() async {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                // Determine plan type
                if transaction.productID == PaywallProductIds.yearly ||
                   transaction.productID == PaywallProductIds.yearlyIntro {
                    planName = "Yearly Plan"
                } else if transaction.productID == PaywallProductIds.monthly {
                    planName = "Monthly Plan"
                }
                
                // Format expiration date
                if let expirationDate = transaction.expirationDate {
                    let formatter = DateFormatter()
                    formatter.dateFormat = "MMM d"
                    expirationText = "Until \(formatter.string(from: expirationDate))"
                }
                
                return
            }
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        SettingsPremiumStatusCard()
    }
}

